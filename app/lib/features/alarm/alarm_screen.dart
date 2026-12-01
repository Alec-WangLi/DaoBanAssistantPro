import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/centered_content.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/layout.dart';
import '../../core/l10n.dart';
import '../../core/lifecycle.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_delete_button.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_loading.dart';
import '../../core/widgets/glass_pickers.dart';
import '../../core/widgets/glass_pill.dart';
import '../../core/widgets/glass_segment.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../core/widgets/glass_switch.dart';
import '../../core/widgets/glass_value_row.dart';
import '../../core/widgets/glass_weekday_picker.dart';
import '../../core/widgets/section_heading.dart';
import '../../data/app_repository.dart';
import '../../domain/shift_rotation.dart';
import '../../state/app_settings.dart';
import 'alarm_service.dart';
import '../../core/clock.dart';

/// 横屏双排的最小可用宽：两列各 ~292dp（600 − 两列间距 16）。
///
/// 取 600 而不是 720：工作机横过来只有 780（竖屏 360×780 + 系统栏），而
/// `AppLayout.isWide` 那条 720 的线一被侧边导航吃掉几十 dp 就会掉下去 ——
/// 那时正该分栏的屏幕会退回单列，症状是「横过来还是老样子」。
/// 200×400 小窗（宽 200）与所有竖屏都远在这条线以下。
const double _kTwoColumnMinWidth = 600;

/// 闹钟：未来 30 天班次闹钟（可单独开关，响过的自动隐藏）+ 自定义闹钟。
class AlarmScreen extends ConsumerStatefulWidget {
  const AlarmScreen({super.key});

  @override
  ConsumerState<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends ConsumerState<AlarmScreen>
    with WidgetsBindingObserver {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cleanupExpired();
    // 页面可见期间每分钟重建一次，让刚响过的闹钟自动从列表消失。
    _syncTick();
  }

  /// 退到后台就停表、回前台再起（判据见 `appInBackground`；`null` 当运行）。
  /// 后台时列表没人看，一分钟一次的 `setState` 纯属白烧电。
  void _syncTick() {
    if (appInBackground()) {
      _tick?.cancel();
      _tick = null;
      return;
    }
    _tick ??= Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _syncTick();
    if (state == AppLifecycleState.resumed) {
      _cleanupExpired();
      if (mounted) setState(() {});
    }
  }

  /// 删除已响过的一次性自定义闹钟（后台触发后残留的条目）。
  Future<void> _cleanupExpired() async {
    try {
      await ref.read(appRepositoryProvider).deleteExpiredOnceAlarms();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(activeScheduleProvider);
    // 「未来 30 天」按天解析 —— 30 天里跨时段边界比 60 天更常见，只画当前方案
    // 就会出现「日历上换了、闹钟页没换」。
    final chain = async.valueOrNull?.chain;
    final alarms =
        ref.watch(customAlarmsProvider).valueOrNull ?? const <CustomAlarm>[];
    final overrides = ref.watch(shiftAlarmOverridesProvider).valueOrNull ??
        const <int, bool>{};
    ref.watch(appSettingsProvider.select((s) => s.language)); // 语言切换时重建（**只订阅语言** —— 全量 watch 会让拨触觉开关也白重建整页）

    final now = appNow();
    final today = dateOnly(now);
    final shiftAlarms = <_ShiftAlarmEntry>[];
    if (chain != null) {
      for (var i = 0; i < 30; i++) {
        final date = today.add(Duration(days: i));
        final t = chain.shiftOn(date);
        if (t == null || t.isRest || !t.alarmEnabled || t.alarms.isEmpty) {
          continue;
        }
        // 这个班次当天**只要还有没响过的闹钟**就保留这一行（响过的自动隐藏）。
        // 判据不能只看第一条 —— 见 `hasPendingShiftAlarm`。
        if (!hasPendingShiftAlarm(t, date, now)) continue;
        shiftAlarms.add(_ShiftAlarmEntry(date, t, overrides[dayNumber(date)] ?? true));
      }
    }
    // 下一次响铃：班次联动 + 自定义里最近的一条。**必须把按天开关一起传进去**，
    // 否则用户关掉某一天的闹钟后，摘要还停在原处（2026-11-25 实测报的）。
    // 空白表 / 一条都没配时为 null，那一行不画。
    final NextAlarmInfo? nextAlarm = chain == null
        ? null
        : nextAlarmInfo(chain, alarms, now: now, overrides: overrides);

    // 横屏双排（v0.14.10）：**又矮又够宽**才分栏（手机横屏那一档）。
    //
    // 判据里不写「横着」：平板 / 车机的横屏（高 ≥ 480）单列本来就放得下两段
    // 列表，没有分栏的必要，改了反而动到别人已经在用的版式。竖屏与 200×400
    // 小窗也在 `isShort` / 宽阈值之外 —— 一律走单列那棵树，逐像素不变。
    final AppLayout layout = AppLayout.of(context);
    final bool twoColumn =
        layout.isShort && layout.availableWidth >= _kTwoColumnMinWidth;

    final Widget body = twoColumn
        ? _landscapeBody(context, chain, shiftAlarms, alarms, nextAlarm, now)
        : _stackedBody(context, chain, shiftAlarms, alarms, nextAlarm, now);

    return Scaffold(
      body: SafeArea(child: CenteredContent(child: body)),
      floatingActionButtonLocation: const AboveCapsuleLocation.bar(),
      // 双排时两颗动作收进标题行（见 [_titleRow]）：底部按钮条横跨两列，而横屏
      // 可用高只有 ~288dp —— 它从胶囊再往上占 148dp，两列都会只剩一条缝。
      floatingActionButton: twoColumn ? null : _bottomActionBar(context),
    );
  }

  /// 单列版式：班次闹钟在上、自定义闹钟在下（竖屏与小窗一直用的那一棵）。
  ///
  /// 这段的每一次调整都对应一次真机事故，注释随代码一起留着，别删。
  Widget _stackedBody(
    BuildContext context,
    ShiftSource? chain,
    List<_ShiftAlarmEntry> shiftAlarms,
    List<CustomAlarm> alarms,
    NextAlarmInfo? nextAlarm,
    DateTime now,
  ) {
    return Column(
      children: [
        _titleRow(context, withActions: false),
        const SizedBox(height: 12),
        // 「下一次响铃」摘要：班次闹钟与自定义闹钟里最近的那一条。
        // 算法与真正排定共用一份（`nextAlarmInfo`），这里只负责画。
        //
        // **小窗（又矮又窄）不画**：那种尺寸下这一行会把下面「自定义闹钟」的
        // 空态挤到 0 高（`text_fit_guard` 的冒烟用例直接量到）。摘要是锦上
        // 添花，空态是功能缺失 —— 让位给后者。
        if (nextAlarm != null && !_isTinyWindow(context))
          _nextAlarmStrip(context, nextAlarm, now),
        _sectionTitleRow(L10n.upcoming30),
        Expanded(child: _shiftAlarmSection(context, chain, shiftAlarms)),
        const SizedBox(height: 8),
        // 小窗 + 没有自定义闹钟：这一段（小节标题 + 空态）**整段不画**。
        // 理由同下面空态分支的长注释 —— 200×400 特大字号下它和悬浮按钮条
        // 争不出地方来。
        if (!(alarms.isEmpty && _isTinyWindow(context)))
          _sectionTitleRow(L10n.customAlarms),
        // 没有自定义闹钟时**不占 Expanded**：标题 + 空态压到最下面，把中间的
        // 空间全给上面的班次列表（50/50 平分时空态白占半个屏）。
        //
        // **一律走非 flex 的 `Padding`** —— 非 flex 子件先按自然高度排完，
        // 上面那个 `Expanded` 的列表就会吃掉全部剩余空间，这块于是真的贴着
        // 底部（v0.13.20 用 `Flexible` 时它和列表平分剩余空间，提示停在屏幕
        // 中间，2026-11-25 用户实测报的就是这个）。贴底就得给悬浮按钮条让位，
        // 否则那句提示正好被压住（老坑）。
        //
        // ⚠️ **2026-12-01 去掉了一个对「矮窗」的 fallback**。它原本写的是
        // 「高 < 480 时退回 `Flexible(loose)`，否则小窗里固定内容比屏幕还高、
        // 非 flex 会撑破 Column」。探针量到的盒子链证明那个 fallback 错了 **两层**：
        //   ① `Expanded` 与 `Flexible` 的 flex 都是 1，两者**五五分成** ——
        //      正是这里要避免的「空态白占半个屏」，被 fallback 又请了回来；
        //   ② 分到的那一份是 131.5dp，而这里贴底的留白
        //      （`kFloatingActionInset - spaceLg`）也正好是 131.5dp ——
        //      留白把空间吃干，文字被压成 **0 高**：900×420 与 200×400 上
        //      那句「还没有自定义闹钟…」一个字都没画出来（`text_fit_guard`
        //      的「横屏·标准·中」当场红，10 处）。
        // 去掉之后 900×420 / 420×900 / 200×400（标准字号）三档都通过；
        // 只有 **200×400 + 特大字号** 会溢出 14dp —— 那一条另行处理
        // （见下面空态分支：小窗里整段不画），不是把这个 fallback 请回来。
        if (alarms.isEmpty)
          _isTinyWindow(context)
              // 200×400 + 特大字号：贴底留白 131.5 + 那行字 + 两个小节标题加起来
              // 比 400 高 **14dp**，非 flex 会溢出（`failOnOverflow` 当场量到）。
              // 留白又砍不得 —— 砍了这句话就钻到悬浮按钮条底下（那条按钮条
              // 在 200×400 里照画不误，顶边距屏底 148）。所以小窗里这一句不画：
              // 用户的入口是按钮条上的「新建闹钟」，那颗一直都在。
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(
                      bottom: kFloatingActionInset - AppTokens.spaceLg),
                  child: _customAlarmSection(context, alarms),
                )
        else
          Expanded(child: _customAlarmSection(context, alarms)),
        // 从前这里在小窗/横屏补一块 156 的留白，专为空态兜底。现在空态自己
        // 带着 `kFloatingActionInset` 贴底（见上），列表那条分支本来也有同值
        // 的底部内边距 —— 两处同时留白会在 420 高的横屏上撑破 Column。
      ],
    );
  }

  /// 横屏双排：左「未来 30 天」、右「自定义闹钟」，各自滚动。
  ///
  /// 用户在 2026-12-02 的工作机（360×780，横过来 780×360）上提的：单列版式在
  /// 288dp 的可用高里把两段列表各分到 71dp，下面那段还带着 160dp 的按钮条留白，
  /// 自定义闹钟实际一个字都露不出来。双排之后两段并排，各自都是完整的一列。
  ///
  /// 底部留白用 [kNavCapsuleInset]（96）而不是 [kFloatingActionInset]（160）：
  /// 这一档里底部按钮条已经收进标题行（见 [_titleRow]），只剩导航胶囊压着。
  Widget _landscapeBody(
    BuildContext context,
    ShiftSource? chain,
    List<_ShiftAlarmEntry> shiftAlarms,
    List<CustomAlarm> alarms,
    NextAlarmInfo? nextAlarm,
    DateTime now,
  ) {
    return Column(
      children: [
        _titleRow(context, withActions: true),
        const SizedBox(height: AppTokens.spaceSm),
        if (nextAlarm != null) _nextAlarmStrip(context, nextAlarm, now),
        Expanded(
          child: Row(
            // `stretch`：两列的列表要一样高（各自的 `Expanded` 会撑满分到的那一列）。
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionTitleRow(L10n.upcoming30),
                    Expanded(
                      child: _shiftAlarmSection(context, chain, shiftAlarms,
                          bottomInset: kNavCapsuleInset),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionTitleRow(L10n.customAlarms),
                    Expanded(
                      child: _customAlarmSection(context, alarms,
                          bottomInset: kNavCapsuleInset,
                          emptyHint: L10n.noCustomAlarmsCorner),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 标题行。双排时右侧带「新建 / 测试」两颗胶囊 —— 横屏下那两颗没法再放底部
  /// 悬浮条（见 `build` 的说明），而这两个入口必须一直可见：
  /// 「测试闹钟」在单列版式里也只在按钮条上，收走就没了。
  ///
  /// 单列版式必须与从前逐像素相同：仍然是 `Padding` + `Align` + 裸标题。
  Widget _titleRow(BuildContext context, {required bool withActions}) {
    final title = Text(L10n.titleAlarm, style: AppTokens.bigNumber);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: withActions
          ? Row(
              children: [
                title,
                const Spacer(),
                GlassPill(
                  accent: true,
                  onTap: () => _showAlarmDialog(),
                  child: Text(
                    L10n.newAlarm,
                    maxLines: 1,
                    // 实心主色胶囊上的白字（D3），与日历页「今天」同一档。
                    style: AppTokens.labelStrong
                        .copyWith(color: AppTokens.glassChipInk),
                  ),
                ),
                const SizedBox(width: AppTokens.spaceSm),
                GlassPill(
                  onTap: () => _testAlarm(context),
                  child: Text(
                    L10n.testAlarmShort,
                    maxLines: 1,
                    style: AppTokens.labelStrong,
                  ),
                ),
              ],
            )
          : Align(alignment: Alignment.centerLeft, child: title),
    );
  }

  /// 小窗（又矮又窄，如 200×400）：这一屏的固定内容放不下，摘要让位给空态。
  bool _isTinyWindow(BuildContext context) {
    final AppLayout layout = AppLayout.of(context);
    return layout.isShort && layout.isNarrow;
  }

  /// 「下一次响铃」摘要（v0.13.20）。
  ///
  /// 一行字：「下一次响铃 · 今天 15:00 · 白班 巡视 · 还有 1 小时 12 分」。
  /// 页面本来就有每分钟一次的 `Timer`，倒计时跟着走，不需要另起一个。
  ///
  /// **不放进胶囊**：这一行会很长（日期 + 班次 + 备注 + 倒计时），而 `GlassPill`
  /// 在有界宽度下会撑满整行、无界宽度下又量不出省略号 —— 一行朴素的状态文字
  /// 反而最稳，也和上面的小节标题同一档对齐（左边 16）。
  Widget _nextAlarmStrip(
      BuildContext context, NextAlarmInfo info, DateTime now) {
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, AppTokens.spaceSm),
      child: Row(
        key: const Key('alarm-next-summary'),
        children: [
          AppIcon(Icons.alarm_on_outlined,
              size: AppTokens.iconSm, color: primary),
          const SizedBox(width: AppTokens.gapIconText),
          Expanded(
            child: FittedBox(
              // **单行必须放得下**：这条会很长（日期 + 班次 + 备注 + 倒计时），
              // 而字被裁掉是这一屏最不能接受的事（`text_fit_guard` 当场就会红）。
              // 与统计页期间条那颗标题同一个做法：宁可整体缩一点，不截字。
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                L10n.nextAlarmLine(
                  L10n.alarmDayLabel(info.fireAt, now),
                  _fmt(info.fireAt.hour * 60 + info.fireAt.minute),
                  info.label,
                  L10n.alarmCountdown(info.fireAt.difference(now)),
                ),
                maxLines: 1,
                style: AppTokens.rowSecondary.copyWith(color: primary),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 小节标题 + 整行水平 16 的留白（本节的行也走同一档水平内缩）。
  /// 标题本体是共享件 [SectionHeading]（v0.12.0 收口）。
  Widget _sectionTitleRow(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SectionHeading(title),
      ),
    );
  }

  Widget _shiftAlarmSection(BuildContext context, ShiftSource? chain,
      List<_ShiftAlarmEntry> shiftAlarms, {double bottomInset = 0}) {
    if (chain == null) {
      return const GlassLoading();
    }
    if (shiftAlarms.isEmpty) {
      return EmptyState(L10n.noUpcoming30);
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset),
      physics: const BouncingScrollPhysics(),
      itemCount: shiftAlarms.length,
      itemBuilder: (context, i) => _shiftAlarmTile(context, shiftAlarms[i]),
    );
  }

  Widget _customAlarmSection(BuildContext context, List<CustomAlarm> alarms,
      {double bottomInset = kFloatingActionInset, String? emptyHint}) {
    if (alarms.isEmpty) {
      // 与上面「班次闹钟」那处同一个角色、同一种形状 —— 收进同一个共享件，
      // 两处同时为空时留白一致（原先这里是 `fromLTRB(16,16,16,8)`、上面是
      // `fromLTRB(16,24,16,24)`，同屏两种空态留白）。
      //
      // [emptyHint] 给横屏双排用：那档的「新建闹钟」在标题行右上角，
      // 原句「点下方」会指错地方。
      return EmptyState(emptyHint ?? L10n.noCustomAlarms);
    }
    return ListView.builder(
      // 这是页面上最下面那段列表，而底部按钮条**悬浮**在它上面：不留底部空白
      // 的话最后一行会被压住（它的删除键点不到）。与待办页同一个常量。
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset),
      physics: const BouncingScrollPhysics(),
      itemCount: alarms.length,
      itemBuilder: (context, i) => _alarmTile(context, alarms[i]),
    );
  }

  Widget _bottomActionBar(BuildContext context) {
    // 宽屏下正文被 `CenteredContent` 限宽 720 并居中，这条按钮条也要跟着那个栏宽 ——
    // 不然它在 1280 的车机上从左边缘铺到右边缘，两台按钮孤零零挂在屏幕两端
    // （与待办页那颗「＋」是同一处毛病，2026-10-13 一起收）。
    final contentW = math.min(
        MediaQuery.sizeOf(context).width, AppLayout.maxContentWidth.toDouble());
    final width = contentW - 32;
    return SizedBox(
      // 工装 / 用例量它落点的抓手。
      key: const Key('alarm-action-bar'),
      width: width,
      height: 56,
      child: Row(
        children: [
          Expanded(
            child: GlassButton(
              primary: true,
              icon: const Icon(Icons.add_outlined),
              onPressed: () => _showAlarmDialog(),
              child: Text(L10n.newAlarm),
            ),
          ),
          const SizedBox(width: AppTokens.spaceMd),
          Expanded(
            child: GlassButton(
              icon: const Icon(Icons.bolt_outlined),
              onPressed: () => _testAlarm(context),
              child: Text(L10n.testAlarmShort),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shiftAlarmTile(BuildContext context, _ShiftAlarmEntry e) {
    final muted = AppTokens.inkMuted(context);
    return GlassTile(
      // 测试用抓手：按天的行 + 行里每条闹钟的块（`alarm-block-<天>-<序号>`）。
      // 「前一天」标记要断言**跟着各自那条走**，只能靠这个块定位。
      key: Key('alarm-day-row-${dayNumber(e.date)}'),
      translucentFill: false,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          GlassSwitch(
            value: e.enabled,
            onChanged: (v) async {
              await ref.read(appRepositoryProvider).setShiftAlarmOverride(e.date, v);
              _reschedule();
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.shift.name,
                  style: AppTokens.titleStrong.copyWith(
                    color: AppTokens.inkFor(Color(e.shift.color),
                        Theme.of(context).colorScheme.surface),
                  ),
                ),
                Text(
                  L10n.monthDayWeekday(e.date),
                  style: AppTokens.microText.copyWith(color: muted),
                ),
              ],
            ),
          ),
          // 这个班次当天有几条闹钟就列几行（时间 + 可选名字）；落在上班前一天的
          // 那条自己带一行「前一天」小字 —— 多条混排时标记必须跟着**各自那条**
          // 走，不标就会被读成班次当天的钟点（v0.8.9 用户问的正是这个）。
          //
          // **这一列必须 Flexible**：名字最长 12 个字，连着时间一起算下来可能超过
          // 这一行剩下的宽度 —— 不放 Flexible 的话行内会 RenderFlex 溢出
          // （release 下静默裁掉）。名字那一行自身再截断一次（独立审查提的）。
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var k = 0; k < e.shift.alarms.length; k++)
                  Column(
                    key: Key('alarm-block-${dayNumber(e.date)}-$k'),
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        e.shift.alarms[k].label == null ||
                                e.shift.alarms[k].label!.trim().isEmpty
                            ? _fmt(e.shift.alarms[k].minute)
                            : '${_fmt(e.shift.alarms[k].minute)} '
                                '${e.shift.alarms[k].label!.trim()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTokens.titleStrong,
                      ),
                      // 不落在班次当天时标一下：只写钟点会被读成班次当天
                      // （16:30–次日 00:30 的 00:15 就是这一类）。
                      if (_dayMarkerOf(e.shift, e.shift.alarms[k])
                          case final marker?)
                        Text(
                          marker,
                          style: AppTokens.microText.copyWith(color: muted),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _alarmTile(BuildContext context, CustomAlarm a) {
    return GlassTile(
      translucentFill: false,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      onTap: () => _showAlarmDialog(a: a),
      child: Row(
        children: [
          GlassSwitch(
            value: a.enabled,
            onChanged: (v) async {
              await ref.read(appRepositoryProvider).setCustomAlarmEnabled(a, v);
              _reschedule();
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _fmt(a.hour * 60 + a.minute),
                  style: AppTokens.sectionTitle,
                ),
                Text(
                  _repeatLabel(a),
                  style: AppTokens.microText
                      .copyWith(color: AppTokens.inkMuted(context)),
                ),
              ],
            ),
          ),
          // **不画编辑笔**（2026-11-15 用户定）：整行本来就点得开编辑弹窗，铅笔只是
          // 把「可点」又说了一遍 —— 与待办行同一条理由、同一种处理（D7 的例外清单）。
          GlassDeleteButton(
            // 与待办列表同理：行尾用紧凑形态，别让一屏几行的列表挂满红圆。
            compact: true,
            onPressed: () async {
              await ref.read(appRepositoryProvider).deleteCustomAlarm(a);
              _reschedule();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _reschedule() async {
    // 直接查库拿最新排班 + 闹钟 + 按天覆盖 + 待办，避免刚增删改后 Riverpod 流
    // 还未刷新导致漏排/错排。
    await AlarmService.rescheduleAll(ref.read(appRepositoryProvider));
  }

  Future<void> _testAlarm(BuildContext context) async {
    try {
      await AlarmService.testAlarm();
      if (context.mounted) {
        showGlassSnack(
          context,
          L10n.testAlarmScheduled,
          icon: Icons.check_circle_outlined,
          iconColor: AppTokens.success,
        );
      }
    } catch (e) {
      if (context.mounted) {
        showGlassSnack(
          context,
          '${L10n.testAlarmFailed}$e',
          icon: Icons.error_outlined,
          iconColor: AppTokens.danger,
        );
      }
    }
  }

  /// 新建（[a] 为 null）或编辑（[a] 非空）自定义闹钟。
  void _showAlarmDialog({CustomAlarm? a}) {
    final isEdit = a != null;
    // 默认钟点必须与下面那行日期用同一个时钟（`dateOnly(appNow())`）。原先这里是
    // `TimeOfDay.now()`：两个时钟一旦不同步（钉住时钟的用例就是），默认落点就总在
    // 「此刻」之后，`nextOnceDate` 的顺延那一支永远走不到 —— 用例绿着，却什么都没验。
    final now = TimeOfDay.fromDateTime(appNow());
    var time = TimeOfDay(hour: a?.hour ?? now.hour, minute: a?.minute ?? now.minute);
    // 默认「一次性」：新建自定义闹钟里绝大多数就是「响这一次」，响过之后
    // `deleteExpiredOnceAlarms` 会把它收走，不用用户自己回来删。编辑既有闹钟时
    // 当然还是读存下来的那个值。
    var repeatType = a?.repeatType ?? 0; // 0=一次性 1=每天 2=每周
    // 用户选的日期，**保持原样不动**（新建时就是今天）。真正会响的那天由
    // `_onceDate` 派生 —— 时间默认此刻、写「今天」的话那一刻已经过去了，这一条
    // 既不会响也会被自动删掉（见 `nextOnceDate`）。
    //
    // 这里不能「改钟点时就把 `onceDate` 就地改写成结果」：默认值一顺延到明天，
    // 用户再把钟点往前调回今天，就再也回不到今天了 —— 派生而不是回写，才不会
    // 把默认值当成用户的选择。
    var onceDate = a?.onceDate ?? dateOnly(appNow());
    DateTime onceDateAt(int hour, int minute) => nextOnceDate(
        now: appNow(), chosen: onceDate, hour: hour, minute: minute);
    var weekdays = a?.weekdays ?? 0;
    if (repeatType == 2 && weekdays == 0) {
      weekdays = 1 << (appNow().weekday - 1);
    }

    showGlassDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => GlassDialog(
          title: isEdit ? L10n.editAlarm : L10n.newAlarm,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassValueRow(
                key: const Key('alarm-time-row'),
                label: L10n.time,
                value: _fmt(time.hour * 60 + time.minute),
                valueStyle: AppTokens.sectionTitle,
                onTap: () async {
                  final p = await showGlassTimePicker(
                      context, initialTime: time);
                  if (p != null) setState(() => time = p);
                },
              ),
              GlassSegment(
                count: 3,
                selectedIndex: repeatType,
                onSelected: (i) => setState(() => repeatType = i),
                itemBuilder: (i, selected) => Text(
                  [L10n.once, L10n.daily, L10n.weekly][i],
                  // 基线 13px：未选中 w500、选中 w700。13 档最重的角色是 w600 的
                  // labelSecondary，两个分支都由这里显式给字重，按 spec 走 copyWith。
                  style: AppTokens.labelSecondary.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (repeatType == 0)
                GlassValueRow(
                  key: const Key('alarm-date-row'),
                  label: L10n.date,
                  // 这一行写的是**真正会响的那天**（`onceDateAt` 派生），不是用户
                  // 选的那个原始日期 —— 两者只在「选的那天已经过去」时才不同。
                  value: L10n.monthDay(onceDateAt(time.hour, time.minute)),
                  onTap: () async {
                    final p = await showGlassDatePicker(
                      context,
                      initialDate: onceDateAt(time.hour, time.minute),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (p != null) setState(() => onceDate = dateOnly(p));
                  },
                ),
              if (repeatType == 2)
                // 与重复待办弹窗共用同一个控件（`core/widgets/glass_weekday_picker.dart`）：
                // 那段配方原来内联在这里，抄第二份必然抄歪，而抄歪不会报错。
                // **触觉也由那个控件自己发**（`Haptics.select()`，「选中变了」），
                // 这里不许再补一记 —— 一次操作震两下比一下信息量更少。
                GlassWeekdayPicker(
                  value: weekdays,
                  onChanged: (v) => setState(() => weekdays = v),
                ),
            ],
          ),
          actions: [
            GlassActionButton(
              onPressed: dialogCloser(context),
              label: L10n.cancel,
            ),
            const SizedBox(width: 8),
            GlassActionButton(
              variant: GlassActionVariant.primary,
              onPressed: () async {
                // 一周重复但一天都没选 = 这一下什么也没做，锁当帧放开。
                if (repeatType == 2 && weekdays == 0) return;
                // 关窗回调在 await 之前取好，且只在自己这层还是最上层时才 pop：
                // 连点两次「添加」会插两条自定义闹钟并 pop 两次，第二次 pop 掉的是
                // App 唯一那层路由 = 整屏纯黑（与待办那个 bug 同一形状）。
                final close = dialogCloser(context);
                final repo = ref.read(appRepositoryProvider);
                // 一次性闹钟的日期在这里**再派生一次**：用户可能开着窗一直没动，
                // 那个钟点已经过去了。写库的必须是「下一次出现」，否则这一条不会
                // 响、还会被 `deleteExpiredOnceAlarms` 收走。
                final onceAt =
                    repeatType == 0 ? onceDateAt(time.hour, time.minute) : null;
                if (isEdit) {
                  await repo.updateCustomAlarm(
                    a,
                    hour: time.hour,
                    minute: time.minute,
                    repeatType: repeatType,
                    onceDate: onceAt,
                    weekdays: repeatType == 2 ? weekdays : 0,
                  );
                } else {
                  await repo.addCustomAlarm(
                    hour: time.hour,
                    minute: time.minute,
                    repeatType: repeatType,
                    onceDate: onceAt,
                    weekdays: repeatType == 2 ? weekdays : 0,
                  );
                }
                close();
                _reschedule();
              },
              label: isEdit ? L10n.save : L10n.add,
            ),
          ],
        ),
      ),
    );
  }
}

class _ShiftAlarmEntry {
  const _ShiftAlarmEntry(this.date, this.shift, this.enabled);
  final DateTime date;
  final ShiftClass shift;
  final bool enabled;
}

String _repeatLabel(CustomAlarm a) {
  switch (a.repeatType) {
    case 0:
      return a.onceDate != null
          ? '${L10n.once} · ${L10n.monthDay(a.onceDate!)}'
          : L10n.once;
    case 2:
      final days = <String>[];
      for (var wd = 1; wd <= 7; wd++) {
        if ((a.weekdays & (1 << (wd - 1))) != 0) {
          days.add(L10n.weekday(wd - 1));
        }
      }
      return '${L10n.weekly} · ${days.join(L10n.isEn ? ', ' : '、')}';
    default:
      return L10n.daily;
  }
}

String _fmt(int minutes) {
  final h = (minutes ~/ 60).toString().padLeft(2, '0');
  final m = (minutes % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

/// 这条闹钟不落在班次当天时的标记（`前一天` / `次日`）；落在当天返回 null。
///
/// 只写钟点会被读成班次当天 —— 16:30–次日 00:30 的 00:15 一旦只写「00:15」，
/// 看着就像上班前的那个凌晨（比上班早 16 小时）。
String? _dayMarkerOf(ShiftClass shift, ShiftAlarm alarm) =>
    switch (alarmDayAnchor(shift, alarm)) {
      AlarmDayAnchor.prev => L10n.prevDay,
      AlarmDayAnchor.next => L10n.nextDayMarker,
      AlarmDayAnchor.same => null,
    };
