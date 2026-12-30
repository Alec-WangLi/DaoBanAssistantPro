// app/lib/domain/salary_modes.dart
//
// 三种排班驱动计薪方式的明细计算：月薪（标准工时 / 综合工时 + 加班倍率 + 请假
// 扣款 + 调休抵扣）、时薪（日标准内 100% + 超出按加班倍率）、日薪（按天 +
// 工作日超时加班 + 法定节假日补倍）。把各数字与明细行填进 `SalaryDraft`，
// 社保 / 个税 / 到手由 `salary_tax.dart` 的 `finishSalary` 统一收尾。
//
// 从 `salary_calc.dart` 拆出来是 E14 的要求（那个文件超了 800 行）。

import '../core/l10n.dart';
import 'day_extra.dart';
import 'salary_config.dart';
import 'salary_model.dart';
import 'salary_tax.dart';

/// 月度奖金明细行（生效奖金 > 0 才加行），并把金额写进 `draft.bonusCents`。
///
/// 按 `draft.fromDay..toDay` 命中月份取生效奖金：某月有按月覆盖用覆盖值
/// （0 = 本月没有奖金，不加行），否则用默认 `bonusCents`；覆盖生效时明细
/// detail 标明「本月覆盖」。月薪 / 时薪 / 日薪由 [addNightAndAllowances] 调用，
/// 计件在 `salary_calc.dart` 里直接调用（E19：这份配方只有一处）。
void addBonusLine(SalaryConfig config, SalaryDraft draft) {
  final bonus = effectiveBonusInRange(config, draft.fromDay, draft.toDay);
  if (bonus.cents <= 0) return;
  draft.bonusCents = bonus.cents;
  draft.lines.add(SalaryLine(
    label: L10n.salaryLineBonus,
    amountCents: bonus.cents,
    detail: bonus.overridden ? L10n.salaryLineBonusOverrideDetail : null,
    itemId: 'bonus',
  ));
}

/// 夜班津贴 + 奖金 + 其他月度补贴 + 其他加项（为 0 的不加行）。
void addNightAndAllowances(
    SalaryConfig config, SalaryDraft draft, int nightCents) {
  addBonusLine(config, draft);
  if (nightCents > 0) {
    draft.allowanceCents += nightCents;
    draft.lines.add(SalaryLine(
      label: L10n.salaryLineNightAllowance,
      amountCents: nightCents,
      detail: config.nightMode == NightAllowanceMode.perHour
          ? L10n.salaryNightDetailHour(
              L10n.durationText(draft.nightMinutes),
              formatYuan(config.nightAllowanceCents))
          : L10n.salaryNightDetailShift(
              draft.nightShifts, formatYuan(config.nightAllowanceCents)),
      itemId: 'night',
    ));
  }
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
}

/// 法定节假日「额外补的那一档」百分数（月薪制）：另付 = 300；合计 = 200。
int holidayExtraPercent(SalaryConfig config) {
  final hp = config.overtimeHolidayPercent;
  if (!config.holidayTotalMode) return hp;
  return hp > 100 ? hp - 100 : 0;
}

/// 一组逐日事实里的正常工时与三类加班分钟。
({int normal, int wd, int rd, int hd}) _otTotalsOf(
    List<SalaryDayFact> facts, int std) {
  var normal = 0, wd = 0, rd = 0, hd = 0;
  for (final f in facts) {
    final w = f.workedMinutes;
    final x = f.extraOvertimeMinutes;
    if (f.hasWorkingShift) {
      switch (f.kind) {
        case SalaryDayKind.workday:
          normal += w < std ? w : std;
          wd += (w > std ? w - std : 0) + x;
        case SalaryDayKind.restday:
          rd += w + x;
        case SalaryDayKind.statutoryHoliday:
          hd += w + x;
      }
    } else if (x > 0) {
      switch (f.kind) {
        case SalaryDayKind.workday:
          wd += x;
        case SalaryDayKind.restday:
          rd += x;
        case SalaryDayKind.statutoryHoliday:
          hd += x;
      }
    }
  }
  return (normal: normal, wd: wd, rd: rd, hd: hd);
}

/// 月薪制明细。
///
/// [overtimeFacts]：「加班费次月发放」时传**上个月**的逐日事实 —— 加班三类分钟
/// 与综合工时超额都按它算，而基本工资、请假、夜班、出勤天数仍按 [facts]（本月）。
/// [monthlyStandardOverride]：综合工时「按当月法定工作日 × 日标准工时」时由调用
/// 方算好的月标准分钟数（见 `salary_calc.dart`），为 null 时用配置里的固定值。
void fillMonthlySalary(SalaryConfig config, SalaryDraft draft,
    List<SalaryDayFact> facts,
    {List<SalaryDayFact>? overtimeFacts, int? monthlyStandardOverride}) {
  final std =
      config.dailyStandardMinutes > 0 ? config.dailyStandardMinutes : 480;
  final hourly = hourlyWageCentsOf(config);
  final cur = _otTotalsOf(facts, std);
  final ot = _otTotalsOf(overtimeFacts ?? facts, std);
  final normal = cur.normal;
  var wdMin = ot.wd, rdMin = ot.rd, hdMin = ot.hd;
  var workDays = 0;
  var leaveDeduct = 0;
  // 扣款明细只统计真正参与扣款的请假（工作日且比例 > 0）；年假按天显示。
  var deductLeaveMinutes = 0;
  var annualLeaveDays = 0;
  var annualLeaveMinutes = 0;
  final paidFacts = <SalaryDayFact>[];

  for (final f in facts) {
    final w = f.workedMinutes;
    final x = f.extraOvertimeMinutes;
    if (w + x > 0) workDays++;
    if (f.kind == SalaryDayKind.workday &&
        f.leaveMinutes > 0 &&
        f.leavePercent > 0) {
      leaveDeduct +=
          salaryPayCentsForMinutes(config, f.leaveMinutes, f.leavePercent);
      deductLeaveMinutes += f.leaveMinutes;
      if (f.leaveKind == kAnnualLeaveKind) {
        annualLeaveDays += annualLeaveDaysFromMinutes(f.leaveMinutes);
        annualLeaveMinutes += f.leaveMinutes;
      }
    }
    paidFacts.add(f);
  }

  draft.days.addAll(paidFacts);
  draft.baseCents = config.basicCents;
  draft.fixedCents = config.fixedCents;
  if (config.basicCents > 0) {
    draft.lines.add(SalaryLine(
        label: L10n.salaryLineBasic, amountCents: config.basicCents));
  }
  if (config.fixedCents > 0) {
    draft.lines.add(SalaryLine(
        label: L10n.salaryLineFixed,
        amountCents: config.fixedCents,
        itemId: 'fixed'));
  }
  draft.workDays = workDays;
  draft.normalWorkedMinutes = normal;
  draft.workMinutes = cur.normal + cur.wd + cur.rd + cur.hd;
  draft.leaveDeductCents = leaveDeduct;

  final wdPct = config.overtimeWorkdayPercent;
  final rdPct = config.overtimeRestPercent;
  final holidayPct = holidayExtraPercent(config);

  if (config.comprehensive) {
    // 综合工时：把「工作日正常 + 工作日加班 + 休息日工时」合并，超过月标准工时的
    // 部分按工作日倍率；法定节假日单独算、不并入超额比较；休息日不单独 200%。
    final totalForCap = ot.normal + wdMin + rdMin;
    final stdMonth = monthlyStandardOverride ??
        (config.monthlyStandardMinutes > 0
            ? config.monthlyStandardMinutes
            : 9920);
    final excess = totalForCap > stdMonth ? totalForCap - stdMonth : 0;
    var pay = 0;
    if (excess > 0) {
      pay = salaryPayCentsForMinutes(config, excess, wdPct);
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeComprehensive,
        amountCents: pay,
        detail: L10n.salaryOvertimeDetail(
            excess, formatYuan(hourly), wdPct),
        itemId: 'overtime',
      ));
    }
    if (hdMin > 0 && holidayPct > 0) {
      final hdPay = salaryPayCentsForMinutes(config, hdMin, holidayPct);
      pay += hdPay;
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeHoliday,
        amountCents: hdPay,
        detail: L10n.salaryOvertimeDetail(
            hdMin, formatYuan(hourly), holidayPct),
        itemId: 'overtime',
      ));
    }
    draft.variableCents = pay;
    draft.otWorkday = excess;
    draft.otRest = 0;
    draft.otHoliday = hdMin;
  } else {
    // 调休抵扣：先抵工作日加班，再抵休息日加班，法定节假日不抵。
    var comp = 0;
    for (final f in (overtimeFacts ?? facts)) {
      comp += f.compLeaveMinutes;
    }
    final takeWd = comp < wdMin ? comp : wdMin;
    wdMin -= takeWd;
    comp -= takeWd;
    final takeRd = comp < rdMin ? comp : rdMin;
    rdMin -= takeRd;
    comp -= takeRd;
    draft.compOffsetWorkdayMinutes = takeWd;
    draft.compOffsetRestMinutes = takeRd;
    draft.uncoveredCompMinutes = comp;
    draft.otWorkday = wdMin;
    draft.otRest = rdMin;
    draft.otHoliday = hdMin;

    var pay = 0;
    if (wdMin > 0) {
      final p = salaryPayCentsForMinutes(config, wdMin, wdPct);
      pay += p;
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeWorkday,
        amountCents: p,
        detail: L10n.salaryOvertimeDetail(wdMin, formatYuan(hourly), wdPct),
        itemId: 'overtime',
      ));
    }
    if (rdMin > 0) {
      final p = salaryPayCentsForMinutes(config, rdMin, rdPct);
      pay += p;
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeRest,
        amountCents: p,
        detail: L10n.salaryOvertimeDetail(rdMin, formatYuan(hourly), rdPct),
        itemId: 'overtime',
      ));
    }
    if (hdMin > 0 && holidayPct > 0) {
      final p = salaryPayCentsForMinutes(config, hdMin, holidayPct);
      pay += p;
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeHoliday,
        amountCents: p,
        detail: L10n.salaryOvertimeDetail(hdMin, formatYuan(hourly), holidayPct),
        itemId: 'overtime',
      ));
    }
    draft.variableCents = pay;
    final off = takeWd + takeRd;
    if (off > 0) {
      draft.hoursLines.add(SalaryLine(
        label: L10n.salaryLineCompOffset,
        amountCents: 0,
        detail: L10n.salaryCompDetail(off),
      ));
    }
    if (comp > 0) draft.warnings.add(L10n.salaryWarnCompUncovered(comp));
  }

  addNightAndAllowances(
    config,
    draft,
    nightAllowanceCentsOf(
      config: config,
      nightShifts: draft.nightShifts,
      nightMinutes: draft.nightMinutes,
    ),
  );

  if (leaveDeduct > 0) {
    draft.lines.add(SalaryLine(
      label: L10n.salaryLineLeaveDeduct,
      amountCents: leaveDeduct,
      detail: L10n.salaryLeaveDetail(deductLeaveMinutes,
          annualDays: annualLeaveDays, annualMinutes: annualLeaveMinutes),
      isDeduction: true,
      itemId: 'leave',
    ));
  }

  draft.hoursLines.add(SalaryLine(
    label: L10n.salaryHoursWork,
    amountCents: 0,
    detail: L10n.salaryDurationHours(draft.workMinutes),
  ));
  if (draft.otWorkday > 0) {
    draft.hoursLines.add(SalaryLine(
        label: L10n.salaryLineOvertimeWorkday,
        amountCents: 0,
        detail: L10n.salaryDurationHours(draft.otWorkday)));
  }
  if (draft.otRest > 0) {
    draft.hoursLines.add(SalaryLine(
        label: L10n.salaryLineOvertimeRest,
        amountCents: 0,
        detail: L10n.salaryDurationHours(draft.otRest)));
  }
  if (draft.otHoliday > 0) {
    draft.hoursLines.add(SalaryLine(
        label: L10n.salaryLineOvertimeHoliday,
        amountCents: 0,
        detail: L10n.salaryDurationHours(draft.otHoliday)));
  }
  addCommonTailLines(draft);
  if (config.basicCents <= 0) draft.warnings.add(L10n.salaryWarnNoBasic);
}

void fillHourlySalary(
    SalaryConfig config, SalaryDraft draft, List<SalaryDayFact> facts) {
  final std =
      config.dailyStandardMinutes > 0 ? config.dailyStandardMinutes : 480;
  final explicit = config.hourlyRateCents > 0;
  final rate = config.effectiveHourlyCents();
  // 填了时薪 → 时薪是整数分，直接乘；没填走折算 → 用整数分子一次舍完。
  int pay(int minutes, int percent) => explicit
      ? salaryRoundDiv(config.hourlyRateCents * minutes * percent, 6000)
      : salaryPayCentsForMinutes(config, minutes, percent);
  int normalPay(int minutes) => explicit
      ? salaryRoundDiv(config.hourlyRateCents * minutes, 60)
      : salaryPayCentsForMinutes(config, minutes, 100);
  var workDays = 0, normal = 0, wdMin = 0, rdMin = 0, hdMin = 0, worked = 0;
  final paidFacts = <SalaryDayFact>[];

  for (final f in facts) {
    final mins = f.hasWorkingShift
        ? f.workedMinutes + f.extraOvertimeMinutes
        : f.extraOvertimeMinutes;
    if (mins <= 0) {
      paidFacts.add(f);
      continue;
    }
    workDays++;
    worked += mins;
    var dayPay = 0;
    switch (f.kind) {
      case SalaryDayKind.workday:
        final n = mins < std ? mins : std;
        final ex = mins - n;
        normal += n;
        wdMin += ex;
        dayPay = normalPay(n) + pay(ex, config.overtimeWorkdayPercent);
      case SalaryDayKind.restday:
        rdMin += mins;
        dayPay = pay(mins, config.overtimeRestPercent);
      case SalaryDayKind.statutoryHoliday:
        hdMin += mins;
        // 时薪 / 日薪制没有「月薪里已含的 1 倍」，holidayTotalMode 不改倍率。
        dayPay = pay(mins, config.overtimeHolidayPercent);
    }
    draft.variableCents += dayPay;
    paidFacts.add(f.withPay(dayPay));
  }

  draft.days.addAll(paidFacts);
  draft.workDays = workDays;
  draft.workMinutes = worked;
  draft.normalWorkedMinutes = normal;
  draft.otWorkday = wdMin;
  draft.otRest = rdMin;
  draft.otHoliday = hdMin;

  if (draft.variableCents > 0) {
    draft.lines.add(SalaryLine(
      label: L10n.salaryLineHourlyPay,
      amountCents: draft.variableCents,
      detail: L10n.salaryHourlyDetail(
          L10n.durationText(worked), formatYuan(rate)),
    ));
  }
  addNightAndAllowances(
    config,
    draft,
    nightAllowanceCentsOf(
      config: config,
      nightShifts: draft.nightShifts,
      nightMinutes: draft.nightMinutes,
    ),
  );
  draft.hoursLines.add(SalaryLine(
    label: L10n.salaryHoursWork,
    amountCents: 0,
    detail: L10n.salaryDurationHours(worked),
  ));
  if (wdMin > 0) {
    draft.hoursLines.add(SalaryLine(
        label: L10n.salaryLineOvertimeWorkday,
        amountCents: 0,
        detail: L10n.salaryDurationHours(wdMin)));
  }
  if (rdMin > 0) {
    draft.hoursLines.add(SalaryLine(
        label: L10n.salaryLineOvertimeRest,
        amountCents: 0,
        detail: L10n.salaryDurationHours(rdMin)));
  }
  if (hdMin > 0) {
    draft.hoursLines.add(SalaryLine(
        label: L10n.salaryLineOvertimeHoliday,
        amountCents: 0,
        detail: L10n.salaryDurationHours(hdMin)));
  }
  addCommonTailLines(draft);
  if (worked == 0) draft.warnings.add(L10n.salaryWarnNoHours);
  if (rate <= 0) draft.warnings.add(L10n.salaryWarnNoHourly);
}

void fillDailySalary(
    SalaryConfig config, SalaryDraft draft, List<SalaryDayFact> facts) {
  final std =
      config.dailyStandardMinutes > 0 ? config.dailyStandardMinutes : 480;
  final rate = config.dailyRateCents;
  // 加班基数（2026-12-30）：默认 = 日薪（旧行为）；自定义时加班费 / 法定补差 /
  // 明细小时工资用 `dailyOvertimeBaseCents()`，基本日薪仍按 [rate]。
  final otBase = config.dailyOvertimeBaseCents();
  final hourly = otBase > 0 ? salaryRoundDiv(otBase * 60, std) : 0;
  final holidayPct = config.overtimeHolidayPercent;
  var days = 0, wdMin = 0, hdDays = 0, worked = 0, otPay = 0;
  final paidFacts = <SalaryDayFact>[];

  for (final f in facts) {
    final w = f.workedMinutes;
    final x = f.extraOvertimeMinutes;
    final mins = w + x;
    if (mins <= 0) {
      paidFacts.add(f);
      continue;
    }
    days++;
    worked += mins;
    // 出勤一天拿一天日薪（日薪工按天拿钱，休息日出勤不再单独 200%）。
    var dayPay = rate;
    if (f.kind == SalaryDayKind.workday && mins > std) {
      final over = mins - std;
      wdMin += over;
      // 加班基数 ÷ 日标准小时的精确分子一次舍完：otBase × 分钟 × 倍率 ÷ (分钟 × 100)。
      final p = salaryRoundDiv(
          otBase * over * config.overtimeWorkdayPercent, std * 100);
      otPay += p;
      dayPay += p;
    } else if (f.kind == SalaryDayKind.statutoryHoliday) {
      hdDays++;
      // 法定节假日按 holidayPct 合计：日薪之外再补（holidayPct − 100）%。
      final extraPct = holidayPct > 100 ? holidayPct - 100 : 0;
      if (extraPct > 0) {
        final p = salaryRoundDiv(otBase * extraPct, 100);
        otPay += p;
        dayPay += p;
      }
    }
    paidFacts.add(f.withPay(dayPay));
  }

  draft.days.addAll(paidFacts);
  draft.baseCents = rate * days;
  draft.variableCents = otPay;
  draft.workDays = days;
  draft.workMinutes = worked;
  draft.otWorkday = wdMin;
  draft.otHoliday = hdDays;

  if (days > 0) {
    draft.lines.add(SalaryLine(
      label: L10n.salaryLineDailyPay,
      amountCents: draft.baseCents,
      detail: L10n.salaryDailyDetail(days, formatYuan(rate)),
    ));
  }
  // 倍率 0 时照月薪制做法仍出明细行（金额 0），不隐藏加班时长。
  if (wdMin > 0) {
    draft.lines.add(SalaryLine(
      label: L10n.salaryLineOvertimeWorkday,
      amountCents: salaryRoundDiv(
          otBase * wdMin * config.overtimeWorkdayPercent, std * 100),
      detail: L10n.salaryOvertimeDetail(
          wdMin, formatYuan(hourly), config.overtimeWorkdayPercent),
      itemId: 'overtime',
    ));
  }
  if (hdDays > 0) {
    final extraPct = holidayPct > 100 ? holidayPct - 100 : 0;
    if (extraPct > 0) {
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeHoliday,
        amountCents: salaryRoundDiv(otBase * hdDays * extraPct, 100),
        detail: L10n.salaryDailyHolidayDetail(
            hdDays, formatYuan(otBase), holidayPct),
        itemId: 'overtime',
      ));
    }
  }
  addNightAndAllowances(
    config,
    draft,
    nightAllowanceCentsOf(
      config: config,
      nightShifts: draft.nightShifts,
      nightMinutes: draft.nightMinutes,
    ),
  );
  draft.hoursLines.add(SalaryLine(
    label: L10n.salaryHoursWork,
    amountCents: 0,
    detail: L10n.salaryDurationHours(worked),
  ));
  addCommonTailLines(draft);
  if (days == 0) draft.warnings.add(L10n.salaryWarnNoDays);
  if (rate <= 0) draft.warnings.add(L10n.salaryWarnNoDaily);
}

void addCommonTailLines(SalaryDraft draft) {
  if (draft.nightShifts > 0) {
    draft.hoursLines.add(SalaryLine(
        label: L10n.salaryFactsNight,
        amountCents: 0,
        detail: L10n.salaryDays(draft.nightShifts)));
  }
  if (draft.statutoryDaysWorked > 0) {
    draft.hoursLines.add(SalaryLine(
        label: L10n.salaryFactsStatutory,
        amountCents: 0,
        detail: L10n.salaryDays(draft.statutoryDaysWorked)));
  }
  draft.hoursLines.add(SalaryLine(
      label: L10n.salaryFactsWorkDays,
      amountCents: 0,
      detail: L10n.salaryDays(draft.workDays)));
}

