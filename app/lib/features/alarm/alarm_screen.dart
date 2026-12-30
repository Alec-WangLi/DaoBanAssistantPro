import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';
import '../../core/app_sizes.dart';
import '../../core/clock.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/layout.dart';
import '../../core/lifecycle.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/centered_content.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_delete_button.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_loading.dart';
import '../../core/widgets/glass_pill.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../core/widgets/glass_switch.dart';
import '../../core/widgets/seasonal_ornament.dart';
import '../../core/widgets/section_heading.dart';
import '../../data/app_repository.dart';
import '../../domain/custom_alarm_rule.dart';
import '../../domain/day_extra.dart';
import '../../domain/day_leave_display.dart';
import '../../domain/schedule_chain.dart';
import '../../domain/shift_ref.dart';
import '../../domain/shift_rotation.dart';
import '../../state/app_settings.dart';
import 'alarm_service.dart';
import 'custom_alarm_dialog.dart';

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
    final overlayOverrides =
        ref.watch(shiftOverlayAlarmOverridesProvider).valueOrNull ??
            const <int, Map<int, bool>>{};
    final dayExtras = ref.watch(dayExtrasProvider).valueOrNull ??
        const <int, Map<int, DayExtra>>{};
    ref.watch(appSettingsProvider.select((s) => s.language)); // 语言切换时重建（**只订阅语言** —— 全量 watch 会让拨触觉开关也白重建整页）

    final now = appNow();
    final today = dateOnly(now);
    final shiftAlarms = <_ShiftAlarmEntry>[];
    if (chain != null) {
      for (var i = 0; i < 30; i++) {
        final date = today.add(Duration(days: i));
        final day = dayNumber(date);
        final lanes = chain.shiftsOn(date);
        for (final lane in lanes) {
          final t = lane.shift;
          // B1（2026-12-30）：整天请假的那一轨不排闹钟（planShiftAlarms 同判据），
          // 「未来 30 天」列表也不显示它的原班次行。
          if (isFullDayLeave(
              t,
              lane.isManual || lane.scheduleId == null
                  ? null
                  : dayExtras[day]?[lane.scheduleId])) {
            continue;
          }
          // 手动临时班次的总开关关着时那一行仍要保留（合成班次的 alarmEnabled
          // 表示「配没配提醒」），由 enabled 值画成关；主轨 / 叠加沿用原判据。
          if (t.isRest ||
              t.alarms.isEmpty ||
              (!t.alarmEnabled && !lane.isManual)) {
            continue;
          }
          // 这个班次当天**只要还有没响过的闹钟**就保留这一行（响过的自动隐藏）。
          // 判据不能只看第一条 —— 见 `hasPendingShiftAlarm`。
          if (!hasPendingShiftAlarm(t, date, now)) continue;
          // 主轨与叠加轨各有各的按天开关，互不影响；手动临时班次的按天开关就是
          // 它自己那条记录上的总开关（只有这一天）。
          final enabled = lane.isManual
              ? lane.manualAlarmEnabled
              : lane.isOverlay
                  ? (lane.overlayId == null
                      ? true
                      : (overlayOverrides[lane.overlayId!]?[day] ?? true))
                  : (overrides[day] ?? true);
          shiftAlarms.add(_ShiftAlarmEntry(
            date,
            t,
            enabled,
            slot: lane.slot,
            sourceLabel: lane.sourceLabel,
            isOverlay: lane.isOverlay,
            isManual: lane.isManual,
            overlayId: lane.overlayId,
            showSource: lanes.length > 1,
          ));
        }
      }
    }
    // 下一次响铃：班次联动 + 自定义里最近的一条。**必须把两轨的按天开关一起传
    // 进去**，否则用户关掉某一天的闹钟后，摘要还停在原处（2026-11-25 实测报的）。
    // 没有排班链时自定义闹钟仍能算出下一次（自定义闹钟独立于排班）；一条都没有
    // 才返回 null，那一行不画。
    final NextAlarmInfo? nextAlarm = nextAlarmInfo(chain, alarms,
        now: now,
        overrides: overrides,
        overlayOverrides: overlayOverrides,
        leaveMinutes: leaveMinutesByLane(dayExtras));
    // 按班次的自定义闹钟与弹窗共用这一份可选班次（当前链 + 兜底 + 未结束时段；
    // 休班不排除）。
    final shiftChoices =
        chain?.shiftChoicesFrom(today) ?? const <ShiftChoice>[];

    // 横屏双排（v0.14.10）：**又矮又够宽**才分栏（手机横屏那一档）。
    //
    // 判据里不写「横着」：平板 / 车机的横屏（高 ≥ 480）单列本来就放得下两段
    // 列表，没有分栏的必要，改了反而动到别人已经在用的版式。竖屏与 200×400
    // 小窗也在 `isShort` / 宽阈值之外 —— 一律走单列那棵树，逐像素不变。
    final AppLayout layout = AppLayout.of(context);
    final bool twoColumn =
        layout.isShort && layout.availableWidth >= _kTwoColumnMinWidth;

    final Widget body = twoColumn
        ? _landscapeBody(context, chain, shiftAlarms, alarms, nextAlarm, now,
            shiftChoices)
        : _stackedBody(context, chain, shiftAlarms, alarms, nextAlarm, now,
            shiftChoices);

    return Scaffold(
      // 圣诞档（v0.14.31）：页面最上沿的 8dp 雪檐（关档原样返回、不套 Stack）。
      body: SafeArea(child: CenteredContent(child: SeasonalPageEave(child: body))),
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
    ScheduleChain? chain,
    List<_ShiftAlarmEntry> shiftAlarms,
    List<CustomAlarm> alarms,
    NextAlarmInfo? nextAlarm,
    DateTime now,
    List<ShiftChoice> shiftChoices,
  ) {
    final bool tiny = _isTinyWindow(context);
    // chain == null 是还在加载（转圈），不能当成「没有班次闹钟」把加载区收掉。
    final bool shiftEmpty = chain != null && shiftAlarms.isEmpty;
    final bool customEmpty = alarms.isEmpty;
    // 圣诞档（v0.14.31）：空态上方加一枚花环；极小窗（又矮又窄）不加 —— 那里
    // 连摘要都要让位，空态只能留文字（200×400 特大字号由 `text_fit_guard` 盯着）。
    final bool wreathAllowed = AppTokens.christmasPalette != null && !tiny;
    // 班次闹钟区收起时，自定义闹钟直接接在小节标题下面；未收起时保持原来的
    // 「班次列表吃剩余空间 + 自定义区」两段式。
    final Widget shiftSection = _shiftAlarmSection(context, chain, shiftAlarms,
        wreath: wreathAllowed);
    final Widget customSection = _customAlarmSection(context, alarms,
        shiftChoices: shiftChoices,
        wreath: wreathAllowed && shiftAlarms.isNotEmpty);
    return Column(
      children: [
        _titleRow(context, withActions: false),
        const SizedBox(height: 12),
        // 「下一次响铃」摘要：班次闹钟与自定义闹钟里最近的那一条。
        // 算法与真正排定共用一份（`nextAlarmInfo`），这里只负责画。
        //
        // **小窗（又矮又窄）不画**：那种尺寸下这一行会把下面的空态挤到 0 高
        // （`text_fit_guard` 的冒烟用例直接量到）。摘要是锦上添花，空态是
        // 功能缺失 —— 让位给后者。
        if (nextAlarm != null && !tiny) _nextAlarmStrip(context, nextAlarm, now),
        _sectionTitleRow(L10n.upcoming30),
        if (shiftEmpty)
          // 未来 30 天没有班次闹钟时，空态只占自己的自然高度（不再用
          // Expanded 撑满上半屏），让下面的自定义闹钟紧跟着提到上面。
          shiftSection
        else
          Expanded(child: shiftSection),
        const SizedBox(height: 8),
        // 小窗 + 没有自定义闹钟：这一段（小节标题 + 空态）**整段不画**。
        // 200×400 特大字号下它和悬浮按钮条争不出地方来。
        if (!(customEmpty && tiny)) _sectionTitleRow(L10n.customAlarms),
        if (shiftEmpty)
          // 班次区已经收起：自定义闹钟从标题下方立刻开始。列表/空态都放进
          // 剩余空间，空态自带的顶对齐会让两行说明挨在一起，不会悬在屏底。
          // 200×400 + 特大字号下空态也不画（与未收起时一致）。
          (customEmpty && tiny)
              ? const SizedBox.shrink()
              : Expanded(child: customSection)
        else if (customEmpty)
          // 班次列表有内容、自定义为空：标题 + 空态压到最下面，把中间的空间
          // 全给上面的班次列表（50/50 平分时空态白占半个屏）。
          //
          // **一律走非 flex 的 `Padding`** —— 非 flex 子件先按自然高度排完，
          // 上面那个 `Expanded` 的列表就会吃掉全部剩余空间，这块于是真的贴着
          // 底部。贴底就得给悬浮按钮条让位，否则提示正好被压住（老坑）。
          // 200×400 + 特大字号下固定内容会超出屏幕，小窗里这一句不画：入口
          // 是按钮条上的「新建闹钟」，那颗一直都在。
          tiny
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(
                      bottom: kFloatingActionInset - AppTokens.spaceLg),
                  child: customSection,
                )
        else
          Expanded(child: customSection),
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
    ScheduleChain? chain,
    List<_ShiftAlarmEntry> shiftAlarms,
    List<CustomAlarm> alarms,
    NextAlarmInfo? nextAlarm,
    DateTime now,
    List<ShiftChoice> shiftChoices,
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
                          bottomInset: kNavCapsuleInset,
                          wreath: AppTokens.christmasPalette != null),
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
                          emptyHint: L10n.noCustomAlarmsCorner,
                          shiftChoices: shiftChoices,
                          wreath: AppTokens.christmasPalette != null &&
                              shiftAlarms.isNotEmpty),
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
    final Widget base = Padding(
      // design-tokens-ignore: 显式 0 边距：这一侧不留白，0 不在节奏档内
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: withActions
          ? Row(
              children: [
                title,
                const Spacer(),
                GlassPill(
                  accent: true,
                  onTap: () => _openAlarmDialog(),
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
    // 圣诞档（v0.14.31 起；v0.14.32 改小圣诞树并修正落位）：单列档标题行右侧本来是
    // 空的 —— 右上角挂一棵迷你圣诞树；双排横屏档右侧那两颗胶囊要留着，不挂。
    // Stack 是整屏宽：`right: 16 + 4` 与「我的」页同一内容右缘内缩（那边 ListView
    // 自带 16 左右内边距，这边得补回 16）；`top: 6` 让 48 盒整棵落在 8dp 页顶雪檐
    // 下方（原 `top: -2` 会把树顶埋进雪檐里）。关档直接返回 base（不套 Stack）。
    if (withActions || AppTokens.christmasPalette == null) return base;
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: <Widget>[
        base,
        const Positioned(
          right: 20,
          top: 6,
          child: SeasonalOrnament(kind: SeasonalOrnamentKind.titleCluster),
        ),
      ],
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
      // design-tokens-ignore: 显式 0 边距：这一侧不留白，0 不在节奏档内
      padding: const EdgeInsets.fromLTRB(16, 0, 16, AppTokens.spaceSm),
      child: Row(
        key: const Key('alarm-next-summary'),
        children: [
          // 圣诞档（v0.14.31）：行首图标换成一只小金铃（同样的 12–14dp 小件）。
          if (AppTokens.christmasPalette != null)
            const SeasonalOrnament(kind: SeasonalOrnamentKind.miniBell)
          else
            AppIcon(AppIcons.alarmOn,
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

  /// 空态（v0.14.31 圣诞档）：[wreath] 为真且开着圣诞外观时，文字上方加一枚花环；
  /// 否则原样返回 [empty]（关档零变化）。花环不挡点击（挂件自带 IgnorePointer）。
  Widget _withWreath(Widget empty, {required bool wreath}) {
    if (!wreath || AppTokens.christmasPalette == null) return empty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SeasonalOrnament(kind: SeasonalOrnamentKind.wreath),
        empty,
      ],
    );
  }

  Widget _shiftAlarmSection(BuildContext context, ShiftSource? chain,
      List<_ShiftAlarmEntry> shiftAlarms,
      {double bottomInset = 0, bool wreath = false}) {
    if (chain == null) {
      return const GlassLoading();
    }
    if (shiftAlarms.isEmpty) {
      return _withWreath(
          EmptyState(L10n.noUpcoming30, key: const Key('alarm-shift-empty')),
          wreath: wreath);
    }
    return ListView.builder(
      // design-tokens-ignore: 显式 0 边距：这一侧不留白，0 不在节奏档内
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset),
      physics: const BouncingScrollPhysics(),
      itemCount: shiftAlarms.length,
      itemBuilder: (context, i) => _shiftAlarmTile(context, shiftAlarms[i]),
    );
  }

  Widget _customAlarmSection(BuildContext context, List<CustomAlarm> alarms,
      {double bottomInset = kFloatingActionInset,
      String? emptyHint,
      List<ShiftChoice> shiftChoices = const [],
      bool wreath = false}) {
    if (alarms.isEmpty) {
      // 与上面「班次闹钟」那处同一个角色、同一种形状 —— 收进同一个共享件，
      // 两处同时为空时留白一致（原先这里是 `fromLTRB(16,16,16,8)`、上面是
      // `fromLTRB(16,24,16,24)`，同屏两种空态留白）。
      //
      // [emptyHint] 给横屏双排用：那档的「新建闹钟」在标题行右上角，
      // 原句「点下方」会指错地方。
      return _withWreath(
          EmptyState(emptyHint ?? L10n.noCustomAlarms,
              key: const Key('alarm-custom-empty')),
          wreath: wreath);
    }
    return ListView.builder(
      // 这是页面上最下面那段列表，而底部按钮条**悬浮**在它上面：不留底部空白
      // 的话最后一行会被压住（它的删除键点不到）。与待办页同一个常量。
      // design-tokens-ignore: 显式 0 边距：这一侧不留白，0 不在节奏档内
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset),
      physics: const BouncingScrollPhysics(),
      itemCount: alarms.length,
      itemBuilder: (context, i) => _alarmTile(context, alarms[i], shiftChoices),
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
      height: AppSizes.sizeActionBar,
      child: Row(
        children: [
          Expanded(
            child: GlassButton(
              primary: true,
              icon: const Icon(AppIcons.add),
              onPressed: () => _openAlarmDialog(),
              child: Text(L10n.newAlarm),
            ),
          ),
          const SizedBox(width: AppTokens.spaceMd),
          Expanded(
            child: GlassButton(
              icon: const Icon(AppIcons.testAlarm),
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
    final day = dayNumber(e.date);
    // 主轨（或没有叠加时的单轨）保留原来的抓手上，叠加轨按 slot 加后缀，
    // 避免同一天多轨出现重复 Key。
    final rowKey = Key(e.slot == 0
        ? 'alarm-day-row-$day'
        : 'alarm-day-row-$day-s${e.slot}');
    final blockPrefix = e.slot == 0
        ? 'alarm-block-$day'
        : 'alarm-block-$day-s${e.slot}';
    final title = e.showSource
        ? '${e.sourceLabel} · ${e.shift.name}'
        : e.shift.name;
    final tint = Color(e.shift.color);
    return GlassTile(
      // 测试用抓手：按天的行 + 行里每条闹钟的块（`alarm-block-<天>-<序号>`）。
      // 「前一天」标记要断言**跟着各自那条走**，只能靠这个块定位。
      key: rowKey,
      translucentFill: false,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          // 每一轨都有独立的按天开关：主轨写 ShiftAlarmOverrides，叠加轨按
          // overlayId 写 ShiftOverlayAlarmOverrides —— 同一天可以只关其中一条轨。
          GlassSwitch(
            value: e.enabled,
            onChanged: (v) async {
              final repo = ref.read(appRepositoryProvider);
              if (e.isManual) {
                await repo.setManualShiftAlarmEnabled(day, v);
              } else if (e.isOverlay && e.overlayId != null) {
                await repo.setOverlayAlarmOverride(e.date, e.overlayId!, v);
              } else {
                await repo.setShiftAlarmOverride(e.date, v);
              }
              _reschedule();
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTokens.titleStrong.copyWith(
                    color: AppTokens.inkFor(tint,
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
                  Builder(builder: (context) {
                    final alarm = e.shift.alarms[k];
                    final fire = shiftAlarmFireAt(e.date, e.shift, alarm);
                    final clock = _fmt(fire.hour * 60 + fire.minute);
                    final label = alarm.label == null ||
                            alarm.label!.trim().isEmpty
                        ? clock
                        : '$clock ${alarm.label!.trim()}';
                    final marker = _dayMarkerOf(e.date, e.shift, alarm);
                    return Column(
                      key: Key('$blockPrefix-$k'),
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTokens.titleStrong,
                        ),
                        // 不落在班次当天时标一下：只写钟点会被读成班次当天
                        // （16:30–次日 00:30 的 00:15 就是这一类）。
                        if (marker != null)
                          Text(
                            marker,
                            style: AppTokens.microText.copyWith(color: muted),
                          ),
                      ],
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _alarmTile(BuildContext context, CustomAlarm a,
      List<ShiftChoice> shiftChoices) {
    final muted = AppTokens.inkMuted(context);
    final timeText = _fmt(a.hour * 60 + a.minute);
    final title = a.title.trim();
    final shiftNames =
        a.repeatType == customRepeatShift ? decodeShiftNames(a.shiftNames) : const <String>[];
    // 选过、但当前排班链里找不到的班次：按班次的自定义闹钟永远不会响，必须在
    // 列表里显式提示（与重复待办面板同一口径），否则用户以为设好了。
    final missing = shiftRefsMissing(shiftNames, shiftChoices);
    return GlassTile(
      key: Key('custom-alarm-tile-${a.id}'),
      translucentFill: false,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      onTap: () => _openAlarmDialog(a: a),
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
                  title.isEmpty ? timeText : '$timeText  $title',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: a.enabled
                      ? AppTokens.sectionTitle
                      : AppTokens.sectionTitle.copyWith(color: muted),
                ),
                Text(
                  customAlarmRuleLabel(
                    repeatType: a.repeatType,
                    onceDate: a.onceDate,
                    weekdays: a.weekdays,
                    shiftNames: shiftNames,
                    now: appNow(),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTokens.microText.copyWith(color: muted),
                ),
                if (missing.isNotEmpty)
                  Text(
                    L10n.shiftRuleMissing(missing),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTokens.microText.copyWith(
                        color: Theme.of(context).colorScheme.error),
                  ),
              ],
            ),
          ),
          // **不画编辑笔**（2026-11-15 用户定）：整行本来就点得开编辑弹窗，铅笔只是
          // 把「可点」又说了一遍 —— 与待办行同一条理由、同一种处理（D7 的例外清单）。
          GlassDeleteButton(
            // 与待办列表同理：行尾用紧凑形态，别让一屏几行的列表挂满红圆。
            compact: true,
            onPressed: () => _deleteAlarm(context, a),
          ),
        ],
      ),
    );
  }

  /// 删除自定义闹钟：破坏性动作先确认（D17：红按钮 + 写明后果与不可撤销）。
  Future<void> _deleteAlarm(BuildContext context, CustomAlarm a) async {
    final time = _fmt(a.hour * 60 + a.minute);
    final name = customAlarmLabel(a.title);
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (context) => GlassDialog(
        title: L10n.deleteCustomAlarmTitle,
        content: Text(L10n.deleteCustomAlarmContent(name, time)),
        actions: [
          GlassActionButton(
            onPressed: () => Navigator.pop(context, false),
            label: L10n.cancel,
          ),
          const SizedBox(width: 8),
          GlassActionButton(
            variant: GlassActionVariant.danger,
            onPressed: () => Navigator.pop(context, true),
            label: L10n.delete,
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(appRepositoryProvider).deleteCustomAlarm(a);
    await _reschedule();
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
          icon: AppIcons.success,
          iconColor: AppTokens.success,
        );
      }
    } catch (e) {
      if (context.mounted) {
        showGlassSnack(
          context,
          '${L10n.testAlarmFailed}$e',
          icon: AppIcons.error,
          iconColor: AppTokens.dangerInk(context),
        );
      }
    }
  }

  /// 新建（[a] 为 null）或编辑（[a] 非空）自定义闹钟。
  Future<void> _openAlarmDialog({CustomAlarm? a}) async {
    final chain = ref.read(activeScheduleProvider).valueOrNull?.chain;
    final today = dateOnly(appNow());
    await showCustomAlarmDialog(
      context,
      alarm: a,
      shiftChoices: chain?.shiftChoicesFrom(today) ?? const <ShiftChoice>[],
      fallbackShiftName: chain?.shiftOn(today)?.name,
    );
  }
}

class _ShiftAlarmEntry {
  const _ShiftAlarmEntry(
    this.date,
    this.shift,
    this.enabled, {
    this.slot = 0,
    this.sourceLabel = '',
    this.isOverlay = false,
    this.isManual = false,
    this.overlayId,
    this.showSource = false,
  });

  final DateTime date;
  final ShiftClass shift;
  final bool enabled;
  final int slot;
  final String sourceLabel;
  final bool isOverlay;

  /// 手动临时加的一班（开关写它自己那条记录的 alarmEnabled）。
  final bool isManual;

  /// 叠加排班行的行 id（主轨为 null）；叠加轨按天开关写覆盖表时要用。
  final int? overlayId;
  final bool showSource;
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
String? _dayMarkerOf(DateTime date, ShiftClass shift, ShiftAlarm alarm) {
  final fire = shiftAlarmFireAt(date, shift, alarm);
  final delta = dayNumber(fire) - dayNumber(date);
  if (delta < 0) return L10n.prevDay;
  if (delta > 0) return L10n.nextDayMarker;
  return null;
}
