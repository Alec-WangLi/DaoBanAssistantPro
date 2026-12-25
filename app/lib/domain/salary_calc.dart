// app/lib/domain/salary_calc.dart
//
// 工资计算的**唯一编排入口**：纯函数，不依赖 Flutter，可直接单测。
//
// 口径全部从 `SalaryConfig` 读；值类型在 `salary_model.dart`，社保 / 个税 / 收尾
// 在 `salary_tax.dart`。这里只做三件事：逐日扫描（与统计页 `shift_stats.dart`
// 同口径）、按四种计薪方式分派、填明细行。
//
// 四条纪律（每条都对应一个「算错了不报错、只会显示一个错数字」的坑）：
//   · 金额全部用「分」整数运算，按分钟汇总后统一四舍五入到分（半进位），
//     不逐天取整再相加 —— 后者会累积成「差几分钱」。
//   · 跨午夜的夜班整段归**上班开始那天**（与统计页同口径）。
//   · 「法定节假日当天」只认 `statutory_holiday.dart`，不拿整段放假当三倍日；
//     调休补班日按工作日；放假区间里的非当天按休息日。
//   · 法定节假日 300% 有「另付」与「合计」两种口径（`holidayTotalMode`）：
//     月薪制「合计」口径下额外只补 200%（月薪已含当天那 1 倍）；时薪 / 日薪制
//     按件/按天计薪，没有「月薪里已含的 1 倍」，`holidayTotalMode` 不改变倍率。
//
// 四种计薪方式的记录来源：
//   · 月薪：排班（班次时长 − 休息 − 请假）→ 正常工时 / 三类加班；
//   · 时薪：有排班用排班工时（扣休息）；没有排班则 `extras` 里的加班分钟当
//     「当天工时」—— 不依赖排班表；
//   · 日薪：有排班按「出勤天数」；没有排班则 `extras` 里加班分钟 > 0 的日子
//     算一天，工作日内超过日标准的工时按小时加班费率另付；
//   · 计件：独立的 `PieceEntry` 列表（件数 × 当时候的工序单价）。
//
// 调休抵扣（`leaveKind == 'compensatory'` 的请假分钟）：月薪制下按月薪加班时长
// 抵 —— 先抵工作日加班，再抵休息日加班，**法定节假日加班不可抵**；没抵掉的
// 分钟数记进 `uncoveredCompMinutes` 并给出一条提示。

import '../core/l10n.dart';
import 'day_extra.dart';
import 'lunar_info.dart';
import 'piece_work.dart';
import 'salary_config.dart';
import 'salary_model.dart';
import 'salary_tax.dart';
import 'schedule_chain.dart';
import 'shift_rotation.dart';
import 'shift_stats.dart';
import 'statutory_holiday.dart';

export 'salary_model.dart';
export 'salary_tax.dart' show hourlyWageCentsOf, cumulativeTaxCents;
import 'salary_modes.dart';

/// 判定某天的日期性质。
///
/// 规则（自上而下先命中先算）：
///   1. 用户手动指定（[override]）优先；
///   2. 法定节假日**当天**（2025 起 13 天那批）→ 300%；
///   3. 调休上班日（`isMakeup`）→ 工作日；
///   4. 排班里有班次条目 → 有出勤班次算工作日，只有休班算休息日
///      （倒班工人的周六日若是排班上班，就是他的正常工作日，不是 200%）；
///   5. 没有班次条目（空白表 / 未排班）→ 按日历：周末或放假区间内算休息日，
///      其余算工作日。
///
/// [hasShiftEntry] = 当天有班次条目（含休班）；[hasWorkingShift] = 其中有出勤班次；
/// [isHolidaySpan] = 当天落在某个放假区间里（含法定当天，但不含调休补班）。
SalaryDayKind salaryDayKindOf(
  DateTime date, {
  required bool hasShiftEntry,
  required bool hasWorkingShift,
  SalaryDayKind? override,
  bool Function(DateTime)? isStatutory,
  bool Function(DateTime)? isMakeup,
  bool Function(DateTime)? isHolidaySpan,
}) {
  if (override != null) return override;
  final stat = isStatutory ?? isStatutoryHoliday;
  if (stat(date)) return SalaryDayKind.statutoryHoliday;
  final make = isMakeup ?? isMakeupWorkdayOf;
  if (make(date)) return SalaryDayKind.workday;
  if (hasShiftEntry) {
    return hasWorkingShift ? SalaryDayKind.workday : SalaryDayKind.restday;
  }
  final wk = date.weekday; // 1 = 周一 … 7 = 周日
  final weekend = wk == DateTime.saturday || wk == DateTime.sunday;
  final span = (isHolidaySpan ?? (DateTime d) => holidayNameOf(d) != null)(date);
  if (weekend || span) return SalaryDayKind.restday;
  return SalaryDayKind.workday;
}

/// 某个月的「法定工作日」数：周一至周五去掉放假区间，加上调休上班日；
/// 法定节假日当天不算。综合工时「按当月法定工作日 × 日标准工时」口径用。
int statutoryWorkdaysInMonth(
  DateTime month, {
  bool Function(DateTime)? isStatutory,
  bool Function(DateTime)? isMakeup,
  bool Function(DateTime)? isHolidaySpan,
}) {
  final stat = isStatutory ?? isStatutoryHoliday;
  final make = isMakeup ?? isMakeupWorkdayOf;
  final span = isHolidaySpan ?? (DateTime d) => holidayNameOf(d) != null;
  final y = month.year, m = month.month;
  final days = DateTime.utc(y, m + 1, 0).day;
  var count = 0;
  for (var d = 1; d <= days; d++) {
    final date = DateTime.utc(y, m, d);
    if (salaryDayKindOf(
          date,
          hasShiftEntry: false,
          hasWorkingShift: false,
          isStatutory: stat,
          isMakeup: make,
          isHolidaySpan: span,
        ) ==
        SalaryDayKind.workday) {
      count++;
    }
  }
  return count;
}

/// 请假类型键 → 扣款比例（百分数）。年假 / 调休共用 `leaveAnnualPercent`（默认 0）。
int salaryLeavePercentFor(SalaryConfig config, String? kind) {
  switch (kind) {
    case 'annual':
      return config.leaveAnnualPercent;
    case 'compensatory':
      return 0;
    case 'personal':
      return config.leavePersonalPercent;
    case 'sick':
      return config.leaveSickPercent;
    default:
      return config.leaveOtherPercent;
  }
}

DayExtra? _mergeAll(Map<int, DayExtra>? bySchedule) {
  if (bySchedule == null || bySchedule.isEmpty) return null;
  final list = bySchedule.values.where((e) => !e.isEmpty).toList();
  if (list.isEmpty) return null;
  return mergeDayExtras(list);
}

/// 逐日事实扫描（月薪 / 时薪 / 日薪共用）。区间颠倒或叠加 scope 找不到时返回空。
List<SalaryDayFact> salaryDayFactsFor({
  required SalaryConfig config,
  required DateTime from,
  required DateTime to,
  ScheduleChain? chain,
  DayExtrasByDay extras = const <int, Map<int, DayExtra>>{},
  StatsScope scope = StatsScope.all,
  bool Function(DateTime)? isStatutory,
  bool Function(DateTime)? isMakeup,
  bool Function(DateTime)? isHolidaySpan,
  SalaryDayOverrides dayOverrides = const <int, SalaryDayKind>{},
}) {
  final start = dayNumber(from);
  final end = dayNumber(to);
  if (end < start) return const <SalaryDayFact>[];
  final stat = isStatutory ?? isStatutoryHoliday;
  final make = isMakeup ?? isMakeupWorkdayOf;
  final span = isHolidaySpan ?? (DateTime d) => holidayNameOf(d) != null;

  ScheduleOverlay? overlay;
  if (scope.isOverlay) {
    for (final o in chain?.overlays ?? const <ScheduleOverlay>[]) {
      if (o.id == scope.overlayId) {
        overlay = o;
        break;
      }
    }
    if (overlay == null) return const <SalaryDayFact>[];
  }

  final out = <SalaryDayFact>[];
  final brk = config.breakMinutesPerShift < 0 ? 0 : config.breakMinutesPerShift;

  for (var n = start; n <= end; n++) {
    final date = DateTime.fromMillisecondsSinceEpoch(
        n * Duration.millisecondsPerDay,
        isUtc: true);
    final primaryId = chain?.scheduleIdOn(date);
    final allLanes = chain?.shiftsOn(date) ?? const <DayShift>[];
    List<DayShift> lanes;
    bool activeInScope;
    if (scope.isOverlay) {
      final o = overlay!;
      if (!o.activeOn(date)) continue;
      if (primaryId != null && primaryId == o.scheduleId) continue;
      lanes = [
        for (final e in allLanes)
          if (e.isOverlay && e.overlayId == o.id) e,
      ];
      activeInScope = true;
    } else if (scope.isPrimary) {
      lanes = [
        for (final e in allLanes)
          if (!e.isOverlay && !e.isManual) e,
      ];
      activeInScope = chain?.scheduleOn(date) != null;
    } else {
      lanes = allLanes;
      activeInScope = chain?.hasScheduleOn(date) ?? false;
    }

    final workingLanes = <DayShift>[
      for (final lane in lanes)
        if (!lane.shift.isRest) lane,
    ];
    final hasShiftEntry = lanes.isNotEmpty;

    DayExtra? extra;
    if (scope.isOverlay) {
      extra = dayExtraOn(extras, n, overlay!.scheduleId);
    } else if (scope.isPrimary) {
      extra = primaryId != null
          ? dayExtraOn(extras, n, primaryId)
          : _mergeAll(extras[n]);
    } else {
      extra = _mergeAll(extras[n]);
    }

    final kind = salaryDayKindOf(
      date,
      hasShiftEntry: hasShiftEntry,
      hasWorkingShift: workingLanes.isNotEmpty,
      override: dayOverrides[n],
      isStatutory: stat,
      isMakeup: make,
      isHolidaySpan: span,
    );

    // 每条出勤轨各自扣自己的休息与自己的请假（按轨所属方案读）。
    var dayWorked = 0;
    var missing = false;
    var night = false;
    for (final lane in workingLanes) {
      final rawDur = shiftDurationMinutes(lane.shift);
      if (rawDur == null) {
        missing = true;
        continue;
      }
      if (lane.shift.isNight) night = true;
      final d = rawDur - brk > 0 ? rawDur - brk : 0;
      final laneExtra = lane.isManual || lane.scheduleId == null
          ? null
          : dayExtraOn(extras, n, lane.scheduleId);
      var leave = laneExtra?.leaveMinutes ?? 0;
      if (leave < 0) leave = 0;
      if (leave > rawDur) leave = rawDur;
      final worked = d - (leave > d ? d : leave);
      if (worked > 0) dayWorked += worked;
    }

    // 没有出勤班次（未排班 / 空白表 / 只有休班）时，请假 / 加班取当天合并值；
    // 有出勤班次时，请假在轨上扣过了，这里只取「另记的加班」。
    final overtimeExtra = _positive(extra?.overtimeMinutes ?? 0);
    int leaveMinutes = 0;
    int compLeave = 0;
    int leavePercent = 0;
    if (workingLanes.isEmpty) {
      final leave = _positive(extra?.leaveMinutes ?? 0);
      leaveMinutes = leave;
      if (extra?.leaveKind == 'compensatory') compLeave = leave;
      if (kind == SalaryDayKind.workday) {
        leavePercent = salaryLeavePercentFor(config, extra?.leaveKind);
      }
    } else {
      for (final lane in workingLanes) {
        if (lane.isManual || lane.scheduleId == null) continue;
        final e = dayExtraOn(extras, n, lane.scheduleId);
        if (e == null) continue;
        // 请假分钟夹到当天班次时长（与上面算工时时的 `leave` 同一口径）：
        // 年假按天存 1440 分钟，12h 班只能按 12h 扣，不能按 24h 扣成 3 天。
        final rawDur = shiftDurationMinutes(lane.shift);
        final laneLeave = _positive(e.leaveMinutes);
        final capped = rawDur == null || laneLeave <= rawDur ? laneLeave : rawDur;
        leaveMinutes += capped;
        if (e.leaveKind == 'compensatory') {
          compLeave += capped;
        }
      }
      if (leaveMinutes > 0) {
        leavePercent = salaryLeavePercentFor(config, extra?.leaveKind);
      }
    }

    var unscheduled = false, blank = false;
    if (workingLanes.isEmpty && overtimeExtra <= 0 && !hasShiftEntry) {
      if (activeInScope) {
        blank = true;
      } else {
        unscheduled = true;
      }
    }

    out.add(SalaryDayFact(
      day: n,
      date: date,
      kind: kind,
      workedMinutes: dayWorked,
      extraOvertimeMinutes: overtimeExtra,
      leaveMinutes: leaveMinutes,
      leavePercent: leavePercent,
      leaveKind: extra?.leaveKind,
      compLeaveMinutes: compLeave,
      nightMinutes: night && dayWorked > 0 ? dayWorked : 0,
      nightShift: night && dayWorked > 0,
      hasWorkingShift: workingLanes.isNotEmpty,
      missingTime: missing,
      unscheduled: unscheduled,
      blank: blank,
    ));
  }
  return out;
}

int _positive(int v) => v < 0 ? 0 : v;

/// 计算 [from]..[to]（闭区间）的工资。
///
/// - [chain]：排班链（可空 —— 没有排班也能算时薪 / 日薪 / 计件）。
/// - [extras]：日级请假 / 加班（`day → scheduleId → DayExtra`），与统计页同源。
/// - [scope]：多排班（主方案 / 某条叠加）过滤，同统计页。
/// - [isStatutory] / [isMakeup] / [isHolidaySpan]：测试注入用，默认走真数据。
/// - [dayOverrides]：逐日手动指定日期性质。
/// - [pieceEntries]：计件记录（计件制用）。
/// - [priorGross] / [withheldSoFarCents]：个税累计预扣用（本年此前各月应发
///   与已预扣合计，由 [taxContextForMonth] 算好传进来）。
SalaryResult salaryFor({
  required SalaryConfig config,
  required DateTime from,
  required DateTime to,
  ScheduleChain? chain,
  DayExtrasByDay extras = const <int, Map<int, DayExtra>>{},
  StatsScope scope = StatsScope.all,
  bool Function(DateTime)? isStatutory,
  bool Function(DateTime)? isMakeup,
  bool Function(DateTime)? isHolidaySpan,
  SalaryDayOverrides dayOverrides = const <int, SalaryDayKind>{},
  List<PieceEntry> pieceEntries = const <PieceEntry>[],
  List<int> priorGross = const <int>[],
  int? withheldSoFarCents,
  List<int>? priorSocial,
}) {
  final start = dayNumber(from);
  final end = dayNumber(to);
  if (end < start) {
    return SalaryResult(fromDay: start, toDay: end, mode: config.mode);
  }
  if (config.mode == SalaryPayMode.piece) {
    return _salaryPiece(
      config: config,
      start: start,
      end: end,
      pieceEntries: pieceEntries,
      priorGross: priorGross,
      withheldSoFarCents: withheldSoFarCents,
      priorSocial: priorSocial,
    );
  }

  final facts = salaryDayFactsFor(
    config: config,
    from: from,
    to: to,
    chain: chain,
    extras: extras,
    scope: scope,
    isStatutory: isStatutory,
    isMakeup: isMakeup,
    isHolidaySpan: isHolidaySpan,
    dayOverrides: dayOverrides,
  );
  final draft = SalaryDraft(fromDay: start, toDay: end);
  for (final f in facts) {
    if (f.missingTime) draft.missingTimeDays++;
    if (f.unscheduled) draft.unscheduledDays++;
    if (f.blank) draft.blankDays++;
    draft.leaveMinutes += f.leaveMinutes;
    if (f.nightShift) {
      draft.nightShifts++;
      draft.nightMinutes += f.nightMinutes;
    }
    if (f.kind == SalaryDayKind.statutoryHoliday && f.attended) {
      draft.statutoryDaysWorked++;
    }
  }
  List<SalaryDayFact>? overtimeFacts;
  int? monthlyStdOverride;
  if (config.mode == SalaryPayMode.monthly) {
    if (config.overtimeNextMonth) {
      // 加班费次月发放：本月的加班费按上个月（日历上的前一个月）的排班算。
      // 上个月跨到去年 12 月也照算（排班链按日期可取到）。
      overtimeFacts = salaryDayFactsFor(
        config: config,
        from: DateTime.utc(from.year, from.month - 1, 1),
        to: DateTime.utc(from.year, from.month, 0),
        chain: chain,
        extras: extras,
        scope: scope,
        isStatutory: isStatutory,
        isMakeup: isMakeup,
        isHolidaySpan: isHolidaySpan,
        dayOverrides: dayOverrides,
      );
    }
    if (config.comprehensive &&
        config.monthlyStandardMode == MonthlyStandardMode.statutoryWorkdays) {
      final stdMonth = config.overtimeNextMonth
          ? DateTime.utc(from.year, from.month - 1, 1)
          : DateTime.utc(from.year, from.month, 1);
      final workdays = statutoryWorkdaysInMonth(stdMonth,
          isStatutory: isStatutory,
          isMakeup: isMakeup,
          isHolidaySpan: isHolidaySpan);
      final daily =
          config.dailyStandardMinutes > 0 ? config.dailyStandardMinutes : 480;
      monthlyStdOverride = workdays * daily;
    }
  }
  switch (config.mode) {
    case SalaryPayMode.monthly:
      fillMonthlySalary(config, draft, facts,
          overtimeFacts: overtimeFacts,
          monthlyStandardOverride: monthlyStdOverride);
    case SalaryPayMode.hourly:
      fillHourlySalary(config, draft, facts);
    case SalaryPayMode.daily:
      fillDailySalary(config, draft, facts);
    case SalaryPayMode.piece:
      break; // 已在上面返回
  }
  if (draft.missingTimeDays > 0) {
    draft.warnings.add(L10n.salaryWarnMissingTime(draft.missingTimeDays));
  }
  return finishSalary(
    config: config,
    draft: draft,
    priorGross: priorGross,
    withheldSoFarCents: withheldSoFarCents,
    priorSocial: priorSocial,
  );
}

SalaryResult _salaryPiece({
  required SalaryConfig config,
  required int start,
  required int end,
  required List<PieceEntry> pieceEntries,
  required List<int> priorGross,
  required int? withheldSoFarCents,
  List<int>? priorSocial,
}) {
  final draft = SalaryDraft(fromDay: start, toDay: end);
  final pieceOut = <PieceEntry>[
    for (final e in pieceEntries)
      if (e.day >= start && e.day <= end && e.count > 0) e,
  ]..sort((a, b) {
      final c = a.day.compareTo(b.day);
      if (c != 0) return c;
      final p = a.processName.compareTo(b.processName);
      return p != 0 ? p : (a.id ?? 0).compareTo(b.id ?? 0);
    });
  var total = 0;
  final byProcess = <String, (int count, int amount)>{};
  for (final e in pieceOut) {
    total += e.amountCents;
    final cur = byProcess[e.processName] ?? (0, 0);
    byProcess[e.processName] = (cur.$1 + e.count, cur.$2 + e.amountCents);
  }
  for (final p in byProcess.entries) {
    draft.lines.add(SalaryLine(
      label: p.key,
      amountCents: p.value.$2,
      detail: L10n.salaryPieceDetail(p.value.$1, formatYuan(p.value.$2)),
    ));
  }
  draft.variableCents = total;
  draft.pieceEntries.addAll(pieceOut);
  if (pieceOut.isEmpty) draft.warnings.add(L10n.salaryWarnNoPieces);
  // 月度奖金与月薪 / 时薪 / 日薪共用同一配方（按月覆盖 + 默认 bonusCents）。
  addBonusLine(config, draft);
  if (config.otherAllowanceCents > 0) {
    draft.allowanceCents += config.otherAllowanceCents;
    draft.lines.add(SalaryLine(
        label: L10n.salaryLineOtherAllowance,
        amountCents: config.otherAllowanceCents,
        itemId: 'allowance'));
  }
  if (config.otherAddCents > 0) {
    draft.lines.add(SalaryLine(
        label: L10n.salaryLineOtherAdd, amountCents: config.otherAddCents));
  }
  return finishSalary(
    config: config,
    draft: draft,
    priorGross: priorGross,
    withheldSoFarCents: withheldSoFarCents,
    priorSocial: priorSocial,
  );
}

/// 个税累计上下文：本年 1 月到 [monthOf] 上一个月各月的综合所得收入
/// （`comprehensiveIncomeCents`）、社保实扣（`social+housing`，按含年终奖的应发）
/// 与已预扣（剔除单独计税年终奖税额）；没开个税或劳务报酬返回空。四种计薪方式
/// 同一套累计预扣；`taxPriorWithheldCents` 填了实际值时以它为准（年中启用修正）。
({List<int> priorGross, List<int> priorSocial, int withheld})
    taxContextForMonth({
  required SalaryConfig config,
  required DateTime monthOf,
  ScheduleChain? chain,
  DayExtrasByDay extras = const <int, Map<int, DayExtra>>{},
  StatsScope scope = StatsScope.all,
  SalaryDayOverrides dayOverrides = const <int, SalaryDayKind>{},
  List<PieceEntry> pieceEntries = const <PieceEntry>[],
  bool Function(DateTime)? isStatutory,
  bool Function(DateTime)? isMakeup,
  bool Function(DateTime)? isHolidaySpan,
}) {
  if (!config.taxEnabled || config.taxMode == SalaryIncomeTaxMode.labor) {
    return (priorGross: const <int>[], priorSocial: const <int>[], withheld: 0);
  }
  final prior = <int>[];
  final priorSocial = <int>[];
  var withheld = 0;
  final cfg = config.copyWith(taxPriorWithheldCents: 0);
  for (var m = 1; m < monthOf.month; m++) {
    final r = salaryFor(
      config: cfg,
      from: DateTime.utc(monthOf.year, m, 1),
      to: DateTime.utc(monthOf.year, m + 1, 0),
      chain: chain,
      extras: extras,
      scope: scope,
      isStatutory: isStatutory,
      isMakeup: isMakeup,
      isHolidaySpan: isHolidaySpan,
      dayOverrides: dayOverrides,
      pieceEntries: pieceEntries,
      priorGross: List<int>.of(prior),
      priorSocial: List<int>.of(priorSocial),
      withheldSoFarCents: withheld,
    );
    withheld += r.taxCents - r.yearEndTaxCents;
    prior.add(r.comprehensiveIncomeCents);
    priorSocial.add(r.socialCents + r.housingFundCents);
  }
  if (config.taxPriorWithheldCents > 0) {
    withheld = config.taxPriorWithheldCents;
  }
  return (priorGross: prior, priorSocial: priorSocial, withheld: withheld);
}

/// 某个月（[month] 取该月任意一天，内部收敛到 1 日）的工资：[salaryFor] 的
/// 快捷入口，自动带上本年此前各月的个税累计上下文 —— 开启个税时对四种计薪
/// 方式都生效；没开个税拿到的是空上下文。
SalaryResult salaryForCalendarMonth({
  required SalaryConfig config,
  required DateTime month,
  ScheduleChain? chain,
  DayExtrasByDay extras = const <int, Map<int, DayExtra>>{},
  StatsScope scope = StatsScope.all,
  bool Function(DateTime)? isStatutory,
  bool Function(DateTime)? isMakeup,
  bool Function(DateTime)? isHolidaySpan,
  SalaryDayOverrides dayOverrides = const <int, SalaryDayKind>{},
  List<PieceEntry> pieceEntries = const <PieceEntry>[],
}) {
  final first = DateTime.utc(month.year, month.month, 1);
  final last = DateTime.utc(month.year, month.month + 1, 0);
  final ctx = taxContextForMonth(
    config: config,
    monthOf: first,
    chain: chain,
    extras: extras,
    scope: scope,
    dayOverrides: dayOverrides,
    pieceEntries: pieceEntries,
    isStatutory: isStatutory,
    isMakeup: isMakeup,
    isHolidaySpan: isHolidaySpan,
  );
  return salaryFor(
    config: config,
    from: first,
    to: last,
    chain: chain,
    extras: extras,
    scope: scope,
    isStatutory: isStatutory,
    isMakeup: isMakeup,
    isHolidaySpan: isHolidaySpan,
    dayOverrides: dayOverrides,
    pieceEntries: pieceEntries,
    priorGross: ctx.priorGross,
    priorSocial: ctx.priorSocial,
    withheldSoFarCents: ctx.withheld,
  );
}

/// 反推时薪：已知已发加班费，按时段的加班分钟 × 倍率加权反推时薪（分/小时）。
///
/// 加权分钟 = Σ 每天加班分钟 × 当天倍率（百分数）；倍率与计算口径同一份配置。
/// 没有任何加班分钟或已发金额 <= 0 时返回 null。
int? reverseHourlyFromOvertime({
  required SalaryConfig config,
  required int paidOvertimeCents,
  required List<SalaryDayFact> facts,
}) {
  if (paidOvertimeCents <= 0) return null;
  var weighted = 0; // 分钟 × 百分数
  for (final f in facts) {
    final w = f.workedMinutes;
    final x = f.extraOvertimeMinutes;
    int mins = 0;
    int pct = 0;
    switch (f.kind) {
      case SalaryDayKind.workday:
        if (f.hasWorkingShift) {
          mins = (w > config.dailyStandardMinutes
                  ? w - config.dailyStandardMinutes
                  : 0) +
              x;
        } else {
          mins = x;
        }
        pct = config.overtimeWorkdayPercent;
      case SalaryDayKind.restday:
        mins = f.hasWorkingShift ? w + x : x;
        pct = config.overtimeRestPercent;
      case SalaryDayKind.statutoryHoliday:
        mins = f.hasWorkingShift ? w + x : x;
        pct = config.overtimeHolidayPercent;
    }
    if (mins > 0 && pct > 0) weighted += mins * pct;
  }
  if (weighted <= 0) return null;
  // 已发 = 时薪 × (加权分钟 / 60 / 100) → 时薪 = 已发 × 6000 / 加权。
  return salaryRoundDiv(paidOvertimeCents * 6000, weighted);
}

/// 把几个期间的 `SalaryResult` 相加（年视图 = 12 个月相加）。
///
/// 明细行按「标签 + 是否减项」合并；顺序按第一次出现的顺序。
SalaryResult combineSalaryResults(List<SalaryResult> parts) {
  if (parts.isEmpty) return const SalaryResult(fromDay: 0, toDay: 0);
  if (parts.length == 1) return parts.single;
  final order = <String>[];
  final merged = <String, SalaryLine>{};
  void addLines(List<SalaryLine> lines) {
    for (final l in lines) {
      final key = '${l.isDeduction ? 'd' : 'a'}|${l.label}';
      final cur = merged[key];
      if (cur == null) {
        order.add(key);
        merged[key] = l;
      } else {
        merged[key] = SalaryLine(
          label: l.label,
          amountCents: cur.amountCents + l.amountCents,
          detail: cur.detail == l.detail ? cur.detail : null,
          isDeduction: l.isDeduction,
          // 两侧归属一致才保留；不一致或一侧不受控 → null（全显）。
          // 否则同名自定义项与系统行合并后会被捆到某一个勾项上。
          itemId: cur.itemId == l.itemId ? cur.itemId : null,
        );
      }
    }
  }

  var base = 0, fixed = 0, bonus = 0, allowance = 0, ot = 0, otherAdd = 0;
  var leave = 0, adjust = 0;
  var social = 0, housing = 0, annuity = 0, tax = 0, otherDeduct = 0;
  var gross = 0, net = 0;
  var comprehensiveIncome = 0, yearEndTax = 0;
  var workDays = 0, workMinutes = 0, normalMin = 0;
  var otWd = 0, otRd = 0, otHd = 0, nightShifts = 0, nightMinutes = 0;
  var statDays = 0, leaveMin = 0, missing = 0, unscheduled = 0, blank = 0;
  var compWd = 0, compRd = 0, uncovered = 0;
  final pieces = <PieceEntry>[];
  final days = <SalaryDayFact>[];
  final warnings = <String>[];
  for (final r in parts) {
    days.addAll(r.days);
    base += r.baseCents;
    fixed += r.fixedCents;
    bonus += r.bonusCents;
    allowance += r.allowanceCents;
    ot += r.overtimeCents;
    otherAdd += r.otherAddCents;
    leave += r.leaveDeductCents;
    adjust += r.adjustCents;
    social += r.socialCents;
    housing += r.housingFundCents;
    annuity += r.annuityCents;
    tax += r.taxCents;
    otherDeduct += r.otherDeductCents;
    gross += r.grossBeforeTaxCents;
    comprehensiveIncome += r.comprehensiveIncomeCents;
    yearEndTax += r.yearEndTaxCents;
    net += r.netCents;
    workDays += r.workDays;
    workMinutes += r.workMinutes;
    normalMin += r.normalWorkedMinutes;
    otWd += r.overtimeWorkdayMinutes;
    otRd += r.overtimeRestMinutes;
    otHd += r.overtimeHolidayMinutes;
    nightShifts += r.nightShifts;
    nightMinutes += r.nightMinutes;
    statDays += r.statutoryDaysWorked;
    leaveMin += r.leaveMinutes;
    missing += r.missingTimeDays;
    unscheduled += r.unscheduledDays;
    blank += r.blankDays;
    compWd += r.compOffsetWorkdayMinutes;
    compRd += r.compOffsetRestMinutes;
    uncovered += r.uncoveredCompMinutes;
    pieces.addAll(r.pieceEntries);
    for (final w in r.warnings) {
      if (!warnings.contains(w)) warnings.add(w);
    }
  }
  // 「这段时间没有工时 / 出勤 / 计件记录」是逐月判定的：年视图里只要有一个月
  // 有记录，就不该再提示（否则 12 月记了计件，1–11 月的空月会把提示带上来）。
  for (final w in <String>[
    L10n.salaryWarnNoHours,
    L10n.salaryWarnNoDays,
    L10n.salaryWarnNoPieces,
  ]) {
    if (parts.any((r) => !r.warnings.contains(w))) warnings.remove(w);
  }
  // 汇总行（工时 / 出勤天数）按合计值重算，不把各月同标签行相加（会变成「12 行」）。
  final aggHours = <SalaryLine>[
    SalaryLine(
        label: L10n.salaryHoursWork,
        amountCents: 0,
        detail: L10n.salaryDurationHours(workMinutes)),
    if (otWd > 0)
      SalaryLine(
          label: L10n.salaryLineOvertimeWorkday,
          amountCents: 0,
          detail: L10n.salaryDurationHours(otWd)),
    if (otRd > 0)
      SalaryLine(
          label: L10n.salaryLineOvertimeRest,
          amountCents: 0,
          detail: L10n.salaryDurationHours(otRd)),
    if (otHd > 0)
      SalaryLine(
          label: L10n.salaryLineOvertimeHoliday,
          amountCents: 0,
          detail: L10n.salaryDurationHours(otHd)),
    if (nightShifts > 0)
      SalaryLine(
          label: L10n.salaryFactsNight,
          amountCents: 0,
          detail: L10n.salaryDays(nightShifts)),
    if (statDays > 0)
      SalaryLine(
          label: L10n.salaryFactsStatutory,
          amountCents: 0,
          detail: L10n.salaryDays(statDays)),
    SalaryLine(
        label: L10n.salaryFactsWorkDays,
        amountCents: 0,
        detail: L10n.salaryDays(workDays)),
  ];
  for (final r in parts) {
    addLines(r.lines);
  }
  return SalaryResult(
    fromDay: parts.first.fromDay,
    toDay: parts.last.toDay,
    mode: parts.first.mode,
    baseCents: base,
    fixedCents: fixed,
    bonusCents: bonus,
    allowanceCents: allowance,
    overtimeCents: ot,
    otherAddCents: otherAdd,
    leaveDeductCents: leave,
    socialCents: social,
    housingFundCents: housing,
    annuityCents: annuity,
    taxCents: tax,
    otherDeductCents: otherDeduct,
    adjustCents: adjust,
    grossBeforeTaxCents: gross,
    comprehensiveIncomeCents: comprehensiveIncome,
    yearEndTaxCents: yearEndTax,
    netCents: net,
    lines: List<SalaryLine>.unmodifiable([for (final k in order) merged[k]!]),
    hoursLines: List<SalaryLine>.unmodifiable(aggHours),
    days: List<SalaryDayFact>.unmodifiable(days),
    workDays: workDays,
    workMinutes: workMinutes,
    normalWorkedMinutes: normalMin,
    overtimeWorkdayMinutes: otWd,
    overtimeRestMinutes: otRd,
    overtimeHolidayMinutes: otHd,
    nightShifts: nightShifts,
    nightMinutes: nightMinutes,
    statutoryDaysWorked: statDays,
    leaveMinutes: leaveMin,
    missingTimeDays: missing,
    unscheduledDays: unscheduled,
    blankDays: blank,
    compOffsetWorkdayMinutes: compWd,
    compOffsetRestMinutes: compRd,
    uncoveredCompMinutes: uncovered,
    pieceEntries: List<PieceEntry>.unmodifiable(pieces),
    warnings: List<String>.unmodifiable(warnings),
  );
}
