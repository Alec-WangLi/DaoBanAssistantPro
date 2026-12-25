// app/lib/domain/salary_ai_brief_auto.dart
//
// 「填写我的工资资料」第三组（排班与口径）的自动带入（v0.15.11）——
// 纯 Dart，不依赖 Flutter：从当前排班链、逐日实际记录与工资配置里推导出
// 排班方式 / 每班时长 / 上班与夜班班数 / 各项口径，交给页面预填。
//
// 口径与工资页一致：逐日事实走 `salaryDayFactsFor`；体检 / 请假 / 补记工时 /
// 逐日覆盖都算在内。没把握的项宁可留空（不写进资料），由用户自己补：
//   · 没有任何排班 / 空白表 → 排班方式只写「跟随法定节假日」，班数与时长留空；
//   · 多个工作班次时长不同 → 每班时长留空；
//   · 社保基数只有设置里选了「手填基数」才带，按应发自动时留空。
// 所有文案走 `L10n`（中英双语），金额换算只用分 → 元的除法（与页面一致）。

import '../core/l10n.dart';
import 'day_extra.dart';
import 'salary_ai_brief.dart';
import 'salary_calc.dart' show salaryDayFactsFor;
import 'salary_config.dart';
import 'salary_model.dart' show SalaryDayKind, SalaryDayOverrides;
import 'schedule_chain.dart';
import 'shift_rotation.dart';
import 'shift_stats.dart' show shiftDurationMinutes;

/// 第三组自动带入的结果（null = 该项不写入资料）。
class SalaryBriefAuto {
  const SalaryBriefAuto({
    this.shiftPattern = '',
    this.shiftHours,
    this.breakMinutesPerShift,
    this.workShifts,
    this.nightShifts,
    this.overtimeNextMonth,
    this.comprehensive,
    this.monthlyStandardMode,
    this.monthlyStandardHours,
    this.overtimeBase,
    this.overtimeBaseCustomYuan,
    this.socialBaseYuan,
    this.housingFundBaseYuan,
    this.templateId,
    this.employmentType,
    this.taxMode,
    this.yearEndTaxMode,
  });

  final String shiftPattern;
  final double? shiftHours;
  final int? breakMinutesPerShift;
  final int? workShifts;
  final int? nightShifts;
  final bool? overtimeNextMonth;
  final bool? comprehensive;
  final MonthlyStandardMode? monthlyStandardMode;
  final double? monthlyStandardHours;
  final SalaryBriefOvertimeBase? overtimeBase;
  final double? overtimeBaseCustomYuan;
  final double? socialBaseYuan;
  final double? housingFundBaseYuan;

  /// v0.15.17：模板（未选为空）/ 用工性质（未指定为空）/ 个税口径 / 年终奖计税。
  final String? templateId;
  final SalaryEmploymentType? employmentType;
  final SalaryIncomeTaxMode? taxMode;
  final YearEndBonusTaxMode? yearEndTaxMode;
}

/// 按当前排班、逐日记录与工资配置推导第三组的预填值。
SalaryBriefAuto deriveSalaryBriefAuto({
  required SalaryConfig config,
  required DateTime month,
  ScheduleChain? chain,
  DayExtrasByDay extras = const <int, Map<int, DayExtra>>{},
  SalaryDayOverrides dayOverrides = const <int, SalaryDayKind>{},
}) {
  final first = DateTime.utc(month.year, month.month, 1);
  final last = DateTime.utc(month.year, month.month + 1, 0);
  final groups = _scheduleGroups(chain, first, last);
  final shiftPattern = _shiftPattern(chain, first, last, groups);
  final shiftHours = _uniformShiftHours(groups);

  final facts = salaryDayFactsFor(
    config: config,
    from: first,
    to: last,
    chain: chain,
    extras: extras,
    dayOverrides: dayOverrides,
  );
  // 没有排班（或只有空白表）时不能把「0 个班」写进资料 —— 那是不知道，不是零。
  final hasScheduleData = facts.any((f) => f.hasWorkingShift) ||
      groups.any((g) => !g.schedule.isBlank);
  final workShifts =
      hasScheduleData ? facts.where((f) => f.totalWorkedMinutes > 0).length : null;
  final nightShifts =
      hasScheduleData ? facts.where((f) => f.nightShift).length : null;

  final manualBase = config.socialEnabled &&
          config.socialBaseMode == SocialBaseMode.manual &&
          config.socialBaseManualCents > 0
      ? config.socialBaseManualCents / 100
      : null;
  // 公积金单独手填的基数（housingBaseManualCents > 0 才生效；否则跟随社保基数）。
  final manualHousingBase = config.socialEnabled &&
          config.housingBaseManualCents > 0
      ? config.housingBaseManualCents / 100
      : null;
  final overtimeBase = switch (config.overtimeBaseMode) {
    OvertimeBaseMode.basic => SalaryBriefOvertimeBase.basic,
    OvertimeBaseMode.basicPlusFixed => SalaryBriefOvertimeBase.basicPlusFixed,
    OvertimeBaseMode.custom => SalaryBriefOvertimeBase.custom,
  };
  final customYuan =
      config.overtimeBaseMode == OvertimeBaseMode.custom &&
              config.overtimeBaseCustomCents > 0
          ? config.overtimeBaseCustomCents / 100
          : null;
  final stdMode = config.comprehensive ? config.monthlyStandardMode : null;
  final stdHours = config.comprehensive &&
          config.monthlyStandardMode == MonthlyStandardMode.fixed
      ? _hoursFromMinutes(config.monthlyStandardMinutes)
      : null;

  return SalaryBriefAuto(
    shiftPattern: shiftPattern,
    shiftHours: shiftHours,
    breakMinutesPerShift:
        config.breakMinutesPerShift > 0 ? config.breakMinutesPerShift : null,
    workShifts: workShifts,
    nightShifts: nightShifts,
    overtimeNextMonth: config.overtimeNextMonth,
    comprehensive: config.comprehensive,
    monthlyStandardMode: stdMode,
    monthlyStandardHours: stdHours,
    overtimeBase: overtimeBase,
    overtimeBaseCustomYuan: customYuan,
    socialBaseYuan: manualBase,
    housingFundBaseYuan: manualHousingBase ?? manualBase,
    templateId: config.templateId.isEmpty ? null : config.templateId,
    employmentType: config.employmentType == SalaryEmploymentType.none
        ? null
        : config.employmentType,
    taxMode: config.taxMode,
    yearEndTaxMode: config.yearEndTaxMode,
  );
}

class _ScheduleGroup {
  _ScheduleGroup(this.schedule, this.fromDay, this.toDay);

  final ShiftSchedule schedule;
  final int fromDay;
  int toDay;
}

/// 这个月每天归哪套主方案 —— 相邻同方案合并成一段，中途换方案就会有多段。
List<_ScheduleGroup> _scheduleGroups(
    ScheduleChain? chain, DateTime first, DateTime last) {
  final out = <_ScheduleGroup>[];
  if (chain == null) return out;
  for (var d = 1; d <= last.day; d++) {
    final s = chain.scheduleOn(DateTime.utc(first.year, first.month, d));
    if (s == null) continue;
    if (out.isNotEmpty &&
        identical(out.last.schedule, s) &&
        out.last.toDay == d - 1) {
      out.last.toDay = d;
    } else {
      out.add(_ScheduleGroup(s, d, d));
    }
  }
  return out;
}

String _shiftPattern(ScheduleChain? chain, DateTime first, DateTime last,
    List<_ScheduleGroup> groups) {
  if (chain == null || groups.isEmpty) return '';
  final sep = L10n.salaryBriefPatternListSep;
  final String base;
  if (groups.length == 1) {
    base = _singleSchedulePattern(groups.single.schedule);
  } else {
    base = groups.map((g) {
      final from = DateTime.utc(first.year, first.month, g.fromDay);
      final to = DateTime.utc(first.year, first.month, g.toDay);
      final range = g.fromDay == g.toDay
          ? L10n.monthDay(from)
          : '${L10n.monthDay(from)}–${L10n.monthDay(to)}';
      return L10n.salaryBriefScheduleSpan(g.schedule.name, range);
    }).join(sep);
  }
  final overlayNames = <String>[];
  final seen = <Object>{};
  for (var d = 1; d <= last.day; d++) {
    final date = DateTime.utc(first.year, first.month, d);
    for (final o in chain.overlays) {
      if (!o.activeOn(date)) continue;
      final key = o.id ?? o;
      if (seen.add(key)) overlayNames.add(o.displayLabel);
    }
  }
  if (overlayNames.isNotEmpty) {
    return L10n.salaryBriefPatternWithOverlay(base, overlayNames.join(sep));
  }
  return base;
}

String _singleSchedulePattern(ShiftSchedule s) {
  if (s.isBlank) return L10n.salaryBriefPatternBlank(s.name);
  if (s.monthly) {
    final segs = [...s.monthlySegments]
      ..sort((a, b) => a.startDay.compareTo(b.startDay));
    final parts = <String>[
      for (final seg in segs)
        if (seg.classIndex >= 0 && seg.classIndex < s.classes.length)
          L10n.salaryBriefMonthlySegment(
              seg.startDay, s.classes[seg.classIndex].name),
    ];
    if (parts.isEmpty) return s.name;
    return L10n.salaryBriefPatternMonthly(
        s.name, parts.join(L10n.salaryBriefPatternListSep));
  }
  final seq = <String>[
    for (final idx in s.cycle)
      if (idx >= 0 && idx < s.classes.length) s.classes[idx].name,
  ];
  if (seq.isEmpty) return s.name;
  // 分隔符用 ' / '：工装字体与部分系统字体缺「→」字形，会显示成方框（v0.15.8 同坑）。
  return L10n.salaryBriefPatternCycle(
      s.name, seq.join(' / '), s.cycle.length, _shiftTimes(s, s.cycle.toSet()));
}

String _shiftTimes(ShiftSchedule s, Set<int> used) {
  final parts = <String>[];
  for (var i = 0; i < s.classes.length; i++) {
    if (!used.contains(i)) continue;
    final c = s.classes[i];
    if (c.isRest) continue;
    final dur = shiftDurationMinutes(c);
    if (dur == null || c.startMinute == null) continue;
    final start = formatClock(c.startMinute!);
    final end = formatClock(c.startMinute! + dur);
    parts.add(L10n.salaryBriefShiftTime(c.name, '$start–$end'));
  }
  return parts.join(L10n.salaryBriefPatternListSep);
}

/// 各工作班次时长一致才填；不一致 / 没有工作班次留空。
double? _uniformShiftHours(List<_ScheduleGroup> groups) {
  final durations = <int>{};
  for (final g in groups) {
    final s = g.schedule;
    if (s.isBlank) continue;
    final used = <int>{};
    if (s.monthly) {
      for (final seg in s.monthlySegments) {
        used.add(seg.classIndex);
      }
    } else {
      used.addAll(s.cycle);
    }
    for (final idx in used) {
      if (idx < 0 || idx >= s.classes.length) continue;
      final c = s.classes[idx];
      if (c.isRest) continue;
      final dur = shiftDurationMinutes(c);
      if (dur != null) durations.add(dur);
    }
  }
  if (durations.length != 1) return null;
  return _hoursFromMinutes(durations.single);
}

/// 分钟 → 小时，保留两位小数（避免 165h20m 变成 165.33333333333334）。
double? _hoursFromMinutes(int minutes) {
  if (minutes <= 0) return null;
  return double.parse((minutes / 60).toStringAsFixed(2));
}
