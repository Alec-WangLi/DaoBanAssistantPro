// app/lib/domain/salary_tax.dart
//
// 工资收尾：小时工资折算、社保公积金、个税累计预扣、把各模式的草稿收成最终
// 结果。纯 Dart、不依赖 Flutter，可直接单测。
//
// 金额一律是「分」整数，四舍五入（半进位）只在最后一步做一次。个税是
// 《个人所得税法》综合所得 7 级超额累进的**累计预扣法**：
//   累计应纳税所得额 = 累计收入 − 5000 × 月数 − 累计专项扣除（社保公积金
//   个人部分）− 累计专项附加扣除
//   当月应预扣 = 累计应纳税所得额 × 税率 − 速算扣除数 − 已预扣合计
// 只做估算：本年此前的收入按本 App 算出的各月应发累计；年中开始用时可在设置里
// 填「此前已预扣税额」修正（`taxPriorWithheldCents`）。

import '../core/l10n.dart';
import 'piece_work.dart';
import 'salary_config.dart';
import 'salary_model.dart';
import 'shift_rotation.dart';

/// 小时工资（分）：加班基数 ÷（月计薪天数 ÷ 100）÷（日标准工时 ÷ 60）。
///
/// 默认 21.75 天、8 小时，即「月工资 ÷ 21.75 ÷ 8」—— 劳社部发〔2008〕3 号口径。
/// 全 app 只在这一处算（E19）；`SalaryConfig.effectiveHourlyCents` 用同一套
/// 分子分母折算时薪制没填时薪时的兜底。
int hourlyWageCentsOf(SalaryConfig config) => hourlyFromBaseCents(
    config.overtimeBaseCents(),
    config.monthPaidDaysCenti,
    config.dailyStandardMinutes);

/// 月薪制按分钟算的钱（分）：小时工资用**整数分子一次算完再舍入**。
///
/// 小时工资（分/小时）= 加班基数 × 6000 ÷（月计薪天数 × 日标准分钟）；乘回
/// 分钟与百分比再除 6000，约掉后就是 `基数 × 分钟 × 百分比 ÷ (天数 × 分钟)`。
/// 先把时薪舍成整分再乘会差几分：比如 5000 元 ÷ 21.75 天 ÷ 8 小时 =
/// 28.7356 元/小时，1 小时 150% 加班先舍成 28.74 再乘得 43.11 元，
/// 一次算完是 43.10 元。加班费与请假扣款共用这一个口径（E19）。
int salaryPayCentsForMinutes(SalaryConfig config, int minutes, int percent) {
  if (minutes <= 0 || percent <= 0) return 0;
  final days =
      config.monthPaidDaysCenti <= 0 ? 2175 : config.monthPaidDaysCenti;
  final mins =
      config.dailyStandardMinutes <= 0 ? 480 : config.dailyStandardMinutes;
  final denom = days * mins;
  if (denom <= 0) return 0;
  return salaryRoundDiv(config.overtimeBaseCents() * minutes * percent, denom);
}

/// 社保 + 公积金的个人部分（分）与缴费基数（分）。
class SocialDeduction {
  const SocialDeduction({
    required this.baseCents,
    required this.socialCents,
    required this.housingFundCents,
  });

  final int baseCents;
  final int socialCents;
  final int housingFundCents;

  int get totalCents => socialCents + housingFundCents;
}

const SocialDeduction _zeroSocial =
    SocialDeduction(baseCents: 0, socialCents: 0, housingFundCents: 0);

/// 缴费基数：按当月应发（`gross`）或用户手填，再夹到 [min, max]（0 = 不限）。
int socialBaseCentsOf(SalaryConfig config, int gross) {
  var base =
      config.socialBaseMode == SocialBaseMode.manual
          ? config.socialBaseManualCents
          : gross;
  if (config.socialBaseMinCents > 0 && base < config.socialBaseMinCents) {
    base = config.socialBaseMinCents;
  }
  if (config.socialBaseMaxCents > 0 && base > config.socialBaseMaxCents) {
    base = config.socialBaseMaxCents;
  }
  if (base < 0) base = 0;
  return base;
}

/// 某月应发 [gross] 对应的社保 / 公积金个人部分；总开关关着返回全 0。
SocialDeduction socialDeductionFor(SalaryConfig config, int gross) {
  if (!config.socialEnabled) return _zeroSocial;
  final base = socialBaseCentsOf(config, gross);
  final social = salaryRoundDiv(
      base *
          (config.pensionBp +
              config.medicalBp +
              config.unemploymentBp),
      10000);
  final housing = salaryRoundDiv(base * config.housingFundBp, 10000);
  return SocialDeduction(
      baseCents: base, socialCents: social, housingFundCents: housing);
}

/// 个税：7 级超额累进的「累计应纳税额」（输入为累计应纳税所得额，分）。
///
/// 级距换算成分：36000 / 144000 / 300000 / 420000 / 660000 / 960000 元，税率
/// 3% / 10% / 20% / 25% / 30% / 35% / 45%，速算扣除数 0 / 2520 / 16920 /
/// 31920 / 52920 / 85920 / 181920 元。
int cumulativeTaxCents(int cumulativeTaxableCents) {
  if (cumulativeTaxableCents <= 0) return 0;
  const levels = <(int, int, int)>[
    (3600000, 3, 0),
    (14400000, 10, 252000),
    (30000000, 20, 1692000),
    (42000000, 25, 3192000),
    (66000000, 30, 5292000),
    (96000000, 35, 8592000),
    (0, 45, 18192000),
  ];
  for (final (cap, rate, quick) in levels) {
    if (cap == 0 || cumulativeTaxableCents <= cap) {
      return salaryRoundDiv(cumulativeTaxableCents * rate, 100) - quick;
    }
  }
  return 0;
}

/// 累计应纳税所得额（分）：累计收入 − 5000 × 月数 − 累计专项扣除（社保公积金
/// 个人部分）−（专项附加扣除 + 其他税前扣除 + 企业年金）× 月数。
/// 结果可能为负（不用交税）。
int cumulativeTaxableCentsFor({
  required SalaryConfig config,
  required int grossBeforeTaxCents,
  required List<int> priorGross,
}) {
  var prevGross = 0, prevSocial = 0;
  for (final g in priorGross) {
    prevGross += g;
    prevSocial += socialDeductionFor(config, g).totalCents;
  }
  final curSocial =
      socialDeductionFor(config, grossBeforeTaxCents).totalCents;
  final monthIndex = priorGross.length + 1;
  // 「其他扣除」与企业年金也是按月固定额，按累计月数一起减（年金在工资条里
  // 既扣现金、也进个税 App 的「本期其他扣除」；`taxOtherMonthlyCents` 只减税）。
  final monthlyDeduct = config.taxSpecialMonthlyCents +
      config.taxOtherMonthlyCents +
      config.annuityCents;
  return prevGross +
      grossBeforeTaxCents -
      500000 * monthIndex -
      prevSocial -
      curSocial -
      monthlyDeduct * monthIndex;
}

/// 期间 [fromDay]..[toDay] 里生效的按月补发 / 补扣合计（分，正补发负补扣）。
int monthAdjustmentInRange(SalaryConfig config, int fromDay, int toDay) {
  if (config.monthAdjustments.isEmpty) return 0;
  var total = 0;
  for (final e in config.monthAdjustments.entries) {
    final y = e.key ~/ 100, m = e.key % 100;
    final first = dayNumber(DateTime.utc(y, m, 1));
    final last = dayNumber(DateTime.utc(y, m + 1, 0));
    if (last >= fromDay && first <= toDay) total += e.value;
  }
  return total;
}

/// 当月应预扣个税（分）：累计应纳税额 − 已预扣合计，小于 0 按 0。
int monthlyTaxCents({
  required SalaryConfig config,
  required int grossBeforeTaxCents,
  required List<int> priorGross,
  required int withheldSoFarCents,
}) {
  if (!config.taxEnabled) return 0;
  final taxable = cumulativeTaxableCentsFor(
      config: config,
      grossBeforeTaxCents: grossBeforeTaxCents,
      priorGross: priorGross);
  final tax = cumulativeTaxCents(taxable) - withheldSoFarCents;
  return tax < 0 ? 0 : tax;
}

/// 把各模式填好的草稿收成最终结果：算社保 / 公积金 / 个税 / 其他扣项与到手。
///
/// 明细行的顺序就是草稿里 `lines` 的顺序；这里只在末尾追加减项（社保、公积金、
/// 个税、其他扣项）。
SalaryResult finishSalary({
  required SalaryConfig config,
  required SalaryDraft draft,
  List<int> priorGross = const <int>[],
  int? withheldSoFarCents,
}) {
  final lines = List<SalaryLine>.of(draft.lines);
  final adjust = monthAdjustmentInRange(config, draft.fromDay, draft.toDay);
  if (adjust > 0) {
    lines.add(SalaryLine(
        label: L10n.salaryLineBackPay, amountCents: adjust));
  } else if (adjust < 0) {
    lines.add(SalaryLine(
        label: L10n.salaryLineBackDeduct,
        amountCents: -adjust,
        isDeduction: true));
  }
  // 年终奖按区间命中月份累加（只有 > 0 才加行），与月度奖金 / 补发补扣同一套
  // 「月份与区间有重叠即命中」口径；四种计薪方式都经过这里，计入应发与累计预扣。
  final yearEnd = yearEndBonusInRange(config, draft.fromDay, draft.toDay);
  if (yearEnd > 0) {
    lines.add(SalaryLine(
        label: L10n.salaryLineYearEndBonus, amountCents: yearEnd));
  }
  final gross = draft.baseCents +
      draft.fixedCents +
      draft.bonusCents +
      draft.allowanceCents +
      draft.variableCents +
      config.otherAddCents +
      yearEnd +
      adjust -
      draft.leaveDeductCents;

  var social = 0, housing = 0;
  if (config.socialEnabled) {
    final d = socialDeductionFor(config, gross);
    social = d.socialCents;
    housing = d.housingFundCents;
    if (social > 0) {
      lines.add(SalaryLine(
        label: L10n.salaryLineSocial,
        amountCents: social,
        detail: L10n.salarySocialDetail(d.baseCents),
        isDeduction: true,
      ));
    }
    if (housing > 0) {
      lines.add(SalaryLine(
        label: L10n.salaryLineHousingFund,
        amountCents: housing,
        detail: L10n.salarySocialDetail(d.baseCents),
        isDeduction: true,
      ));
    }
  }

  final annuity = config.annuityCents > 0 ? config.annuityCents : 0;
  if (annuity > 0) {
    lines.add(SalaryLine(
      label: L10n.salaryLineAnnuity,
      amountCents: annuity,
      isDeduction: true,
    ));
  }

  var tax = 0;
  if (config.taxEnabled) {
    final withheld = withheldSoFarCents ?? config.taxPriorWithheldCents;
    tax = monthlyTaxCents(
      config: config,
      grossBeforeTaxCents: gross,
      priorGross: priorGross,
      withheldSoFarCents: withheld,
    );
    if (tax > 0) {
      final taxable = cumulativeTaxableCentsFor(
          config: config,
          grossBeforeTaxCents: gross,
          priorGross: priorGross);
      lines.add(SalaryLine(
        label: L10n.salaryLineTax,
        amountCents: tax,
        detail: L10n.salaryTaxDetail(taxable < 0 ? 0 : taxable),
        isDeduction: true,
      ));
    }
  }
  if (config.otherDeductCents > 0) {
    lines.add(SalaryLine(
      label: L10n.salaryLineOtherDeduct,
      amountCents: config.otherDeductCents,
      isDeduction: true,
    ));
  }
  // 年终奖「单独计税 / 并入综合所得」双算法本版不做：开了个税且有年终奖时
  // 只在提示里说明当前按并入综合所得估算。
  final warnings = List<String>.of(draft.warnings);
  if (config.taxEnabled && yearEnd > 0) {
    warnings.add(L10n.salaryWarnYearEndBonusTax);
  }

  return SalaryResult(
    fromDay: draft.fromDay,
    toDay: draft.toDay,
    mode: config.mode,
    baseCents: draft.baseCents,
    fixedCents: draft.fixedCents,
    bonusCents: draft.bonusCents,
    allowanceCents: draft.allowanceCents,
    overtimeCents: draft.variableCents,
    otherAddCents: config.otherAddCents,
    leaveDeductCents: draft.leaveDeductCents,
    socialCents: social,
    housingFundCents: housing,
    annuityCents: annuity,
    taxCents: tax,
    otherDeductCents: config.otherDeductCents,
    adjustCents: adjust,
    grossBeforeTaxCents: gross,
    netCents: gross - social - housing - annuity - tax - config.otherDeductCents,
    lines: List<SalaryLine>.unmodifiable(lines),
    hoursLines: List<SalaryLine>.unmodifiable(draft.hoursLines),
    days: List<SalaryDayFact>.unmodifiable(draft.days),
    workDays: draft.workDays,
    workMinutes: draft.workMinutes,
    normalWorkedMinutes: draft.normalWorkedMinutes,
    overtimeWorkdayMinutes: draft.otWorkday,
    overtimeRestMinutes: draft.otRest,
    overtimeHolidayMinutes: draft.otHoliday,
    nightShifts: draft.nightShifts,
    nightMinutes: draft.nightMinutes,
    statutoryDaysWorked: draft.statutoryDaysWorked,
    leaveMinutes: draft.leaveMinutes,
    missingTimeDays: draft.missingTimeDays,
    unscheduledDays: draft.unscheduledDays,
    blankDays: draft.blankDays,
    compOffsetWorkdayMinutes: draft.compOffsetWorkdayMinutes,
    compOffsetRestMinutes: draft.compOffsetRestMinutes,
    uncoveredCompMinutes: draft.uncoveredCompMinutes,
    pieceEntries: List<PieceEntry>.unmodifiable(draft.pieceEntries),
    warnings: List<String>.unmodifiable(warnings),
  );
}

/// 夜班津贴（分）：按班 = 班数 × 金额；按小时 = 夜班工时 × 金额 ÷ 60。
int nightAllowanceCentsOf({
  required SalaryConfig config,
  required int nightShifts,
  required int nightMinutes,
}) {
  if (config.nightAllowanceCents <= 0) return 0;
  return config.nightMode == NightAllowanceMode.perHour
      ? salaryRoundDiv(config.nightAllowanceCents * nightMinutes, 60)
      : config.nightAllowanceCents * nightShifts;
}
