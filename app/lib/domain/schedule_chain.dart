// app/lib/domain/schedule_chain.dart
//
// 多排班表按日期衔接：把「某天归哪套方案」这件事收敛到**一个**地方。
//
// 为什么单独一个文件：这条解析规则只要有两份实现，就迟早对不上，而症状是
// 「某几天显示成另一套班表的班」—— 不报错，且只有翻到那一天才看得见。
//
// 两条贯穿本文件的纪律：
//  · **日期比较一律走 `dayNumber`**（自 epoch 的天数）。透进来的日子可能是
//    UTC 纯日期、也可能带本地时分，而 `from`/`to` 由 drift 读回来是**本地**
//    DateTime —— 直接比 `DateTime` 在东八区就差 8 小时，边界那天静默判错。
//  · **三种「空」不能混**：两端都空 = 不参与衔接；只有 `to` = 不限起点；
//    只有 `from` = 一直持续。
library;

import '../core/l10n.dart';
import 'monthly_pattern.dart';
import 'shift_ref.dart';
import 'shift_rotation.dart';

/// 手动临时班次在 `DayShift.scheduleId` 上的哨兵值。
///
/// 它不是任何一套排班方案的行 id（自增 id 恒为正），于是按方案存取请假 / 覆盖
/// 的记录天然查不到它、也不该查到它。单独抽成常量，免得某处拿 `scheduleId ==
/// null` 当「没有方案」时把临时班次误判成老数据的「全局按天」口径。
const int kManualLaneScheduleId = -1;

/// 手动临时班次占用的原生闹钟轨号。
///
/// 主方案槽 0、叠加槽 1..3（上限 3 条），临时班次固定在槽 4；原生 id 空间
/// 每槽 600 个号（`alarm_service.dart` 的 `slot × 600 + …`），Kotlin 侧扫描
/// 0..9600，余量充足。
const int kManualLaneSlot = 4;

/// 手动临时加的一班：不挂任何周期，只属于某一天。
///
/// 「某天临时替班 / 临时支援」用。一天最多一条（主键是 [day]），时段、颜色、
/// 是否算夜班与开始 / 结束提醒都在这一条上；[alarmEnabled] 是闹钟页那颗按天
/// 总开关（关掉不清 [alarmStart] / [alarmEnd]，与班次的 alarmEnabled 同语义）。
class ManualShift {
  const ManualShift({
    required this.day,
    required this.name,
    this.abbr,
    required this.startMinute,
    required this.endMinute,
    this.color = 0xFF5B7FFF,
    this.isNight = false,
    this.alarmStart = true,
    this.alarmEnd = false,
    this.alarmEnabled = true,
  });

  /// 自 epoch 的天数（与 `dayNumber` 同口径）。
  final int day;

  final String name;
  final String? abbr;

  /// 分钟自当天午夜；结束早于开始按跨午夜班次解释（与 [ShiftClass] 同口径）。
  final int startMinute;
  final int endMinute;
  final int color;
  final bool isNight;
  final bool alarmStart;
  final bool alarmEnd;

  /// 闹钟总开关（闹钟页那一轨的开关写这里）。
  final bool alarmEnabled;

  /// 合成一条 [ShiftClass]：开始 / 结束提醒各对应一条上下班锚点闹钟。
  ///
  /// 总开关关着时这里仍把 `alarmEnabled` 定为「有没有配置提醒」——否则闹钟页
  /// 会连那一行都跳过，用户就再也找不到把开关拨回来的入口（与主轨班次的
  /// `alarmEnabled` 保留配置、由按天覆盖控制是否响是同一条思路；临时班次只有
  /// 一天，总开关就是它自己的按天开关）。
  ShiftClass toShiftClass() => ShiftClass(
        name: name,
        abbr: abbr,
        startMinute: startMinute,
        endMinute: endMinute,
        isNight: isNight,
        color: color,
        alarmEnabled: alarmStart || alarmEnd,
        alarms: [
          if (alarmStart)
            const ShiftAlarm(minute: 0, anchor: ShiftAlarmAnchor.shiftStart),
          if (alarmEnd)
            const ShiftAlarm(minute: 0, anchor: ShiftAlarmAnchor.shiftEnd),
        ],
      );

  /// 给 [DayShift.schedule] 用的单班次方案外壳（恒为这一天这一班）。
  ShiftSchedule toSchedule() => ShiftSchedule(
        name: name,
        anchorDate: DateTime.utc(2000, 1, 1),
        classes: [toShiftClass()],
        cycle: const [0],
        teamCount: 1,
        teamNames: [name],
        ourTeamIndex: 0,
        teamOffsets: const [0],
      );

  /// 信息卡定高 / 小组件重推指纹里代表这一条的那段。
  String get cacheToken => '$day|$name|${abbr ?? ''}|$startMinute|$endMinute|'
      '$color|$isNight|$alarmStart|$alarmEnd|$alarmEnabled';
}

/// 一条「叠加排班表」：在主链之外额外生效的一套路子。
///
/// 与 [ScheduleSpan] 不同，叠加不参与「今天归哪套」的唯一解 —— 主链照旧回答
/// 那一天的主方案，叠加只在这个答案之上再加一轨。同一天可以同时有多条叠加；
/// 每条都有自己的展示名/颜色/生效区间。
class ScheduleOverlay {
  const ScheduleOverlay({
    this.id,
    required this.scheduleId,
    required this.schedule,
    this.label,
    this.color,
    this.sortOrder = 0,
    this.enabled = true,
    this.startDate,
    this.endDate,
  });

  /// 行 id（`schedule_overlay_rows.id`）。
  final int? id;
  final int scheduleId;
  final ShiftSchedule schedule;

  /// 展示名；空串 / null 时回落到方案名。
  final String? label;

  /// 展示色；null = 跟班次自己的颜色走。
  final int? color;

  final int sortOrder;
  final bool enabled;
  final DateTime? startDate;
  final DateTime? endDate;

  String get displayLabel {
    final l = label?.trim();
    return (l == null || l.isEmpty) ? schedule.name : l;
  }

  bool covers(DateTime day) {
    final n = dayNumber(day);
    if (startDate != null && n < dayNumber(startDate!)) return false;
    if (endDate != null && n > dayNumber(endDate!)) return false;
    return true;
  }

  bool activeOn(DateTime day) => enabled && covers(day);

  ShiftClass? shiftOn(DateTime day) => schedule.shiftOn(day);

  bool adjustedOn(DateTime day) =>
      schedule.dayOverrides.containsKey(dayNumber(day));
}

/// 某天列表里的一条班次：主方案（slot 0）、某条叠加（slot 1..3）或手动临时班次
/// （slot 4，[isManual]）。
///
/// [scheduleId] 是**方案行 id**（写按天改班覆盖 / 闹钟槽位都要它），手动临时
/// 班次没有方案行，用哨兵 [kManualLaneScheduleId]；
/// [schedule] 是所属方案的领域模型（信息卡点开调班时列它的班次定义）。
class DayShift {
  const DayShift({
    required this.shift,
    required this.schedule,
    required this.scheduleId,
    required this.sourceLabel,
    this.sourceColor,
    this.isOverlay = false,
    this.isManual = false,
    this.overlayId,
    this.slot = 0,
    this.adjusted = false,
    this.manualAlarmEnabled = true,
  });

  final ShiftClass shift;
  final ShiftSchedule schedule;
  final int? scheduleId;

  /// 展示名：主方案 = 方案名；叠加 = 叠加的展示名（未填则方案名）；
  /// 手动临时班次 = [L10n.manualLaneLabel]。
  final String sourceLabel;

  /// 叠加自己配的颜色；null = 用班次颜色。
  final int? sourceColor;

  final bool isOverlay;

  /// 手动临时加的一班（不挂方案 / 周期，只属于某一天）。
  final bool isManual;

  final int? overlayId;

  /// 原生 id 的「轨」号：0 = 主方案，1.. = 叠加（与链里 overlays 的顺序对应），
  /// 4 = 手动临时班次（[kManualLaneSlot]）。
  final int slot;

  /// 这一天有没有被按天改班调过（属于这一轨所属的方案）。
  final bool adjusted;

  /// 手动临时班次自己的闹钟总开关（其余轨恒 true，按天覆盖在闹钟服务那边查）。
  final bool manualAlarmEnabled;

  /// 实际展示色：叠加指定了就用它，否则用班次色。
  int get displayColor => sourceColor ?? shift.color;
}

/// 时间线上的一段（**闭区间**，两端都可留空）。
class ScheduleSpan {
  const ScheduleSpan(
      {this.id, this.scheduleId, required this.schedule, this.from, this.to});

  /// **段**的行 id（`schedule_span_rows.id`）。
  ///
  /// 编辑 / 删除 / `conflictingSpans` 判「是不是自己」都用它。
  final int? id;

  /// **方案**的行 id（`shift_schedule_rows.id`）。[ScheduleChain.scheduleIdOn]
  /// 返回的是它 —— 按天改班的覆盖表主键是 `{scheduleId, day}`，要的是**方案**
  /// 的 id，不是段的。
  ///
  /// **两个 id 别搞混**：混了的症状是覆盖记到错的方案名下（不生效、也不报错）。
  final int? scheduleId;

  final ShiftSchedule schedule;

  /// null = 不限起点（一直往前）。**与「不参与衔接」不是一回事** —— 两端都空的
  /// 方案根本不会出现在 [ScheduleChain.spans] 里。
  final DateTime? from;

  /// null = 一直持续下去。
  final DateTime? to;

  /// 这一天在不在这个时段里。**闭区间：两端当天都算。**
  bool covers(DateTime day) {
    final n = dayNumber(day);
    if (from != null && n < dayNumber(from!)) return false;
    if (to != null && n > dayNumber(to!)) return false;
    return true;
  }

  @override
  String toString() => 'ScheduleSpan(${schedule.name}, $from..$to)';
}

/// 「某天归哪套方案」的**唯一**解析处（spec §2 ②）。
///
/// 规则：
///   1. 在 [spans] 里挑**覆盖那天、且起点最晚**的那一条；起点并列时取 id 大的
///      （后建的那套赢）。
///   2. 一条都没有 → [fallback]（当前方案，管所有没被时段覆盖的日子）。
///
/// **起点为空的按「一直往前」算**，也就是最不晚的那一档 —— 所以「～6月30日」
/// 这种只设终点的时段，会把 6/30 之前全占了，但输给任何有明确起点的段。
///
/// ---- 关于「重叠」----
///
/// **段之间不重叠是界面保证的**（保存前用 [conflictingSpans] 拦下 + 迁移规整过），
/// 所以正常情况下上面第 1 条只有唯一解。实现里那条「起点最晚的赢」因此**退化成
/// 一条防御性的 tiebreak**，只在库里真有重叠（脏数据 / 手工改库）时才会用到；
/// 留着它而不是「取列表里第一个」，是因为后者会让同一条数据换一次装配顺序就换个
/// 答案 —— 那是另一种静默的不确定。
///
/// **别把它的存在读成「重叠是允许的」**（v0.9.12 就是这么做的，代价是用户设了
/// 两套都占 9 月、得到其中一套还说不出为什么）。用户可见的语义已经是唯一解。
class ScheduleChain implements ShiftSource {
  const ScheduleChain({
    this.spans = const [],
    this.overlays = const [],
    this.manualShifts = const {},
    this.fallback,
    this.fallbackId,
  });

  /// 参与衔接的方案（设了任一端时段的那些）。
  final List<ScheduleSpan> spans;

  /// 叠加排班表（按 sortOrder → id 排好）。
  ///
  /// 没有叠加时为空，所有既有方法的返回值与从前逐字节相同。叠加的开关 /
  /// 生效区间在每条 [ScheduleOverlay] 自己身上；主链的 [scheduleOn] 一个字
  /// 都不受影响。
  final List<ScheduleOverlay> overlays;

  /// 手动临时班次：`dayNumber → ManualShift`。功能开关关闭时装配方给空表。
  final Map<int, ManualShift> manualShifts;

  /// 那天的手动临时班次（没有则 null）。
  ManualShift? manualShiftOn(DateTime day) => manualShifts[dayNumber(day)];

  /// 当前方案（`isCurrent`）。**老库全靠它**：两列都是 null 时 [spans] 为空，
  /// 每天都落到这里，行为与从前一字不差。
  final ShiftSchedule? fallback;

  /// 兜底那套方案的**行 id**。`ShiftSchedule` 是领域模型、不带 id，所以只能由
  /// 装配方（`assembleSchedules`）把它一起递进来。写按天覆盖要用（见 [scheduleIdOn]）。
  final int? fallbackId;

  /// 那天归哪套方案。
  ///
  /// 返回 null 只有一种情况：**那天没有被任何段覆盖，而「其余时间」是「无」**
  /// （用户明确设成了无，或者是还没有任何方案的空白库）—— 那时日历上那些天就是
  /// 没有排班。
  ShiftSchedule? scheduleOn(DateTime day) => _resolve(day).$1;

  /// 那天归哪套方案的**行 id**。
  ///
  /// 写按天改班的覆盖必须用它，**不能用「当前方案 id」**：覆盖表的主键是
  /// `{scheduleId, day}`，把属于另一套方案的那天记在当前方案名下 —— 那条覆盖
  /// 既不会生效、也不会报错，用户看到的是「改了班、日历纹丝不动」。
  /// 老库没有时段时它恒等于当前方案 id，与从前完全一致。
  int? scheduleIdOn(DateTime day) => _resolve(day).$2;

  (ShiftSchedule?, int?) _resolve(DateTime day) {
    ScheduleSpan? best;
    for (final s in spans) {
      if (!s.covers(day)) continue;
      if (best == null || _startsLater(s, best)) best = s;
    }
    // 返回的是**方案**的行 id（不是段的）—— 见 `ScheduleSpan.scheduleId`。
    if (best != null) return (best.schedule, best.scheduleId);
    return (fallback, fallbackId);
  }

  /// 那天有没有**任何一套班表在管**（与那天有没有班次**是两件事**）。
  ///
  /// 日历上那句「这段时间没有排班」用它判：只要「其余时间」或某一段接住了这一天，
  /// 就不该说没排班 —— **哪怕那套是空白表**（跟随法定节假日，`cycle` 为空、
  /// `shiftOn` 对它恒为 null）。空白表那套的语义是「我就当日历用」：格子只画日期与
  /// 农历、法定节假日标红，不替它断言今天上不上班（v0.9.16 用户反馈：「确实不应该
  /// 显示上班嘛，它本质上可能就想当个日历看」）。
  ///
  /// **别退回 `shiftOn(day) != null`**：那个判据把空白表当空库，于是只有一套法定
  /// 班次的人整张日历被那句指路盖住（v0.9.14 真机反馈，也正是这一对判据分家的原因）。
  bool hasScheduleOn(DateTime day) {
    if (manualShiftOn(day) != null) return true;
    if (scheduleOn(day) != null) return true;
    final primaryId = scheduleIdOn(day);
    for (final o in overlays) {
      if (o.scheduleId == primaryId) continue;
      if (o.activeOn(day)) return true;
    }
    return false;
  }

  @override
  ShiftClass? shiftOn(DateTime day) => scheduleOn(day)?.shiftOn(day);

  /// 这一天全部生效的班次，主方案在前、叠加按链里的顺序在后。
  ///
  /// 主方案为空白表（`shiftOn` 恒 null）就没有主那一条；叠加在指定区间内、
  /// 开关打开、且不是与当天主方案同一套时各出一条。**包含休班**（信息卡、
  /// 统计、按班次规则都要看得到「今天还叠加了一条休班」），由调用方自行决定
  /// 怎么展示 / 是否排闹钟。
  ///
  /// 没有叠加的链：结果至多一条（主方案有班次时），与从前只有 `shiftOn` 的
  /// 世界完全兼容。
  List<DayShift> shiftsOn(DateTime day) {
    final out = <DayShift>[];
    final primary = scheduleOn(day);
    final primaryId = scheduleIdOn(day);
    final primaryShift = primary?.shiftOn(day);
    if (primary != null && primaryShift != null) {
      out.add(DayShift(
        shift: primaryShift,
        schedule: primary,
        scheduleId: primaryId,
        sourceLabel: primary.name,
        slot: 0,
        adjusted: primary.dayOverrides.containsKey(dayNumber(day)),
      ));
    }
    for (var i = 0; i < overlays.length; i++) {
      final o = overlays[i];
      if (!o.activeOn(day)) continue;
      // 同一套方案既是主方案又是叠加时只算主那一条，避免同一天同方案出两遍。
      if (primaryId != null && o.scheduleId == primaryId) continue;
      final s = o.shiftOn(day);
      if (s == null) continue;
      out.add(DayShift(
        shift: s,
        schedule: o.schedule,
        scheduleId: o.scheduleId,
        sourceLabel: o.displayLabel,
        sourceColor: o.color,
        isOverlay: true,
        overlayId: o.id,
        slot: i + 1,
        adjusted: o.adjustedOn(day),
      ));
    }
    // 手动临时班次永远排在最后、固定槽 4：它不依附任何方案 / 周期。
    final manual = manualShiftOn(day);
    if (manual != null) {
      out.add(DayShift(
        shift: manual.toShiftClass(),
        schedule: manual.toSchedule(),
        scheduleId: kManualLaneScheduleId,
        sourceLabel: L10n.manualLaneLabel,
        isManual: true,
        slot: kManualLaneSlot,
        manualAlarmEnabled: manual.alarmEnabled,
      ));
    }
    return out;
  }

  /// 这一天有没有叠加轨在生效（哪怕主方案是「无」或空白表）。
  bool hasOverlayOn(DateTime day) {
    final primaryId = scheduleIdOn(day);
    return overlays.any(
        (o) => o.scheduleId != primaryId && o.activeOn(day) && o.shiftOn(day) != null);
  }

  /// 这一天各轨的班次（按名字匹配的规则用，如自定义闹钟 / 重复待办）。
  Iterable<ShiftClass> shiftClassesOn(DateTime day) sync* {
    for (final e in shiftsOn(day)) {
      yield e.shift;
    }
  }

  /// 从 [day] 起**还可能生效**的方案里的班次，带方案身份（「方案 · 班次」）。
  ///
  /// 顺序：那天归谁的方案 → 兜底（其余时间）方案 → 时段终点为 null 或 ≥ day 的
  /// 各段方案（外加启用的叠加方案）。同一方案内按班次名去重；不同方案即使班次
  /// 同名也各留一条 —— 按班次规则要能精确选中其中一层。
  List<ShiftChoice> shiftChoicesFrom(DateTime day) {
    final out = <ShiftChoice>[];
    final seen = <String>{};
    void add(ShiftSchedule? s, int? scheduleId) {
      if (s == null) return;
      final owner = scheduleId ?? 'obj-${identityHashCode(s)}';
      for (final c in s.classes) {
        if (seen.add('$owner|${c.name}')) {
          out.add(ShiftChoice(
            scheduleId: scheduleId,
            scheduleName: s.name,
            shift: c,
          ));
        }
      }
    }

    add(scheduleOn(day), scheduleIdOn(day));
    add(fallback, fallbackId);
    for (final o in overlays) {
      if (o.enabled) add(o.schedule, o.scheduleId);
    }
    for (final s in spans) {
      if (s.to == null || dayNumber(s.to!) >= dayNumber(day)) {
        add(s.schedule, s.scheduleId);
      }
    }
    return out;
  }

  /// 从 [day] 起**还可能生效**的方案里的班次（按名字去重、保持首次出现的顺序）。
  ///
  /// 旧调用点只需要班次定义本身（不知道方案 id）；新界面用 [shiftChoicesFrom]。
  List<ShiftClass> classChoicesFrom(DateTime day) {
    final out = <ShiftClass>[];
    final seen = <String>{};
    for (final c in shiftChoicesFrom(day)) {
      if (seen.add(c.shift.name)) out.add(c.shift);
    }
    return out;
  }

  /// 链上有没有「有周期」的方案。
  ///
  /// 空白表（跟随法定节假日、`cycle` 为空）不算 —— 桌面小组件据此决定画不画
  /// 空态提示（与从前 `!schedule.isBlank` 同一口径）。**注意不能只问兜底那套**：
  /// 当前方案可能是空白表，而链上另一套排得满满当当。
  bool get hasCycle =>
      spans.any((s) => !s.schedule.isBlank) ||
      (fallback != null && !fallback!.isBlank) ||
      overlays.any((o) => o.enabled && !o.schedule.isBlank) ||
      manualShifts.isNotEmpty;

  /// 链上有没有**任何一套在用**的方案 —— 空白表也算。
  ///
  /// 与 [hasCycle] 的分工，别合并：
  ///   · [hasCycle] 问「有没有班次可挑」—— 长按拖选与「调整班次」的闸门用它，
  ///     空白表必须算「没有」（没有班次定义，列不出东西给用户挑）；
  ///   · 这个问「用户到底排没排班」—— 桌面小组件的空态用它。只有一套法定班次时
  ///     小组件原先写「还没有排班，点一下去设置」，可用户明明排了（2026-09-30
  ///     真机反馈那一类错的同源处）。
  bool get hasAnySchedule =>
      spans.isNotEmpty ||
      fallback != null ||
      overlays.any((o) => o.enabled) ||
      manualShifts.isNotEmpty;

  /// 这个月里有没有被**按天改班**调过的日子。
  ///
  /// 日历信息卡的定高要用：班次行尾巴上那颗「已调班」胶囊只在被改过的那天画，
  /// 而卡片是**定高**的 —— 高度必须按**月**预留，按天算的话点一天高度变一次、
  /// 上面的网格跟着抖（`info_card_metrics.dart` 整篇就在消灭这件事）。
  ///
  /// **逐天问「那天归哪套、那套有没有覆盖这天」**：一个月可能横跨两套方案，
  /// 被改过的那天可能归另一套 —— 只看兜底那套的 `dayOverrides` 会漏。
  bool monthHasOverrideHint(DateTime month) {
    final days = DateTime(month.year, month.month + 1, 0).day;
    for (var d = 1; d <= days; d++) {
      final date = DateTime(month.year, month.month, d);
      final s = scheduleOn(date);
      if (s != null && s.dayOverrides.containsKey(dayNumber(date))) return true;
      for (final o in overlays) {
        if (o.activeOn(date) && o.adjustedOn(date)) return true;
      }
    }
    return false;
  }

  /// 信息卡定高缓存键里代表「这条链」的那一段。
  ///
  /// 少了它就会出现「改了班次名、卡片高度没跟着重算」—— 旧高度可能装不下新内容，
  /// 而卡片装不下时**只在卡内静默滚动**（最后一行被裁掉）。
  String get cacheKey {
    final parts = <String>[
      for (final s in spans)
        '${s.id}|${_sourceKey(s.schedule)}|'
            '${s.from?.millisecondsSinceEpoch}|${s.to?.millisecondsSinceEpoch}',
      'f:${_sourceKey(fallback)}',
      // **没有叠加时一个字符都不加** —— 老库 / 老用例的指纹保持原样。
      if (overlays.isNotEmpty)
        for (final o in overlays)
          'o:${o.id}|${o.scheduleId}|${o.enabled}|${o.sortOrder}|'
              '${o.label ?? ''}|${o.color ?? ''}|'
              '${o.startDate?.millisecondsSinceEpoch ?? '-'}|'
              '${o.endDate?.millisecondsSinceEpoch ?? '-'}|'
              '${_sourceKey(o.schedule)}',
      if (manualShifts.isNotEmpty)
        'm:${(manualShifts.keys.toList()..sort()).map((k) => manualShifts[k]!.cacheToken).join(',')}',
    ];
    return parts.join(';');
  }

  /// **所有会影响「某天上什么班」的东西**的指纹 —— 比 [cacheKey] 宽。
  ///
  /// [cacheKey] 是**信息卡高度**的指纹：它只管组名 / 简称 / 空白表 / 时段，也就是
  /// 「会影响卡片高度」的那些。而 `shiftOn` 还会看**基准日、周期、班组错位、按天
  /// 改班的覆盖**，以及（按月模式下）**`monthly` 标志、段表、班组的段偏移** ——
  /// 那些都不在里面。任何拿 [cacheKey] 当「排班指纹」用的地方，都会在「调一次班」
  /// 或「改一次周期」或「改一次按月切法」之后**静默拿到旧值**。
  ///
  /// v0.10.20 就是这么栽过一次（两处一起）：信息卡那行「本月统计」的缓存键、
  /// 以及桌面小组件「内容变没变、要不要重推」的判定 —— 都用了 [cacheKey]，于是
  /// 调过班之后前者显示旧数字、后者干脆不推（桌面上还画着旧的班）。
  ///
  /// ⚠️ **要判「排班变没变」，用这个，不要用 [cacheKey]。** 覆盖表按**键排序**再拼，
  /// 免得同一份内容因为读出顺序不同而算出两个指纹。
  String get rotationKey => <String>[
        cacheKey,
        for (final ScheduleSpan s in spans) _rotationOf(s.schedule),
        'f:${_rotationOf(fallback)}',
        if (overlays.isNotEmpty)
          for (final o in overlays)
            'o:${o.id}|${o.enabled}|${o.startDate?.millisecondsSinceEpoch ?? '-'}|'
                '${o.endDate?.millisecondsSinceEpoch ?? '-'}|'
                '${_rotationOf(o.schedule)}',
      ].join(';');

  @override
  String get label {
    final names = [for (final s in spans) s.schedule.name];
    if (fallback != null) names.add(fallback!.name);
    if (overlays.isNotEmpty) {
      for (final o in overlays) {
        if (o.enabled) names.add('+${o.displayLabel}');
      }
    }
    return names.isEmpty ? '—' : names.join(' → ');
  }
}

/// 一套方案里**会影响信息卡高度**的那些特征（组名、班次简称、是否空白表）。
String _sourceKey(ShiftSchedule? s) => s == null
    ? '-'
    : '${s.name}|${s.teamCount}|${s.ourTeamIndex}|${s.isBlank}|'
        '${s.teamNames.join("/")}|${s.classes.map((c) => c.shortLabel).join("/")}';

/// 一套方案里**会影响「某天上什么班」**的那些（见 [ScheduleChain.rotationKey]）。
///
/// **两种锚定方式都要覆盖**：周期那半边是基准日 / 周期 / 班组错位；按月那半边是
/// `monthly` 这个标志 / 段表 / 班组的**段**偏移。少了按月那半边，症状与 v0.10.21
/// 那两处一模一样 —— 换一次按月切法而桌面小组件不重推、信息卡「本月统计」还是
/// 旧数字，而且完全静默。
String _rotationOf(ShiftSchedule? s) {
  if (s == null) return '-';
  final List<MapEntry<int, int>> overrides = s.dayOverrides.entries.toList()
    ..sort((MapEntry<int, int> a, MapEntry<int, int> b) => a.key.compareTo(b.key));
  return '${s.anchorDate.millisecondsSinceEpoch}|'
      '${s.cycle.join(",")}|'
      '${s.teamOffsets.join(",")}|'
      '${s.monthly}|'
      '${s.monthlySegments.map((MonthlySegment m) => '${m.startDay}:${m.classIndex}').join(",")}|'
      '${s.teamSegOffsets.join(",")}|'
      '${s.teamCount}|${s.ourTeamIndex}|'
      '${overrides.map((MapEntry<int, int> e) => '${e.key}:${e.value}').join(",")}';
}

/// [a] 的起点是否**晚于** [b] 的起点（并列时比 id，大的赢）。
///
/// 起点为空按「一直往前」算，也就是最不晚的 —— 所以它输给任何有起点的段。
bool _startsLater(ScheduleSpan a, ScheduleSpan b) {
  final af = a.from, bf = b.from;
  if (af == null && bf == null) return (a.id ?? 0) >= (b.id ?? 0);
  if (af == null) return false;
  if (bf == null) return true;
  final c = dayNumber(af).compareTo(dayNumber(bf));
  return c != 0 ? c > 0 : (a.id ?? 0) >= (b.id ?? 0);
}

/// [self] 之外的、与它时段重叠的那些段（按起点升序）。
///
/// **重叠是不允许的**：一段代表「这段时间归这套方案」，而一个人一天不可能同时有
/// 两套班 —— 所以界面在保存前拿它拦下并点名（`L10n.spanConflicts`），而不是像
/// v0.9.12 那样允许重叠、再用「起点最晚的赢」默默选一个（那正是「设了两套都占
/// 9 月、出来的是其中一套、还说不出为什么」的根源）。
///
/// **恰好首尾相接不算重叠**（`A.to + 1 天 == B.from` 是正常的衔接）。
/// 留空端按无穷处理；两端都空（不在时间线上）的直接跳过。
List<ScheduleSpan> conflictingSpans(List<ScheduleSpan> all, ScheduleSpan self) {
  bool live(ScheduleSpan s) => s.from != null || s.to != null;
  if (!live(self)) return const [];
  final out = <ScheduleSpan>[];
  for (final s in all) {
    if (identical(s, self)) continue;
    if (s.id != null && s.id == self.id) continue;
    if (!live(s)) continue;
    if (_overlaps(self, s)) out.add(s);
  }
  out.sort(compareSpansByStart);
  return out;
}

/// 段按**起点升序**排（起点为空按「一直往前」排最前；并列按 id）。
///
/// 时间线的显示顺序、装配时的排序、以及 [conflictingSpans] 报出来的顺序都用它 ——
/// 三处必须是同一条，否则「界面上看到的顺序」与「提示里点名的那个」会对不上。
int compareSpansByStart(ScheduleSpan a, ScheduleSpan b) {
  final af = a.from, bf = b.from;
  if (af == null && bf == null) return (a.id ?? 0).compareTo(b.id ?? 0);
  if (af == null) return -1;
  if (bf == null) return 1;
  final c = dayNumber(af).compareTo(dayNumber(bf));
  return c != 0 ? c : (a.id ?? 0).compareTo(b.id ?? 0);
}

bool _overlaps(ScheduleSpan a, ScheduleSpan b) {
  // 比真实日期大得多的哨兵，够到 22 世纪（`dayNumber` 是自 epoch 的天数）。
  const int far = 1 << 40;
  final aFrom = a.from == null ? -far : dayNumber(a.from!);
  final aTo = a.to == null ? far : dayNumber(a.to!);
  final bFrom = b.from == null ? -far : dayNumber(b.from!);
  final bTo = b.to == null ? far : dayNumber(b.to!);
  return aFrom <= bTo && bFrom <= aTo;
}
