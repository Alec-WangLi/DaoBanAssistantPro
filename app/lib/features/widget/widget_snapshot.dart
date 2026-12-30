// 桌面小组件的快照生成 —— 纯函数，无 Flutter 渲染依赖、不读挂钟、不碰 Channel。
//
// 这个文件是整条链路的**唯一**智能所在：原生侧（Kotlin 的 WidgetRenderer）
// 只是个排版器，它不知道今天是几号、不会算班次、也不会做中英切换。所有判断都在
// 这里出结论，原样贴到桌面上。
//
// 为什么不把轮转规则抄一份到 Kotlin 让原生自己算：两份引擎就是两个 bug 源，
// 而 `shift_rotation.dart` 里 `dayOverrides` 那套语义（覆盖只在 `shiftOn` 这
// 一层生效、`teamShift` 不查覆盖）抄一遍必抄错。
//
// ⚠️ 一条容易腐坏的不变量：**相对文案按「偏移」索引，不按「日期」烘焙**。
// 若把「明天」二字烘进 days[i] 里，那么跨过一次零点、days[i] 变成今天之后，
// 那一格会自称「明天」—— 卡片理直气壮地写错，而且没有任何东西会报错。
// 所以日期固有的东西（`dateShort` / `weekday` / `timeRange`）按日期烘焙，
// 相对的三个词（今天/明天/后天）放在顶层 `labels` 里，由渲染方按当时的日期取。
library;

import '../../core/l10n.dart';
import '../../domain/day_extra.dart';
import '../../domain/day_leave_display.dart';
import '../../domain/day_summary.dart';
import '../../domain/lunar_info.dart';
import '../../domain/salary_config.dart';
import '../../domain/schedule_chain.dart';
import '../../domain/shift_rotation.dart';
import '../../domain/shift_stats.dart';
import '../calendar/calendar_lane_view.dart';

/// 快照格式版本。原生按它判断能不能解析 —— 对不上就按「无快照」走降级态。
///
/// v2（2026-09-20）：窗口从「今天起 14 天」改成「按月对齐的绝对窗口」；
/// `days[]` 删 `abbrInk`、增 `lunarShort` / `lunarIsHoliday`；顶层增 `weekdays` / `months`。
/// 换版本号是有意的：升级时旧快照一律解不开 → 渲染占位态，直到第一次 push。
const int kWidgetSnapshotVersion = 2;

/// 窗口的**最大**天数。真正用多少由 [widgetWindow] 算：
/// 「−3 ~ +3 个月」共七个月，各自按 31 天算 → 217，再加末端那 42 格多出来的 41 天
/// 与起点补齐整周最多 6 天 = 231。取 240 留余量，由下面的断言兜住。
/// （2020–2035 逐日实算过，最坏就是 231。）
const int kWidgetSnapshotMaxDays = 240;

/// 快照窗口：`[−3月1日所在周的周一, +3月1日所在周的周一 + 41 天]`。
///
/// 为什么是**整周对齐的七个月**（v0.9.18 从三个月放宽的）：月历小组件画的是**连续的
/// 42 天**，并且能翻月 —— 那张卡能画的每一格都必须有数据，**能翻多远就等于窗口装了
/// 几个月**。放到 ±3 之后，往前能看一个季度，而且「多久不开 App 卡片才会退化」也从
/// 约一个月拉到约三个月。一条用例（`widget_snapshot_test.dart` 的「窗口覆盖…完整
/// 42 格」）把这条性质钉住了，改窗口时它会先红。
///
/// 代价只有快照 JSON 的大小（约 40–50 KB，一天约 140 字节），**协议版本不动**。
///
/// 仍然**含窗口里已经过去的天**：本周条要画得出「上周日~本周六」那种跨月的周，
/// 而翻到过去那几个月时那些天本来就是过去的。
({DateTime from, DateTime to}) widgetWindow(DateTime now) {
  final today = dateOnly(now); // UTC 纯日期，年月日即本地日历日
  // Dart 会把越界的 month 归一：month-3 = 0 → 去年 12 月，month+3 = 16 → 明年 4 月。
  final prevFirst = DateTime(today.year, today.month - 3, 1);
  final nextFirst = DateTime(today.year, today.month + 3, 1);
  final from = DateTime(
      prevFirst.year, prevFirst.month, prevFirst.day - (prevFirst.weekday - 1));
  // **终点是「下月 1 日所在周的周一 + 41 天」，不是「下月最后一天所在周的周日」**：
  // 那张卡画的是**连续 42 天**，起点是「该月 1 日所在周的周一」，而下月自己的 42 格
  // 会越过「下月最后一天所在的那个周日」。反例很好找 —— 下月是 2 月（28 天、1 日是
  // 周日）时，它的 42 格一直排到 3/8，而「2 月最后一天所在周的周日」是 3/1，
  // 差了整整一周。周一起步 42 天必然落在周日（41 mod 7 = 6），所以这里不用再对齐。
  final nextGridStart = DateTime(nextFirst.year, nextFirst.month,
      nextFirst.day - (nextFirst.weekday - 1));
  final to = DateTime(nextGridStart.year, nextGridStart.month,
      nextGridStart.day + 41);
  return (from: from, to: to);
}

/// 距下一次发薪还有几天（v0.15.14 工资工时卡）。
///
/// [payday] 是每月发薪日 1–31；当月没有这一天时**按当月最后一天算**（31 → 2 月
/// 28/29 日、4 月 30 日）。今天就是发薪日返回 0；否则返回未来最近一个发薪日的
/// 天数。非法 [payday]（0 / 越界）返回 null（卡上不显示发薪日）。
///
/// **按日烘焙**进 `days[].paydayInDays`：跨天刷新时原生只重渲染旧快照、不跑
/// Dart，所以规则只在 Dart 这一处，Kotlin 只读烘焙好的数字。
int? paydayDaysLeft(DateTime date, int payday) {
  if (payday < 1 || payday > 31) return null;
  final daysInThis = DateTime(date.year, date.month + 1, 0).day;
  final eff = payday > daysInThis ? daysInThis : payday;
  final d = date.day;
  if (d == eff) return 0;
  if (d < eff) return eff - d;
  final next = DateTime(date.year, date.month + 1, 1);
  final daysNext = DateTime(next.year, next.month + 1, 0).day;
  final effNext = payday > daysNext ? daysNext : payday;
  return (daysInThis - d) + effNext;
}

/// 生成快照。纯函数：当前时刻由 [now] 传入，不读 `DateTime.now()`。
///
/// [themeMode] 是 `'system' | 'light' | 'dark'` —— **模式，不是解析结果**。
/// 把 `system` 提前解析成 light/dark 存进来，「跟随系统」就变成了「跟随生成快照
/// 那一刻的系统」，用户傍晚切深色模式要等到下次 App 启动才跟上。
///
/// [chain] 而不是 `ShiftSchedule`：窗口是一个多月，**跨时段边界是常态** —— 每天
/// 归哪套方案由链回答。派生的好处是原生侧一个字都不用改（它本来就只是照着
/// `days[]` 排版）。
Map<String, Object?> buildWidgetSnapshot({
  required ScheduleChain? chain,
  required DateTime now,
  required String themeMode,
  required int accent,
  /// 今日**未完成**待办数。今日卡片上那个「N 项待办」徽章用它。
  /// 快照拿不到待办数据（那是 Drift 里的事），所以由调用方数好传进来。
  required int todayTodoCount,
  /// 按天调班备注（`day → scheduleId → 备注`）。
  ///
  /// v0.15.13 起与 [dayExtras] 一起合成当天在日历底栏信息卡上显示的用户备注行，
  /// **按日烘焙**进 `days[].note`（与 `shiftNote` 同理：跨天刷新时原生只重渲染旧
  /// 快照、不跑 Dart，挂 `todayCard` 的话每天过零点它就消失）。
  DayNotesByDay dayNotes = const <int, Map<int, String>>{},
  /// 按天请假 / 加班记录（`day → scheduleId → DayExtra`）—— 信息卡里的「请假备注」
  /// 「加班备注」行就来自这里。v0.15.14 起也参与 `days[].workMinutes` 的计算
  /// （与 `shiftStatsFor` 同一口径：班次时长扣请假 + 加班）。
  DayExtrasByDay dayExtras = const <int, Map<int, DayExtra>>{},
  /// 工资配置（v0.15.14）：只有 [salaryFeatureActive] 为真且配置已填过时，
  /// 发薪日与预计工资才会进快照。
  SalaryConfig? salaryConfig,
  /// 支持者功能是否生效（`supporterUnlocked && salaryEnabled`）。为假时快照里
  /// **不出现任何**发薪日 / 金额字段 —— 这是隐私与功能闸门的最后一道。
  bool salaryFeatureActive = false,
  /// 是否在桌面显示本月预计工资（工资设置页的开关，**默认关**）。
  bool showSalaryOnWidget = false,
  /// 本月预计应发（分，`salaryForCalendarMonth().grossBeforeTaxCents`），由调用方
  /// 在 [showSalaryOnWidget] 为真时算好传入；为假时即使传了也会被丢掉。
  int? salaryEstimateCents,
}) {
  final today = dateOnly(now);
  final nowMs = now.millisecondsSinceEpoch;
  final days = <Map<String, Object?>>[];
  final boundaries = <int>{};

  final window = widgetWindow(now);
  final dayCount = dayNumber(window.to) - dayNumber(window.from) + 1;
  assert(dayCount <= kWidgetSnapshotMaxDays, '窗口算出来 $dayCount 天，超出上限');

  // 工资 / 发薪两块的闸门：支持者功能生效 **且** 工资配置已填过。
  final salaryOn =
      salaryFeatureActive && salaryConfig != null && salaryConfig.isConfigured;
  final int? payday = salaryOn &&
          salaryConfig.payday >= 1 &&
          salaryConfig.payday <= 31
      ? salaryConfig.payday
      : null;
  // 金额默认不显示（隐私）：只有开关打开时才把预估金额格式化进快照。
  final int? salaryCents =
      salaryOn && showSalaryOnWidget ? salaryEstimateCents : null;
  final String? salaryText =
      salaryCents == null ? null : L10n.widgetSalaryEstimate(salaryCents);

  for (var i = 0; i < dayCount; i++) {
    // 本地日历日。`window.from` 是 UTC 纯日期取年月日重建成**本地**零点，
    // 这样下面减出来的毫秒数才落在用户所在时区的正确钟点上。
    final date = DateTime(window.from.year, window.from.month, window.from.day + i);
    final dayStart = date;
    // 真值：空白表（跟随法定节假日）没有班次定义，这里就是 null —— 卡片上那格
    // 只画日期与农历，**不替它断言今天上不上班**（v0.9.16 用户反馈）。
    // 「这一天有没有班表在管」是另一件事，见顶层 `hasSchedule`。
    // 当天生效的全部轨（主排班 slot 0、叠加 slot 1..3、手动临时 slot 4）。
    final lanes = chain?.shiftsOn(date) ?? const <DayShift>[];
    // B1（2026-12-30）：整天请假的轨在快照里显示成假别名（与 App 日历同一判据）。
    DayExtra? laneExtra(DayShift l) =>
        l.isManual || l.scheduleId == null
            ? null
            : dayExtras[dayNumber(date)]?[l.scheduleId];
    ShiftClass displayShift(DayShift l) =>
        displayShiftOf(l.shift, laneExtra(l));
    int displayColor(DayShift l) =>
        displayColorOf(l.displayColor, l.shift, laneExtra(l));
    // 主班次：主排班轨优先（shiftsOn 恒把它排在最前）；主排班当天无班
    // （空白表 / 无）时回退第一条轨；手动临时班次只在当天没有别的轨时才顶上。
    final mainLane = _mainLaneOf(lanes);
    final mainShift = mainLane?.shift;
    final extraLaneCount = lanes.length > 1 ? lanes.length - 1 : 0;

    // 本地零点也是边界：跨天要翻页。
    final nextMidnight = DateTime(date.year, date.month, date.day + 1);
    if (nextMidnight.millisecondsSinceEpoch > nowMs) {
      boundaries.add(nextMidnight.millisecondsSinceEpoch);
    }

    final timeParts = <String>[];
    // 工资工时卡：当天第一个工作班次的起止时刻（epoch 毫秒），按日烘焙。跨天右移后
    // 原生拿「今天 / 昨天」两行算倒计时目标（昨天夜班跨零点到今天的窗口也靠它）。
    int? workStartMs;
    int? workEndMs;
    for (final lane in lanes) {
      final s = displayShift(lane);
      if (s.startMinute == null || s.endMinute == null) continue;
      final start = dayStart.add(Duration(minutes: s.startMinute!));
      var end = dayStart.add(Duration(minutes: s.endMinute!));
      // 结束时间有两种表示法，都要接住：
      //   · endMinute < startMinute —— 跨午夜（20:30 → 08:30，end=510）
      //   · endMinute ≥ 1440      —— 24 小时班 / 24:00（480 → 1920）
      // 前者加一天；后者本身就落在次日，加了反而过头。
      if (!end.isAfter(start)) end = end.add(const Duration(days: 1));
      timeParts.add(L10n.timeRange(
        formatClock(s.startMinute!),
        formatClock(s.endMinute!),
        s.endsNextDay,
      ));
      if (!s.isRest && workStartMs == null) {
        workStartMs = start.millisecondsSinceEpoch;
        workEndMs = end.millisecondsSinceEpoch;
      }
      if (start.millisecondsSinceEpoch > nowMs) {
        boundaries.add(start.millisecondsSinceEpoch);
      }
      if (end.millisecondsSinceEpoch > nowMs) {
        boundaries.add(end.millisecondsSinceEpoch);
      }
    }
    final timeRange = timeParts.isEmpty ? null : timeParts.join(' / ');

    // 当天工时分钟：与统计页 / 工资页同一个 `shiftStatsFor`（正常工时扣请假 + 加班，
    // 整天请假不计；跨零点的夜班整段算在上班开始那天）。按日烘焙后，原生在渲染时
    // 把「本月、截至今天」的行求和就是「本月累计工时」，跨天不依赖 App 刷新。
    // 传 `isHoliday: (_) => false` 只跳过节假日计数（不影响分钟数），省掉每天一次
    // 节假日表查找。
    final dayWorkMinutes = shiftStatsFor(
      chain: chain,
      from: date,
      to: date,
      extras: dayExtras,
      isHoliday: (_) => false,
    ).totalMinutes;

    final lunar = lunarOf(date);
    days.add({
      'day': dayNumber(date),
      'weekday': L10n.weekday(date.weekday - 1),
      'dateShort': L10n.monthDay(date),
      'hasShift': lanes.isNotEmpty,
      'isRest': lanes.isEmpty ||
          lanes.every((e) => displayShift(e).isRest),
      'shiftName': lanes.map((e) => displayShift(e).name).join(' / '),
      'shiftAbbr': lanes.map((e) => displayShift(e).shortLabel).join(' / '),
      // 主排班恒在首位、主班次也优先取主排班（无则回退第一条），所以旧 color
      // 取的就是主班次的展示色，不需要另加 mainColor。
      'color': lanes.isEmpty ? 0 : displayColor(lanes.first),
      'timeRange': timeRange,
      // ── 桌面小组件整改 · 批次 1：主班次化（可选字段，只增不改）──
      // 旧 shiftName / shiftAbbr / timeRange / shiftNote / isRest 保留多轨 join
      // 语义（旧渲染器与旧快照回退依赖它们）；以下 main* 只描述主班次，下游
      // 渲染器改读它们后，附加排班不会再拼进周条 / 今日卡标题。
      'mainShiftName': mainShift == null ? '' : displayShift(mainLane!).name,
      'mainShiftAbbr':
          mainShift == null ? '' : displayShift(mainLane!).shortLabel,
      // 单一主班次时与旧 shiftNote 完全一致；多轨且主班次是休班时给 null ——
      // 否则卡片上会出现「休息日 · 不响闹钟」+「另 N 班」的自相矛盾。
      'mainShiftNote': mainShift == null
          ? null
          : (isFullDayLeave(mainShift, laneExtra(mainLane!)) ||
                  (extraLaneCount > 0 && displayShift(mainLane).isRest))
              ? null
              : alarmNote(displayShift(mainLane)),
      'mainTimeRange': mainLane == null || displayShift(mainLane).isRest
          ? null
          : _laneTimeRange(mainLane),
      'mainIsRest': mainShift == null || displayShift(mainLane!).isRest,
      'extraLaneCount': extraLaneCount,
      'extraLabel': extraLaneCount == 0
          ? null
          : L10n.widgetExtraShifts(extraLaneCount),
      // 月历格子的第三行。原生不查农历（那是 Dart 侧的事），所以按日期烘焙。
      //
      // 用 `cellLabel`（≤3 字 + 省略号）而不是 `shortLabel`：月历格子与 App 的
      // 日历格子是同一种窄格子（约 40dp、11sp），原生那边是 `maxLines=1` +
      // `ellipsize=end`。喂完整名字的话，「全民国防教育日」这种 7 字节日名会被
      // 原生截成「全民…」，而 App 里的同一天写着「全民国…」—— 同一天两个界面
      // 显示得不一样，而且这一版修的正是「农历显示不全」，桌面那张卡不该漏掉。
      // （今日卡用的是 `lunarFull`，不受影响。）
      'lunarShort': lunar.cellLabel,
      'lunarIsHoliday': lunar.isLegalHoliday,
      // 今日卡班次那一行后面的备注（「休息日 · 不响闹钟」/「闹钟 07:00」…）。
      // **挂在每条 day 上**（而不是 todayCard 里）：todayCard 只要跨天就整块留空，
      // 而小组件跨天刷新时**只重渲染旧快照、不跑 Dart** —— 挂那边等于每天过零点
      // 它消失、直到用户打开一次 App。
      'shiftNote': _lanesShiftNote(lanes, laneExtra),
      // v0.15.13：用户自己写的当天备注（调班备注 / 请假加班备注），与日历底栏
      // 信息卡同源同格式。挂每条 day 上（与 shiftNote 同理），跨天对表右移后跟着
      // 那一天走。没有备注的日子为 null（原生据此设 GONE，不占位）。
      'note': _userNoteForDay(
        chain: chain,
        date: date,
        dayExtras: dayExtras,
        dayNotes: dayNotes,
      ),
      // v0.15.14 工资工时卡：按日烘焙，跨天对表右移后跟着那一天走。
      'workStartMs': workStartMs,
      'workEndMs': workEndMs,
      'workMinutes': dayWorkMinutes,
      'paydayInDays': payday == null ? null : paydayDaysLeft(date, payday),
      // v1 的 `abbrInk`（`AppTokens.onSolid` 算出的胶囊字色）在本版**删掉**：
      // 胶囊底从实心班次色改成 14% 淡染后，`onSolid` 给的黑/白字在淡染底上是错的
      // （深色班次的淡染底接近白，它却会给白字）。字色改走原生 `wg_ink_*`。
    });
  }

  final sorted = boundaries.toList()..sort();

  // 今日卡片的数据。它**按日期烘焙**（农历、待办数、其他班组都是「今天」这一天的），
  // 所以带上自己的 `day` —— 跨天之后原生对表发现对不上，就走降级态而不是把旧数据
  // 当成今天显示（见 spec §6 的 ⚠️）。
  final todayDate = DateTime(today.year, today.month, today.day);
  final lunar = lunarOf(todayDate);
  // 「其他班组」与「有没有调过班」问的都是**今天所属的那一套** —— 跨时段之后
  // 它可能不是「当前方案」，这正是这一块要改的原因。
  final todaySchedule = chain?.scheduleOn(todayDate);
  final crews = <Map<String, Object?>>[];
  if (todaySchedule != null && !todaySchedule.isBlank) {
    for (var i = 0; i < todaySchedule.teamCount; i++) {
      if (i == todaySchedule.ourTeamIndex) continue; // 只看别人
      final t = todaySchedule.teamShift(i, todayDate);
      if (t == null) continue;
      final name = i < todaySchedule.teamNames.length
          ? todaySchedule.teamNames[i]
          // 兜底走既有的 L10n.defaultTeamName —— 它自己的注释写着「唯一来源…
          // 免得两处各写一份、英文界面下漏出中文」。不要学 App 的信息卡内联写
          // `i + 1` + 中英三元（那是既有的疤，别再抄一份）。
          : L10n.defaultTeamName(i);
      crews.add({'name': name, 'abbr': t.shortLabel, 'color': t.color});
    }
  }
  final todayCard = {
    'day': dayNumber(todayDate),
    'lunarShort': lunar.shortLabel,
    'lunarIsHoliday': lunar.isLegalHoliday,
    'lunarFull': lunar.fullDescription,
    'adjusted': _mainLaneOf(
          chain?.shiftsOn(todayDate) ?? const <DayShift>[],
        )?.adjusted ??
        false,
    'todoCount': todayTodoCount,
    // 徽章上的**文字**也在这里给全 —— 原生不许有中文字面量，而
    // `'$n 项待办'` / `'$n todos'` 是双语的。没有待办时给 null，原生据此隐藏徽章。
    'todoBadge': todayTodoCount > 0 ? L10n.todoCount(todayTodoCount) : null,
    'crews': crews,
  };

  return {
    'v': kWidgetSnapshotVersion,
    'genAtMs': nowMs,
    'lang': L10n.locale,
    'themeMode': themeMode,
    'accent': accent,
    // 「链上有没有**任何一套在用**的方案」—— 空白表（跟随法定节假日）也算，
    // 它整月都画得出「上班 / 休息」。原先问的是 `hasCycle`（「有没有班次可挑」，
    // 那是长按拖选与「调整班次」的闸门口径），于是只有一套法定班次的人，桌面上
    // 写着「还没有排班，点一下去设置」（2026-09-30 用户反馈的同一类错）。
    'hasSchedule': chain?.hasAnySchedule ?? false,
    'emptyHint': L10n.widgetEmptyHint,
    // 批次 5 空态两级层级（可选字段；旧快照没有时原生隐藏标题、退回只有提示）。
    'emptyTitle': L10n.widgetEmptyTitle,
    // 批次 5 无障碍语义模板（可选字段；旧快照没有时原生退回日期+最简拼串）。
    'a11y': {
      'openApp': L10n.widgetA11yOpenApp,
      'weekRoot': L10n.widgetA11yWeekRoot,
      'weekCol': L10n.widgetA11yWeekCol,
      'todayCard': L10n.widgetA11yTodayCard,
      'monthRoot': L10n.widgetA11yMonthRoot,
      'monthCell': L10n.widgetA11yMonthCell,
      'monthPrev': L10n.widgetA11yMonthPrev,
      'monthNext': L10n.widgetA11yMonthNext,
      'monthToday': L10n.widgetA11yMonthToday,
      'monthTitle': L10n.widgetA11yMonthTitle,
    },
    // 今日卡班组行前面那四个字。Kotlin 里不许有用户可见的中文字面量，所以这个
    // 「标签」也得由快照下发 —— 它看着是个常量，但它是**文案**。
    'otherCrews': L10n.otherCrews,
    'labels': {
      'today': L10n.widgetToday,
      'tomorrow': L10n.widgetTomorrow,
      'dayAfter': L10n.widgetDayAfter,
      'adjusted': L10n.adjusted,
    },
    'boundaries': sorted,
    'days': days,
    // 月历卡**标题行**那七个格：单字（「一 二 … 日」），与 App 日历页同一份文案
    // （`L10n.weekdays`）。**别换回 `L10n.weekday(i)`**（那是「周一」）—— 用户
    // 2026-10-15：「月视图跟 App 里的界面差别挺大」，第一条就是它。
    // ⚠️ 周条那一列与今日卡读的是 `days[].weekday`，是另一条路，不受这里影响。
    'weekdays': L10n.weekdays,
    'months': _monthsInWindow(window.from, window.to, chain),
    'todayCard': todayCard,
    // v0.15.14 第 4 张卡「工资 / 工时」：文案与（可选的）预计工资。
    // 工资/发薪两块受支持者开关控制；金额另受 showSalaryOnWidget 开关（默认关）
    // 控制 —— 未开启时 salaryText / salaryMonth 都是 null，快照里没有任何金额。
    'workCard': {
      'payday': payday,
      'salaryText': salaryText,
      'salaryMonth': salaryText == null ? null : today.year * 100 + today.month,
      'labels': {
        'toStart': L10n.widgetWorkToStart,
        'toEnd': L10n.widgetWorkToEnd,
        'done': L10n.widgetWorkDone,
        'rest': L10n.widgetWorkRest,
        'noShift': L10n.widgetWorkNoShift,
        'hoursLabel': L10n.widgetWorkHoursLabel,
        'hourUnit': L10n.widgetWorkHourUnit,
        'minUnit': L10n.widgetWorkMinuteUnit,
        'unitSep': L10n.widgetWorkUnitSep,
        'paydayToday': L10n.widgetWorkPaydayToday,
        'paydayFormat': L10n.widgetWorkPaydayFormat,
      },
    },
  };
}

/// 某天在信息卡上会显示的用户备注行（调班备注 / 请假加班备注），按行用 `\n` 拼成一串。
///
/// **直接复用日历的 [buildLaneDayView]**（筛选取「全部层」，与信息卡默认视图同一
/// 口径），不在这里另写一份「备注：…」的格式 —— 两个界面同一天必须显示得一模
/// 一样，而格式（`L10n.shiftNoteLine` / `L10n.dayExtraNoteLine` 与多轨前缀）
/// 只有那一份实现。没有任何备注的日子直接返回 null，不白跑一遍层视图。
String? _userNoteForDay({
  required ScheduleChain? chain,
  required DateTime date,
  required DayExtrasByDay dayExtras,
  required DayNotesByDay dayNotes,
}) {
  if (dayExtras.isEmpty && dayNotes.isEmpty) return null;
  final d = dayNumber(date);
  if (dayExtras[d] == null && dayNotes[d] == null) return null;
  final lines = buildLaneDayView(
    chain: chain,
    date: date,
    filter: LaneViewFilter.all,
    extras: dayExtras,
    notes: dayNotes,
  ).noteLines;
  if (lines.isEmpty) return null;
  return lines.map((l) => l.text).join('\n');
}

/// 窗口覆盖到的月份（含起止月），升序。月历标题行按「年-月」查它。
///
/// 每条还带一个 `tally`（今日卡最后那行「本月 大休13 · 白7 …」）。**按月在
/// 这里给一份、而不是逐日烘**：它是按月的量，逐日烘会让快照多背两三百份一模
/// 一样的串；而原生拿当天的 `day` 反算年月再查这张表，跨天与翻月都自动是对的
/// （窗口覆盖到的月份都有，翻到窗口外就查不到 —— 那时那一行不画）。
List<Map<String, Object?>> _monthsInWindow(
    DateTime from, DateTime to, ScheduleChain? chain) {
  final out = <Map<String, Object?>>[];
  var y = from.year, m = from.month;
  while (y < to.year || (y == to.year && m <= to.month)) {
    out.add({
      'y': y,
      'm': m,
      'title': L10n.yearMonth(DateTime(y, m)),
      'tally': _widgetMonthTallyFor(chain, DateTime(y, m)),
    });
    if (++m > 12) {
      m = 1;
      y++;
    }
  }
  return out;
}

/// 某天桌面要展示的**主班次**轨。
///
/// 规则（2026-12-23 用户拍板）：主排班轨（`!isOverlay && !isManual`，slot 0）优先；
/// 主排班当天无班（空白表 / 无）时回退到第一条生效轨；手动临时班次（slot 4）在
/// 有别的轨时只算「另 N 班」——`shiftsOn` 本来就把它排在最后，所以这里天然成立。
DayShift? _mainLaneOf(List<DayShift> lanes) {
  if (lanes.isEmpty) return null;
  for (final lane in lanes) {
    if (!lane.isOverlay && !lane.isManual) return lane;
  }
  return lanes.first;
}

/// 单条轨的时间串；缺开始 / 结束分钟时为 null（与旧单轨 `timeRange` 同一格式，
/// 含跨午夜与 24 小时规则）。
String? _laneTimeRange(DayShift lane) {
  final s = lane.shift;
  if (s.startMinute == null || s.endMinute == null) return null;
  return L10n.timeRange(
    formatClock(s.startMinute!),
    formatClock(s.endMinute!),
    s.endsNextDay,
  );
}

String? _lanesShiftNote(
    List<DayShift> lanes, DayExtra? Function(DayShift) laneExtra) {
  if (lanes.isEmpty) return null;
  final notes = <String>[
    for (final e in lanes)
      if (!isFullDayLeave(e.shift, laneExtra(e)))
        alarmNote(displayShiftOf(e.shift, laneExtra(e))),
  ];
  return notes.isEmpty ? null : notes.join(' / ');
}

/// 桌面今日卡的「本月统计」：**只计主班次**，每天至多计一次。
///
/// 与 App 信息卡共用的 [monthTallyFor]（逐轨计数，附加排班那天会重复计入）有意
/// 分叉 —— 桌面那一行太窄，多轨会把「白26 · 休41 · …」撑到溢出；App 侧维持原
/// 口径不动。输出格式与 [monthTallyFor] 逐字相同，单轨排班下结果完全一致。
String? _widgetMonthTallyFor(ScheduleChain? chain, DateTime month) {
  if (chain == null) return null;
  final counts = <String, int>{};
  final days = DateTime(month.year, month.month + 1, 0).day;
  for (var d = 1; d <= days; d++) {
    final date = DateTime(month.year, month.month, d);
    final main = _mainLaneOf(chain.shiftsOn(date));
    if (main == null) continue;
    final label = main.shift.shortLabel;
    counts.update(label, (n) => n + 1, ifAbsent: () => 1);
  }
  if (counts.isEmpty) return null;
  final parts = [for (final e in counts.entries) '${e.key}${e.value}'];
  // 批次 5：桌面今日卡用「本月班次」区别于工作块的「本月工时」；App 日历信息卡的
  // monthTallyFor 仍用「本月统计」，口径与文案都不动。
  return '${L10n.widgetMonthTally} ${parts.join(' · ')}';
}
