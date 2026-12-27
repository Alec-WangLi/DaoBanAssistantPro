import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';
import '../../core/app_sizes.dart';
import '../../core/clock.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/layout.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/centered_content.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_check.dart';
import '../../core/widgets/glass_delete_button.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_field.dart';
import '../../core/widgets/glass_input.dart';
import '../../core/widgets/glass_pickers.dart';
import '../../core/widgets/glass_pill.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../core/widgets/glass_value_row.dart';
import '../../core/widgets/seasonal_ornament.dart';
import '../../data/app_repository.dart';
import '../../data/todo_archive.dart';
import '../../domain/recurring_todo.dart';
import '../../domain/schedule_chain.dart';
import '../../domain/shift_ref.dart';
import '../../domain/shift_rotation.dart';
import '../../state/app_settings.dart';
import '../alarm/alarm_service.dart';
import 'recurring_fields.dart';
import 'recurring_panel.dart';

/// 归档行左侧那个空位的边长 —— 必须与 `GlassCheck` 的默认尺寸（28）一致，否则
/// 归档区的文字缩进会比主列表差一档。
const double _archiveCheckSlot = 28;

/// 日程：最简事件（标题 + 日期 + 可选时间 + 可选提前提醒 + 完成勾选）。
///
/// 是 `StatefulWidget` 的原因只有一个：要挂 `WidgetsBindingObserver`，在**回到
/// 前台**时补跑一次重复待办的生成器（见 [_ScheduleScreenState.didChangeAppLifecycleState]）。
class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});

  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen>
    with WidgetsBindingObserver {
  /// **本次进来之后动过的行 id**（勾上与取消都算）：这一趟它们一律留在主列表里
  /// —— 勾完先划掉、停在原位；取消勾选也不许跳走。
  ///
  /// 清空的时机就是这一页被销毁重建 —— `home_shell` 的 `PageView` 会把离屏那一页
  /// dispose（v0.10.22 明确决定不做 tab 保活），所以「切走再回来」天然成立，
  /// 不需要额外机制。`home_shell_nav_test` 里那条「切走之后待办页会被销毁」的用例
  /// 钉着这个前提。
  final Set<int> _sessionRows = {};

  /// 折叠区展开了没有。默认收起。
  bool _archiveOpen = false;

  /// 「添加待办」弹窗正在开 / 正在等排班数据 —— 挡住悬浮按钮的连点
  /// （`_showAddDialog` 现在要先 await 一次读库，双击会叠两层弹窗）。
  bool _addDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 进页面就补一次（放在帧后：写库会触发 drift 流重发，等这一帧建完更稳）。
    WidgetsBinding.instance.addPostFrameCallback((_) => _advanceRecurring());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // **回到前台要补跑一次**：App 一直没关、跨过午夜的情况下，列表是 drift 流、
    // 不写库就不会重发，界面上会一直挂着昨天的日期 —— 而用户只会觉得「今天这条
    // 待办没出现」。（与 `alarm_screen` 回到前台重建「今天」是同一个场景。）
    if (state == AppLifecycleState.resumed) _advanceRecurring();
  }

  /// 跑一遍重复待办的生成器，再重排提醒（改完「当前这一次」提醒也要跟着走）。
  ///
  /// 仓库实例在第一个 `await` 之前取好：写库期间用户可能已经切走 / 这页被销毁，
  /// `await` 之后再用 `ref.read` 会抛 `Cannot use "ref" after the widget was
  /// disposed`（API 30 模拟器冒烟实测）。重排本身不依赖界面，页面没了也照跑。
  Future<void> _advanceRecurring() async {
    final repo = ref.read(appRepositoryProvider);
    await repo.advanceRecurringTodos(today: dateOnly(appNow()));
    await _rescheduleReminders(repo);
  }

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(eventsProvider);
    final events = eventsAsync.valueOrNull ?? const [];
    // 待办行的「提醒落在次日 / 前一天」标记：要按 seriesId 查规则、按那天查班次。
    final seriesById = <int, RecurringTodo>{
      for (final s
          in (ref.watch(recurringSeriesProvider).valueOrNull ??
              const <RecurringTodo>[]))
        if (s.id != null) s.id!: s,
    };
    final chain = ref.watch(activeScheduleProvider).valueOrNull?.chain;
    final split = splitTodos(events, _sessionRows);
    ref.watch(appSettingsProvider.select((s) => s.language)); // 语言切换时重建（**只订阅语言** —— 全量 watch 会让拨触觉开关也白重建整页）

    final bool christmas = AppTokens.christmasPalette != null;
    return Scaffold(
      body: SafeArea(
        // 圣诞档（v0.14.31）：页面最上沿的 8dp 雪檐（关档原样返回、不套 Stack）。
        child: CenteredContent(child: SeasonalPageEave(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Row(
                children: [
                  // `Expanded`（而不是 `Flexible`）把入口**推到最右边** —— 用户
                  // 2026-09-30 反馈「可以移到右上角，感觉这样美观一些」：原先它
                  // 紧贴在标题右边，看着像标题的一部分。标题此时拿到的是**有界宽**，
                  // 窄窗里照样省略号收尾（与 `Flexible` 同一层兜底）。
                  Expanded(
                    child: Text(
                      L10n.titleTodo,
                      style: AppTokens.pageTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  // 「重复待办」管理面板的入口。**实心主色胶囊** —— 与日历顶栏
                  // 那颗「今天」同一个件（`GlassPill`），因为两者承担的是同一类
                  // 角色：一个页面级的动作入口。
                  //
                  // **窄窗（< 360dp）只留图标**：那一档里标题加这四个字必然放不下，
                  // 而入口又不能藏（那是唯一的管理路径）—— 于是把**文字**收掉，
                  // 与「小窗里不显示时间副标题 / 不显示待办徽章」是同一条取舍。
                  // 圣诞档（v0.14.31）：胶囊上沿顶一小顶雪帽（只叠不占位）。
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                  GlassPill(
                    onTap: () => showRecurringTodosDialog(context),
                    accent: true,
                    // 比顶栏那颗矮一档：这一行旁边是页面标题，不是年月胶囊。
                    height: AppSizes.sizePillCompact,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const AppIcon(
                          AppIcons.repeat,
                          size: AppTokens.iconMd,
                          color: Colors.white,
                        ),
                        if (!AppLayout.of(context).isNarrow) ...[
                          const SizedBox(width: 4),
                          Text(
                            L10n.recurring,
                            // 压在实心主色胶囊上的白字，「前景色已定」，不归明度两档。
                            style: AppTokens.labelStrong.copyWith(
                              color: AppTokens.glassChipInk,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (christmas)
                    const Positioned(
                      left: 2,
                      right: 2,
                      top: -5,
                      height: 8,
                      child: SeasonalOrnament(
                          kind: SeasonalOrnamentKind.snowCap,
                          stretch: true,
                          // 36dp 高胶囊的圆角半径：两端雪包顺着圆角收薄，不再悬在
                          // 圆角外约 6dp（v0.14.32）。
                          cornerRadius: 18),
                    ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: events.isEmpty
                  // 整页没有任何待办：**垂直居中**（四处空态里唯一一处居中的 ——
                  // 其余三处都在一个区块里、本来就顶对齐）。横向留白走共享件的
                  // `all(spaceLg)`，与从前那句 24 同量级；这句话在小窗（200 宽）里
                  // 比屏还宽，靠共享件的 `textAlign: center` 换行居中（Text 的横向
                  // 溢出不是 RenderFlex 溢出，工装的 failOnOverflow 抓不到，只能靠出图看）。
                  ? (christmas
                      // 圣诞档（v0.14.31）：整页空态上方加一枚花环（竖向居中）；
                      // 关档仍是原来那句居中的 EmptyState。
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const SeasonalOrnament(
                                  kind: SeasonalOrnamentKind.wreath),
                              EmptyState(L10n.noEvents,
                                  alignment: Alignment.center),
                            ],
                          ),
                        )
                      : EmptyState(L10n.noEvents, alignment: Alignment.center))
                  : ListView(
                      // 底部留白走 `kFloatingActionInset`：这一页的「新建」按钮是
                      // **悬浮**在列表之上的，96 那一档下最后一行会被它压住
                      // （删除键点不到 —— 2026-10-01 用户反馈）。折叠区展开之后
                      // 那一条同样受这条约束。
                      padding: const EdgeInsets.fromLTRB(
                          16, 8, 16, kFloatingActionInset),
                      children: [
                        for (final e in split.active)
                          _eventTile(context, ref, e,
                              chain: chain, series: seriesById[e.seriesId]),
                        // 主列表空了、归档还有：那句话仍要出现，而折叠区挂在它下面
                        // —— 不能让归档被空态顶掉（那几条就再也点不开了）。
                        if (split.active.isEmpty)
                          EmptyState(L10n.noEvents),
                        if (split.archived.isNotEmpty) ...[
                          _archiveHeader(context, split.archived.length),
                          if (_archiveOpen)
                            for (final e in split.archived)
                              _eventTile(context, ref, e,
                                  archived: true,
                                  chain: chain,
                                  series: seriesById[e.seriesId]),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ))),
      floatingActionButtonLocation: const AboveCapsuleLocation.fab(),
      floatingActionButton: GlassPressable(
        child: GestureDetector(
          // 按压反馈 = 玻璃的 Q 弹缩放（整颗钮一起缩，不是只缩里面那颗图标）；
          // 原先是 `Material → InkWell`，水波纹在这里最扎眼（spec §7）。
          // `opaque`：让整颗 56dp 都吃点击，不只在图标那点面积上。
          behavior: HitTestBehavior.opaque,
          onTap: () => _showAddDialog(context, ref),
          // 圣诞档（v0.14.31）：新建圆钮右上戴一顶圣诞帽（忽略指针、不扩命中区 ——
          // Stack 的非定位子节点仍是那颗 56×56 的圆钮，点帽子外沿不触发）。
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Container(
            // 工装 / 用例量它落点的抓手（宽屏下它要跟着 720 的内容栏走）。
            key: const Key('todo-fab'),
            width: AppSizes.sizeButton,
            height: AppSizes.sizeButton,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  // `solidAccent`：白「＋」压在原主色上，teal / orange 不过 AA
                  AppTokens.solidAccent(
                      Theme.of(context).colorScheme.primary),
                  AppTokens.solidAccent(Theme.of(context).colorScheme.primary)
                      .withValues(alpha: 0.92),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const AppIcon(AppIcons.add,
                color: Colors.white, size: AppTokens.iconLg),
          ),
              if (christmas)
                const Positioned(
                  right: -4,
                  top: -20,
                  child: SeasonalOrnament(kind: SeasonalOrnamentKind.santaHat),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 折叠区那一行：`已完成 N 条` + 一个随展开状态转的箭头。
  ///
  /// **走 `GlassPill`（非 accent 那一档）** —— 全 app 的入口都是胶囊（「今天」
  /// 「重复待办」「管理」），唯独这一行原来是**裸文字 + 一个小箭头**，读起来像正文
  /// 而不是一件可点的东西（2026-10-11 用户：「是不是没融入咱们的设计理念？」；
  /// v0.8.1 把信息卡的「已调整」从裸文字改成胶囊，是同一个毛病）。
  ///
  /// **不用 accent**：实心主色会跟这一页悬浮的「新建」按钮抢眼睛 —— 那颗才是主操作。
  /// 胶囊**收缩到内容宽度、靠左**（`IntrinsicWidth` 是必须的：`GlassPill` 里那个
  /// `Container` 带了 `alignment`，拿到有限宽度就会**铺满**，于是长得跟一条待办行
  /// 一模一样，反而看不出这里是分节的地方 —— 出图看出来的第一版就是这样）。
  Widget _archiveHeader(BuildContext context, int count) {
    final muted = AppTokens.inkMuted(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceSm),
      child: Align(
        alignment: Alignment.centerLeft,
        child: IntrinsicWidth(
          child: GlassPill(
            onTap: () => setState(() => _archiveOpen = !_archiveOpen),
            // 36 = `GlassPill` 的**紧凑入口**那一档（分组标题旁、列表行 trailing
            // 那种），与本页顶栏那颗「重复待办」入口同档 —— `GlassPill` 的注释
            // 把「已完成 N 条」列在这一档，这里显式传上，别让它落到默认的 40。
            height: AppSizes.sizePillCompact,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  L10n.archivedTodos(count),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTokens.rowSecondary.copyWith(color: muted),
                ),
                const SizedBox(width: AppTokens.gapIconText),
                AppIcon(
                  _archiveOpen
                      ? AppIcons.archiveExpanded
                      : AppIcons.archiveCollapsed,
                  size: AppTokens.iconSm,
                  color: muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 勾上 / 取消一条待办。**主列表与归档区共用这一份** —— 写两遍迟早走样。
  Future<void> _toggleDone(
      BuildContext context, WidgetRef ref, ScheduleEvent e, bool v) async {
    // 「撤销」是异步的、而且可能在页面已经被切走之后才被点到 —— 那一下再 `setState`
    // 就会打在已经销毁的 State 上（仓库里 `dialogCloser` 那条老规矩的同类）。
    if (!context.mounted) return;
    // 仓库实例在第一个 `await` 之前取好 —— 写库期间页面可能已被销毁，
    // 之后不能再读 `ref`（见 `_advanceRecurring`）。
    final repo = ref.read(appRepositoryProvider);
    // 这里**不**加 `Haptics.commit()`：勾选的载体是 `GlassCheck`，它在自己的
    // `onTap` 里发一次 `select()`（「选中变了」正是它的语义，与开关同一处）。
    // 再加一次就是每点一下震两下 —— 两下比一下信息量**更少**，正是这套设计要消灭的噪音。
    //
    // **两个方向都记进集合、且都在 `await` 之前**（乐观写）：
    //  · 勾上那半边是「先划掉再收走」—— 等 `await` 完再记的话，流会先吐出一帧
    //    「已完成、又不在集合里」，那一条会离开主列表再被加回来；
    //  · 取消那半边是「不许跳走」—— 这一刻库里记的还是「已完成」，不把它按在主列表里
    //    的话，它会先离开、等写库回来才回来。用户看到的正是「点一下它跳一下」
    //    （2026-10-11 真机反馈，用例在 `todo_archive_screen_test.dart` 的「取消勾选：
    //    那一条整趟都留在主列表里，不许跳走」，靠一个刻意拖慢写库的仓库把窗口撑开）。
    setState(() => _sessionRows.add(e.id));
    await repo.setEventCompleted(e, v);
    await _rescheduleReminders(repo);
    if (!v || !context.mounted) return;
    // 勾错了要能一眼改回来：那一条虽然还在主列表里、再点一下那个勾也能取消，但它
    // 淡到 35% 不透明度、还带删除线，读起来是「已经处理完、别碰了」—— 一个写着
    // 「撤销」的提示条才看得出来（2026-10-11 用户：「刚勾错想马上改回来」）。
    //
    // **提示条活得比这一页久**：它挂在根 `ScaffoldMessenger` 上，用户切到别的
    // tab、再切回来之后它可能还挂着。而回调里的 `context` / `ref` 属于**切走前
    // 那个已经销毁的 State** —— 只判 `context.mounted` 就早退的话，点了「撤销」
    // 只会收掉提示条、待办不恢复（v0.12.0 做归档动图时发现，v0.11.4 起就有）。
    // 所以这里先把仓库实例捕获下来（第一个 await 之前）：页面还在时走原来那条路（带乐观写），页面
    // 已经销毁时直接写库并重排提醒。
    showGlassSnack(context, L10n.todoCheckedOff,
        icon: AppIcons.success,
        actionLabel: L10n.undo,
        onAction: () {
          if (mounted) {
            _toggleDone(context, ref, e, false);
          } else {
            _restoreCompleted(repo, e);
          }
        });
  }

  /// 「撤销」时这一页已经被切走了：只用捕获下来的仓库实例，不碰任何 State。
  static Future<void> _restoreCompleted(
      AppRepository repo, ScheduleEvent e) async {
    await repo.setEventCompleted(e, false);
    // **重复待办的提醒也要重排**：排提醒现在读 `skipThrough`，只排一次性行
    // 的话，撤销之后系列那一条不会回来（`rescheduleTodoReminders` 两段一起排）。
    await AlarmService.rescheduleTodoReminders(repo);
  }

  Widget _eventTile(BuildContext context, WidgetRef ref, ScheduleEvent e,
      {bool archived = false,
      ScheduleChain? chain,
      RecurringTodo? series}) {
    // 提醒时刻按「那天的班次」落在前一天 / 当天 / 次日。**四道一致性闸门缺一
    // 不可**（spec §4.1）：
    //   ① 这条行属于某条系列，且规则是「按班次」；
    //   ② 系列设了钟点，且**与行上的钟点一致** —— 排定用的是系列那份，这一格
    //      印的是行里那份，对不上时宁可不标；
    //   ③ 那天的班次名**在这条系列选过的名字里** —— 改排班后留在原地的旧行，
    //      排定侧根本不会给它排提醒，标了就是从无关班次算出来的谎话；
    //   ④ 有排班链（没有就查不到班次）。
    DayShift? matchedLane;
    if (series != null) {
      for (final lane in chain?.shiftsOn(e.date) ?? const <DayShift>[]) {
        if (series.shiftNames.any((k) => shiftRefMatches(k,
            name: lane.shift.name, scheduleId: lane.scheduleId))) {
          matchedLane = lane;
          break;
        }
      }
    }
    final shift = matchedLane?.shift;
    final markedClock = (e.seriesId != null &&
            series != null &&
            series.enabled &&
            series.advanceRemindMinutes != null &&
            series.repeat == RecurRepeat.shift &&
            series.timeMinute != null &&
            series.timeMinute == e.timeMinute &&
            matchedLane != null)
        ? series.timeMinute
        : null;
    final timeText = e.timeMinute == null
        ? null
        : (markedClock == null
            ? _fmt(e.timeMinute!)
            : (todoReminderClockLabel(clockMinute: markedClock, shift: shift) ??
                _fmt(e.timeMinute!)));
    final subtitle = [
      L10n.monthDayWeekday(e.date),
      // 行挂在班次那天，提醒可能在次日 / 前一天 —— 把班次名写在钟点前面，
      // 读起来是「这属于上夜班，提醒在次日 02:00」，而不是「日期算错了」。
      // 四道闸门与钟点标记同源：只有 `markedClock != null` 时才有班次上下文。
      if (markedClock != null && shift != null) shift.name,
      if (timeText != null) timeText,
      if (e.advanceRemindMinutes != null)
        L10n.remindOptionLabel(e.advanceRemindMinutes!),
    ].join(' · ');

    final onSurface = Theme.of(context).colorScheme.onSurface;

    return GlassTile(
      translucentFill: false,
      // 卡片之间：分隔两条待办（两个板块），归节奏档。
      margin: const EdgeInsets.only(bottom: AppTokens.spaceMd),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      onTap: () => showEditEventDialog(context, ref, e),
      child: Row(
        children: [
          if (archived && e.seriesId != null)
            // **归档里的重复待办历史行不给勾选框。** 那一条可能是**旧 occurrence**，
            // 而那个系列已经走到下一次了 —— 取消勾选会让一个系列出现两条未完成的行：
            // 生成器下一次跑会把旧的重新标回完成（`app_repository.dart` 那段「多条
            // 未完成是脏数据，留日期最新的那条」，用户看到的是「我明明取消了，它又
            // 变回去了」），而在它跑之前，主列表里会多出一条日期在过去、再也做不完
            // 的待办。留一个与勾选框等宽的空位，免得这一区的文字缩进跟主列表差一档。
            const SizedBox(
                width: _archiveCheckSlot, height: _archiveCheckSlot)
          else
            // v0.10.10：待办原来用的是一枚**开关** —— 那不符合待办事项的逻辑
            // （用户 2026-10-01：「弄完之后打勾，给一个删除线表达」）。全 app 九处
            // `GlassSwitch` 里只有这一处是勾选语义，其余八处都是真开关，不动。
            //
            // **归档里的「一次性」待办也给勾**（2026-10-11 用户：「误点了想把它打勾
            // 取消，让它回到外面」）：它没有系列，不受上面那条约束；取消之后它当场
            // 回到主列表、不带删除线。
            GlassCheck(
              value: e.isCompleted,
              onChanged: (v) => _toggleDone(context, ref, e, v),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.title,
                  style: AppTokens.titleStrong.copyWith(
                    color: e.isCompleted
                        ? AppTokens.inkFaint(context)
                        : onSurface,
                    decoration:
                        e.isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                Row(
                  children: [
                    Flexible(
                      // 折行不省略（设计 §6.3）：这一行有地方长高 ——
                      // 「10月13日 星期二 · 14:30 · 提前15分钟」在窄屏大字号下
                      // 一行装不下，把最后那段吃掉比换行难读得多。
                      // D13（批次 4b）：图标随字号放大后，行尾两颗图标（重复 / 闹钟）
                      // 占宽变大；320dp 特大英文下两行放不下，放到三行（宁折不截）。
                      child: Text(
                        subtitle,
                        maxLines: 3,
                        style: AppTokens.microText.copyWith(
                          color: e.isCompleted
                              ? AppTokens.inkFaint(context)
                              : AppTokens.inkMuted(context),
                        ),
                      ),
                    ),
                    // 重复项：一眼看出「这不是一次性待办」。已完成的不给 ——
                    // 那一条是历史，标着「它会再来」反而让人以为还没完。
                    if (e.seriesId != null && !e.isCompleted) ...[
                      const SizedBox(width: AppTokens.gapIconText),
                      AppIcon(AppIcons.repeat,
                          size: AppTokens.iconSm,
                          color: AppTokens.inkMuted(context)),
                    ],
                    // 开了联动闹钟的待办给个小铃铛：不用点进去就知道哪条会响。
                    // 已完成的不给 —— 它不会再响了。
                    if (e.alarmEnabled && !e.isCompleted) ...[
                      const SizedBox(width: AppTokens.gapIconText),
                      AppIcon(AppIcons.alarm,
                          size: AppTokens.iconSm,
                          color: AppTokens.inkMuted(context)),
                    ],
                  ],
                ),
              ],
            ),
          ),
          // ⚠️ **这一行曾经有一颗铅笔**（`AppIcons.edit` + `todo-edit-hint`），
          // v0.12.4 按「铅笔 = 点开进入编辑表单」的规则补的。2026-11-05 用户看过真机
          // 之后否掉了它：「待办事项界面我不想要那个编辑笔的图标，太多余了」——
          // 整行本来就可点、点了就开编辑弹窗，那颗铅笔只是把「可点」又说了一遍，
          // 而它占的是每行最贵的那段横向空间。删掉之后**行本身的点击没变**。
          // 想再补回来之前先读 `docs/decisions/ui-rules.md` 里那条规则的例外清单。
          GlassDeleteButton(
            // 列表行尾部用紧凑形态：完整形态是个 48pt 的红圆，一屏五行就是五个
            // 警报，盖过待办本身（组件注释里写明了这个分工）。
            compact: true,
            onPressed: () async {
              final repo = ref.read(appRepositoryProvider);
              final sid = e.seriesId;
              if (sid == null) {
                // 一次性待办：照旧直接删（一个字都不用问）。
                await repo.deleteEvent(e);
              } else {
                // 重复项要问：直接删掉的话，生成器下一次打开 App 又会把它补出来
                //（用户看到的是「删不掉」）；而直接删整个系列又会把「这周不做」
                // 变成「以后都不做了」。
                final choice = await _askDeleteRecurring(context, e.title);
                if (choice == null || !context.mounted) return;
                if (choice == _DeleteChoice.series) {
                  await repo.deleteRecurringTodo(sid);
                } else {
                  // 只跳过这一次：记下这次的日子，生成器在那天之前不再补
                  await repo.skipRecurringOccurrence(sid, e.date);
                  await repo.deleteEvent(e);
                }
              }
              await _rescheduleReminders(repo);
            },
          ),
        ],
      ),
    );
  }

  /// 待办增删改之后立刻重排提醒。
  ///
  /// **不重排的话要等到下次开 App 才排**，而那时候提醒时间早就过去了 ——
  /// 用户看到的就是「设了提前提醒，却什么都不会发生」。
  ///
  /// 只重排待办提醒，不动班次闹钟：勾一个复选框不该把上千条班次闹钟全扫一遍。
  ///
  /// 收仓库实例而不是 `WidgetRef`：调用点都在 `await` 之后，页面可能已被销毁。
  Future<void> _rescheduleReminders(AppRepository repo) async {
    // 一次性与重复待办的提醒一起排 —— 只排前者的话，新建的重复待办要等到
    // 下一次 `rescheduleAll`（冷启动等）才排得上，当天可能该响而不响。
    await AlarmService.rescheduleTodoReminders(repo);
  }

  Future<void> _showAddDialog(BuildContext context, WidgetRef ref) async {
    if (_addDialogOpen) return;
    _addDialogOpen = true;
    try {
      await _openAddDialog(context, ref);
    } finally {
      _addDialogOpen = false;
    }
  }

  Future<void> _openAddDialog(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController();
    final today = dateOnly(appNow());
    // 「按班次」要列出当前排班表的班次 —— 读一次，别在弹窗里 watch 流
    // （drift 流取消时的零时长定时器会让 widget 用例报 Timer still pending）。
    final active = await ref.read(appRepositoryProvider).getActiveSchedules();
    if (!context.mounted) return;
    final choices =
        active?.chain.shiftChoicesFrom(today) ?? const <ShiftChoice>[];
    final fields = _EventFields(
      date: today,
      shiftChoices: choices,
      fallbackShiftName: active?.chain.shiftOn(today)?.name,
    );

    await showGlassDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            // 「关掉本弹窗」的回调：navigator 与 route 都在这儿（**await 之前**）
            // 取好，且只在自己这层还是最上层时才真的 pop —— 见 `dialogCloser`。
            final close = dialogCloser(context);
            return GlassDialog(
              title: L10n.addEvent,
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlassField(
                    label: L10n.title,
                    child: TextField(
                      controller: titleCtrl,
                      autofocus: true,
                      // **标题随文字一直长高**（用户 2026-10-21：「想修改前面的
                      // 内容比较费劲」；2026-12-12 又要求「显示一个界面那么长，
                      // 好定位文字位置」）：一行时后半段被滚出视野，光标一落在
                      // 末尾，前面写了什么就看不见了。`maxLines: null` 让它写
                      // 多少长多少；超出可用高度后由 `GlassDialog` 自己的卡内
                      // 滚动接住，动作行仍是浮在面板里的，不会被挤出去。
                      minLines: 1,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      decoration: glassInputDecoration(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...fields.build(context, setState),
                ],
              ),
              actions: [
                GlassActionButton(
                  onPressed: close,
                  label: L10n.cancel,
                ),
                const SizedBox(width: 8),
                GlassActionButton(
                  variant: GlassActionVariant.primary,
                  onPressed: () async {
                    final title = titleCtrl.text.trim();
                    // 标题为空 = 这一下什么也没做，按钮的锁当帧就放开（同步返回，
                    // 见 `GlassActionButton._fire`）。
                    if (title.isEmpty) return;
                    final repo = ref.read(appRepositoryProvider);
                    final ok = await fields.commit(ref, title: title);
                    if (!ok) {
                      setState(() {});
                      return;
                    }
                    await _rescheduleReminders(repo);
                    close();
                  },
                  label: L10n.add,
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// 待办弹窗里那几个可编辑字段：日期 / 时间 / 提醒档位 / 联动闹钟。
///
/// **「添加」与「编辑」两个弹窗共用同一份实现**。v0.7.1 就是在这里出的岔子：
/// 两处各写了一遍，改提醒档位时只改到「添加」，编辑弹窗还停在旧的两档开关上
/// （点它只在「不设 / 15 分钟」之间跳）。现在只有一个来源，改一处两处都对。
class _EventFields {
  _EventFields({
    required this.date,
    this.timeMinute,
    this.advance,
    this.alarm = false,
    this.repeat,
    this.weekdays = 0,
    this.monthDays = 0,
    this.shiftNames = const [],
    this.seriesId,
    this.shiftChoices = const [],
    this.fallbackShiftName,
    this.seriesStart,
  });

  DateTime date;

  /// 系列的「从这天起」；null = 还没定过（新建 / 从一次性改成重复时都走 [date]）。
  ///
  /// **与 [date] 分开是必须的**：重复项的日期那一行读作「从这天起」，它编的是
  /// *系列*；而 [date] 是「当前这一次」的落点，编辑既有行时必须留给那条行，
  /// 拿它去改起点会把一次无关的编辑变成「把整个系列往前拽」。
  DateTime? seriesStart;

  /// 用户是否**真的动过**「日期 / 从这天起」那一行。
  ///
  /// 只给「编辑既有系列」那条路径用：日期行在重复待办里读作「从这天起」，用户
  /// 改它就是要换系列的起点；没动过则必须原样保留（见 [commit] 里那段注释）。
  bool dateChanged = false;

  /// 分钟自午夜；null = 没设时间。
  int? timeMinute;

  /// 提醒档位：null = 不设，0 = 准时，其余为提前的分钟数。
  int? advance;

  /// 到点走**闹钟**（全屏 + 循环铃声）而不是只弹一条通知。
  bool alarm;

  /// 重复周期；null = 不重复（这条是一次性待办）。
  RecurRepeat? repeat;

  /// 每周的位掩码（`1 << (weekday - 1)`）。
  int weekdays;

  /// 每月选中的日子（1..31 的位掩码）。
  int monthDays;

  /// 按班次选中的名字。
  List<String> shiftNames;

  /// 当前排班链上「从今天起可选」的班次（带方案身份）。
  final List<ShiftChoice> shiftChoices;

  /// 今天我们班组的班次名（切到「按班次」时默认勾它）。
  final String? fallbackShiftName;

  /// 保存被挡下时显示的一行提示。
  String? validation;

  /// 这条行属于哪个系列；null = 一次性待办。编辑既有行时带进来。
  int? seriesId;

  List<Widget> build(BuildContext context, StateSetter setState) {
    return [
      // 重复规则那一组（四档 + 星期多选 + 每月几号）走共享件：系列编辑器用的是
      // 同一份，两处各写一遍必然走样。
      RecurringRulePicker(
        value: RecurRuleValue(
          repeat: repeat,
          weekdays: weekdays,
          monthDays: monthDays,
          shiftNames: shiftNames,
        ),
        shiftChoices: shiftChoices,
        fallbackDay: date,
        fallbackShiftName: fallbackShiftName,
        validationMessage: validation,
        onChanged: (v) => setState(() {
          repeat = v.repeat;
          weekdays = v.weekdays;
          monthDays = v.monthDays;
          shiftNames = v.shiftNames;
          validation = null;
        }),
      ),
      GlassValueRow(
        key: const Key('todo-date-row'),
        // 重复项那一行不叫「日期」：它的意思是「从哪天开始生效」，之后的日期由
        // 规则算出来，用户改不了单次（想改就改这一次那条行本身）。
        //
        // **它显示的是系列起点**（没定过时才退回 [date]）：编辑一个早就开始的
        // 系列时，[date] 是「当前这一次」的日子，拿它当「从这天起」显示等于在
        // 骗人 —— 用户照着改一遍，就会把整个系列往前拽。
        label: repeat == null ? L10n.date : L10n.startsOn,
        value: L10n.monthDay(repeat == null ? date : (seriesStart ?? date)),
        onTap: () async {
          final current = repeat == null ? date : (seriesStart ?? date);
          final p = await showGlassDatePicker(
            context,
            initialDate: current,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (p != null) {
            setState(() {
              if (repeat == null) {
                date = dateOnly(p);
              } else {
                seriesStart = dateOnly(p);
                // **只记「用户真的动过」**，不拿「当前值是几号」去猜：编辑弹窗里
                // 那一行的初值是系列的起点，而「没动过」时它必须原样留着
                // （v0.9.14 的回归，见 `commit` 的注释）。
                dateChanged = true;
              }
            });
          }
        },
      ),
      // 时间 / 提醒 / 联动闹钟这三行同样走共享件（系列编辑器用同一份）——
      // 「不设提醒就关掉联动闹钟」那条耦合只在那边写了一次。
      EventTimingPicker(
        timeMinute: timeMinute,
        advance: advance,
        alarm: alarm,
        onChanged: (t, a, link) => setState(() {
          timeMinute = t;
          advance = a;
          alarm = link;
        }),
      ),
    ];
  }

  /// 把这一组字段落到库里：需要时先建 / 改系列，再建 / 改那条行。
  ///
  /// **收在一处是有意的**：这段有四个分支（新建一次性 / 新建重复 / 编辑一次性 /
  /// 编辑重复），抄两遍必然有一遍漏掉某个分支 —— 而漏掉不会报错，只是「改成重复
  /// 之后不生效」或者「解绑了系列还留着」。
  ///
  /// [existing] 为 null 表示新建。
  Future<bool> commit(
    WidgetRef ref, {
    required String title,
    ScheduleEvent? existing,
  }) async {
    // 无效规则不落库：空班次 / 空月日的规则一条都不生成，而界面上看不出异常。
    if (repeat == RecurRepeat.shift && shiftNames.isEmpty) {
      validation = L10n.ruleNeedsShift;
      return false;
    }
    if (repeat == RecurRepeat.monthly && monthDays == 0) {
      validation = L10n.ruleNeedsMonthDay;
      return false;
    }
    final repo = ref.read(appRepositoryProvider);
    var sid = seriesId;

    if (repeat == null) {
      // 从重复改回不重复：**解绑 + 删系列定义，一条待办都不删**。
      //
      // 这里**不能**用 `deleteRecurringTodo`（它连带删行）—— 那会把用户正在
      // 编辑的这条待办本身也删掉，而他想要的只是「以后别再自动出现」。
      if (sid != null) {
        await repo.unlinkRecurringSeries(sid);
        sid = null;
      }
    } else if (sid == null) {
      // 一次性改成重复（或新建一个重复的）：建系列
      sid = await repo.addRecurringTodo(
        title: title,
        repeat: repeat!,
        startDate: seriesStart ?? date,
        timeMinute: timeMinute,
        advanceRemindMinutes: advance,
        alarmEnabled: alarm,
        weekdays: weekdays,
        monthDays: monthDays,
        shiftNames: shiftNames,
      );
    } else {
      // 编辑既有系列：**显式全字段构造，不用 `copyWith`** —— 那是 `?? this.x`，
      // 没有把可空字段清成 null 的通道，用户把提醒从「提前 5 分钟」改回「不设」
      // 时 `advanceRemindMinutes: null` 会被丢掉、旧值原样留着。
      final s =
          (await repo.listRecurringTodos()).firstWhere((x) => x.id == sid);
      await repo.updateRecurringTodo(RecurringTodo(
        id: s.id,
        title: title,
        repeat: repeat!,
        // **只有用户动过日期行时才写新起点**：没动过就原样带过去。
        //
        // 为什么不能无条件写 `date`：`date` 的初值是「当前这一次」的日子，拿它当
        // 起点会让下面那步对齐整个失效 —— `occurrenceOnOrBefore` 有一道
        // `daysBetween(start, 候选) >= 0` 的闸门（它本来是给生成器用的：不许造出
        // 起始日之前的行），而「把每周三改成每周五」要回退到**本周之前的那个
        // 周五**，起点一变成今天，那个周五就早于起点、被判定为「不合法」→ 返回
        // null → 静默不对齐。
        //
        // 症状是**按星期几现形**的：今天若是周三或周四，「最近一个周五」落在
        // 起点之前，这条路径整天失灵（2026-09-30 跑全套测试时逮到 —— 用例
        // `recurring_dialog_test` 那条「改成每周五」在周三/周四必红，其余五天绿）。
        //
        // 但反过来「永不写」也是错的：那一行对重复项读作「从这天起」，用户改它
        // 就是要换起点，吞掉之后**提醒仍按旧起点排** —— 2026-11-17 真机报障
        // 「今天 11/17，我选的是 11/19 开始，它还是提醒」，库里的证据是
        // 「start_date = 11/17、那一条行 = 11/19」。所以由 `dateChanged` 分叉：
        // 用户动过才写，没动过保持 v0.9.14 的老行为。
        startDate: dateChanged ? (seriesStart ?? date) : s.startDate,
        timeMinute: timeMinute,
        advanceRemindMinutes: advance,
        alarmEnabled: alarm,
        weekdays: weekdays,
        monthDays: monthDays,
        shiftNames: shiftNames,
        // 这两个不属于这个弹窗管的字段，原样带过去（不然会被清掉）。
        skipThrough: s.skipThrough,
        enabled: s.enabled,
      ));
    }

    if (existing == null) {
      // **重复项不在这里建行**：那一行由生成器按「不晚于今天的最近一次发生日」
      // 补出来（见下面那段）。在这里建就等于替用户把「未来的那一次」提前摆进
      // 列表 —— v0.13.15 头一版就是这么做的，用户当天就否掉了。
      if (repeat == null) {
        await repo.addEvent(
          title: title,
          date: date,
          timeMinute: timeMinute,
          advanceRemindMinutes: advance,
          alarmEnabled: alarm,
          seriesId: sid,
        );
      }
    } else {
      await repo.updateEvent(
        existing,
        title: title,
        date: date,
        timeMinute: timeMinute,
        advanceRemindMinutes: advance,
        alarmEnabled: alarm,
        seriesId: sid,
      );
    }

    // 改完周期 / 起点之后，系列里**只允许有一条「当前这一次」**。
    //
    // 三条分工，缺一条就会留下一条不该存在的行：
    //   ① 有当前这一次（不晚于今天的最近一次发生日）→ 把未完成的行对齐到它。
    //      **生成器不会替我们做这一步**：它只往前顺延、永不回退（用户手工把这一次
    //      挪到别的日子时不许被拽回来），而「把每周三改成每周五」恰恰需要回退。
    //   ② 起点还在未来 → 一条都不留。用户 2026-11-17 明确要求：「每月 17 号、
    //      从 11/21 起」就该 12/17 才出现在列表里。（规则本身是脏数据、`occ`
    //      因此为 null 时不删 —— 那行是用户要做的一件事，替他删就是数据丢失。）
    //   ③ 补：新建的重复待办这时还没有行，交给生成器按同一条判据补出来。
    if (sid != null) {
      final today = dateOnly(appNow());
      final s = (await repo.listRecurringTodos()).firstWhere((x) => x.id == sid);
      final chain = (await repo.getActiveSchedules())?.chain;
      final occ = occurrenceOnOrBefore(s, today,
          shiftOn: chain?.shiftOn, lanesOn: chain?.shiftsOn);
      final notStarted =
          occ == null && daysBetween(today, dateOnly(s.startDate)) > 0;
      final live = (await repo.listEvents())
          .where((e) => e.seriesId == sid && !e.isCompleted)
          .toList();
      for (final r in live) {
        if (notStarted) {
          // 起点搬到未来了：这条行是「旧起点上的这一次」，收走。
          await repo.deleteEvent(r);
        } else if (occ != null && !isSameDay(r.date, occ)) {
          await repo.setEventDate(r.id, occ);
        }
      }
      await repo.advanceRecurringTodos(today: today);
    }
    return true;
  }
}

Future<void> showEditEventDialog(
    BuildContext context, WidgetRef ref, ScheduleEvent e) async {
  // 这条行属于某个系列时，弹窗里编的其实是**那个系列**（标题 / 时间 / 提醒 /
  // 周期都写回系列，见 `_EventFields.commit`），所以得先把系列读出来。
  RecurringTodo? series;
  if (e.seriesId != null) {
    for (final s
        in await ref.read(appRepositoryProvider).listRecurringTodos()) {
      if (s.id == e.seriesId) {
        series = s;
        break;
      }
    }
  }
  if (!context.mounted) return;

  final active = await ref.read(appRepositoryProvider).getActiveSchedules();
  final today = dateOnly(appNow());
  final choices = active?.chain.shiftChoicesFrom(today) ?? const <ShiftChoice>[];
  final todayShift = active?.chain.shiftOn(today)?.name;
  var shiftNames = series?.shiftNames ?? const <String>[];
  var monthDays = series?.monthDays ?? 0;
  // 老数据兜底：空月日 / 空班次规则打开时补一个合法值（有可选项时）。
  if (series?.repeat == RecurRepeat.monthly && monthDays == 0) {
    monthDays = 1 << (today.day - 1);
  }
  if (series?.repeat == RecurRepeat.shift && shiftNames.isEmpty) {
    ShiftChoice? picked;
    if (todayShift != null) {
      for (final c in choices) {
        if (c.shift.name == todayShift) {
          picked = c;
          break;
        }
      }
    }
    if (choices.isNotEmpty) {
      shiftNames = [(picked ?? choices.first).refKey];
    }
  }

  final titleCtrl = TextEditingController(text: e.title);
  final fields = _EventFields(
    date: e.date,
    timeMinute: e.timeMinute,
    advance: e.advanceRemindMinutes,
    alarm: e.alarmEnabled,
    repeat: series?.repeat,
    weekdays: series?.weekdays ?? 0,
    monthDays: monthDays,
    shiftNames: shiftNames,
    seriesId: e.seriesId,
    shiftChoices: choices,
    fallbackShiftName: todayShift,
    // 「从这天起」显示系列的起点，不是这一条行的日子（见 [seriesStart]）。
    seriesStart: series?.startDate,
  );

  if (!context.mounted) return;
  showGlassDialog(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          // 同「添加」弹窗：closer 在 await 之前取好，且只在自己这层还是最上层
          // 时才 pop —— 连点「保存」或点完保存点取消都不会把最后一层路由弹掉。
          final close = dialogCloser(context);
          return GlassDialog(
            title: L10n.editEvent,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GlassField(
                  label: L10n.title,
                  child: TextField(
                    controller: titleCtrl,
                    autofocus: true,
                    // 与「添加」弹窗同一档：标题随文字一直长高（理由见那边）。
                    minLines: 1,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    decoration: glassInputDecoration(context),
                  ),
                ),
                const SizedBox(height: 12),
                ...fields.build(context, setState),
              ],
            ),
            actions: [
              GlassActionButton(
                onPressed: close,
                label: L10n.cancel,
              ),
              const SizedBox(width: 8),
              GlassActionButton(
                variant: GlassActionVariant.primary,
                onPressed: () async {
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) return;
                  final repo = ref.read(appRepositoryProvider);
                  final ok =
                      await fields.commit(ref, title: title, existing: e);
                  if (!ok) {
                    setState(() {});
                    return;
                  }
                  await AlarmService.rescheduleTodoReminders(repo);
                  close();
                },
                label: L10n.save,
              ),
            ],
          );
        },
      );
    },
  );
}

String _fmt(int minutes) {
  final h = (minutes ~/ 60).toString().padLeft(2, '0');
  final m = (minutes % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

enum _DeleteChoice { once, series }

/// 删一条重复待办时的二选一。
///
/// **必须问**：直接删掉的话，生成器下一次打开 App 又会把它补出来（用户看到的是
/// 「删不掉」）；而直接删整个系列又会把「我这周不做」变成「以后都不做了」。
///
/// 两个回调都是**同步** `pop`（不 await 任何东西），所以不需要 `dialogCloser`
/// —— 那个是给「await 之后才关窗」的保存类动作准备的。
Future<_DeleteChoice?> _askDeleteRecurring(BuildContext context, String name) {
  return showGlassDialog<_DeleteChoice>(
    context: context,
    builder: (context) => GlassDialog(
      title: L10n.deleteRecurringTitle,
      content: Text(L10n.deleteRecurringContent(name)),
      actions: [
        GlassActionButton(
          onPressed: () => Navigator.pop(context, _DeleteChoice.once),
          label: L10n.skipThisOccurrence,
        ),
        const SizedBox(width: 8),
        GlassActionButton(
          variant: GlassActionVariant.danger,
          onPressed: () => Navigator.pop(context, _DeleteChoice.series),
          label: L10n.deleteWholeSeries,
        ),
      ],
    ),
  );
}

