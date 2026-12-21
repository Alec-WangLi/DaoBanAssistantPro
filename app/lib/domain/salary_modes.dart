// app/lib/domain/salary_modes.dart
//
// 三种排班驱动计薪方式的明细计算：月薪（标准工时 / 综合工时 + 加班倍率 + 请假
// 扣款 + 调休抵扣）、时薪（日标准内 100% + 超出按加班倍率）、日薪（按天 +
// 工作日超时加班 + 法定节假日补倍）。把各数字与明细行填进 `SalaryDraft`，
// 社保 / 个税 / 到手由 `salary_tax.dart` 的 `finishSalary` 统一收尾。
//
// 从 `salary_calc.dart` 拆出来是 E14 的要求（那个文件超了 800 行）。

import '../core/l10n.dart';
import 'salary_config.dart';
import 'salary_model.dart';
import 'salary_tax.dart';

/// 夜班津贴 + 其他月度补贴 + 其他加项（为 0 的不加行）。
void addNightAndAllowances(
    SalaryConfig config, SalaryDraft draft, int nightCents) {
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
    ));
  }
  if (config.otherAllowanceCents > 0) {
    draft.allowanceCents += config.otherAllowanceCents;
    draft.lines.add(SalaryLine(
        label: L10n.salaryLineOtherAllowance,
        amountCents: config.otherAllowanceCents));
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

void fillMonthlySalary(
    SalaryConfig config, SalaryDraft draft, List<SalaryDayFact> facts) {
  final std =
      config.dailyStandardMinutes > 0 ? config.dailyStandardMinutes : 480;
  final hourly = hourlyWageCentsOf(config);
  var workDays = 0, normal = 0, wdMin = 0, rdMin = 0, hdMin = 0;
  var leaveDeduct = 0;
  final paidFacts = <SalaryDayFact>[];

  for (final f in facts) {
    final w = f.workedMinutes;
    final x = f.extraOvertimeMinutes;
    if (w + x > 0) workDays++;
    if (f.hasWorkingShift) {
      switch (f.kind) {
        case SalaryDayKind.workday:
          normal += w < std ? w : std;
          wdMin += (w > std ? w - std : 0) + x;
        case SalaryDayKind.restday:
          rdMin += w + x;
        case SalaryDayKind.statutoryHoliday:
          hdMin += w + x;
      }
    } else if (x > 0) {
      switch (f.kind) {
        case SalaryDayKind.workday:
          wdMin += x;
        case SalaryDayKind.restday:
          rdMin += x;
        case SalaryDayKind.statutoryHoliday:
          hdMin += x;
      }
    }
    if (f.kind == SalaryDayKind.workday &&
        f.leaveMinutes > 0 &&
        f.leavePercent > 0) {
      leaveDeduct +=
          salaryRoundDiv(hourly * f.leaveMinutes * f.leavePercent, 6000);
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
        label: L10n.salaryLineFixed, amountCents: config.fixedCents));
  }
  draft.workDays = workDays;
  draft.normalWorkedMinutes = normal;
  draft.leaveDeductCents = leaveDeduct;

  final wdPct = config.overtimeWorkdayPercent;
  final rdPct = config.overtimeRestPercent;
  final holidayPct = holidayExtraPercent(config);

  if (config.comprehensive) {
    // 综合工时：把「工作日正常 + 工作日加班 + 休息日工时」合并，超过月标准工时的
    // 部分按工作日倍率；法定节假日单独算、不并入超额比较；休息日不单独 200%。
    final totalForCap = normal + wdMin + rdMin;
    final stdMonth = config.monthlyStandardMinutes > 0
        ? config.monthlyStandardMinutes
        : 9920;
    final excess = totalForCap > stdMonth ? totalForCap - stdMonth : 0;
    var pay = 0;
    if (excess > 0) {
      pay = salaryRoundDiv(hourly * excess * wdPct, 6000);
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeComprehensive,
        amountCents: pay,
        detail: L10n.salaryOvertimeDetail(
            excess, formatYuan(hourly), wdPct),
      ));
    }
    if (hdMin > 0 && holidayPct > 0) {
      final hdPay = salaryRoundDiv(hourly * hdMin * holidayPct, 6000);
      pay += hdPay;
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeHoliday,
        amountCents: hdPay,
        detail: L10n.salaryOvertimeDetail(
            hdMin, formatYuan(hourly), holidayPct),
      ));
    }
    draft.variableCents = pay;
    draft.otWorkday = excess;
    draft.otRest = 0;
    draft.otHoliday = hdMin;
    draft.workMinutes = totalForCap + hdMin;
  } else {
    // 调休抵扣：先抵工作日加班，再抵休息日加班，法定节假日不抵。
    var comp = 0;
    for (final f in facts) {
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
    draft.workMinutes = normal + wdMin + rdMin + hdMin;

    var pay = 0;
    if (wdMin > 0) {
      final p = salaryRoundDiv(hourly * wdMin * wdPct, 6000);
      pay += p;
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeWorkday,
        amountCents: p,
        detail: L10n.salaryOvertimeDetail(wdMin, formatYuan(hourly), wdPct),
      ));
    }
    if (rdMin > 0) {
      final p = salaryRoundDiv(hourly * rdMin * rdPct, 6000);
      pay += p;
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeRest,
        amountCents: p,
        detail: L10n.salaryOvertimeDetail(rdMin, formatYuan(hourly), rdPct),
      ));
    }
    if (hdMin > 0 && holidayPct > 0) {
      final p = salaryRoundDiv(hourly * hdMin * holidayPct, 6000);
      pay += p;
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeHoliday,
        amountCents: p,
        detail: L10n.salaryOvertimeDetail(hdMin, formatYuan(hourly), holidayPct),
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
      detail: L10n.salaryLeaveDetail(draft.leaveMinutes),
      isDeduction: true,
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
  final rate = config.effectiveHourlyCents();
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
        dayPay = salaryRoundDiv(rate * n, 60) +
            salaryRoundDiv(rate * ex * config.overtimeWorkdayPercent, 6000);
      case SalaryDayKind.restday:
        rdMin += mins;
        dayPay =
            salaryRoundDiv(rate * mins * config.overtimeRestPercent, 6000);
      case SalaryDayKind.statutoryHoliday:
        hdMin += mins;
        // 时薪 / 日薪制没有「月薪里已含的 1 倍」，holidayTotalMode 不改倍率。
        dayPay =
            salaryRoundDiv(rate * mins * config.overtimeHolidayPercent, 6000);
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
  final hourly = rate > 0 ? salaryRoundDiv(rate * 60, std) : 0;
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
      final p =
          salaryRoundDiv(hourly * over * config.overtimeWorkdayPercent, 6000);
      otPay += p;
      dayPay += p;
    } else if (f.kind == SalaryDayKind.statutoryHoliday) {
      hdDays++;
      // 法定节假日按 holidayPct 合计：日薪之外再补（holidayPct − 100）%。
      final extraPct = holidayPct > 100 ? holidayPct - 100 : 0;
      if (extraPct > 0) {
        final p = salaryRoundDiv(rate * extraPct, 100);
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
  if (wdMin > 0) {
    draft.lines.add(SalaryLine(
      label: L10n.salaryLineOvertimeWorkday,
      amountCents: salaryRoundDiv(
          hourly * wdMin * config.overtimeWorkdayPercent, 6000),
      detail: L10n.salaryOvertimeDetail(
          wdMin, formatYuan(hourly), config.overtimeWorkdayPercent),
    ));
  }
  if (hdDays > 0) {
    final extraPct = holidayPct > 100 ? holidayPct - 100 : 0;
    if (extraPct > 0) {
      draft.lines.add(SalaryLine(
        label: L10n.salaryLineOvertimeHoliday,
        amountCents: salaryRoundDiv(rate * hdDays * extraPct, 100),
        detail: L10n.salaryDailyHolidayDetail(
            hdDays, formatYuan(rate), holidayPct),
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

