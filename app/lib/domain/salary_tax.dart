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

/// 小时工资（分）：加班基数 ÷（月计薪天数 ÷ 100）÷（日标准工时 ÷ 60）。
///
/// 默认 21.75 天、8 小时，即「月工资 ÷ 21.75 ÷ 8」—— 劳社部发〔2008〕3 号口径。
/// 全 app 只在这一处算（E19）；`SalaryConfig.effectiveHourlyCents` 用同一套
/// 分子分母折算时薪制没填时薪时的兜底。
int hourlyWageCentsOf(SalaryConfig config) => hourlyFromBaseCents(
    config.overtimeBaseCents(),
    config.monthPaidDaysCenti,
    config.dailyStandardMinutes);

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
/// 个人部分）− 每月专项附加扣除 × 月数。结果可能为负（不用交税）。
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
  return prevGross +
      grossBeforeTaxCents -
      500000 * monthIndex -
      prevSocial -
      curSocial -
      config.taxSpecialMonthlyCents * monthIndex;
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
  final gross = draft.baseCents +
      draft.fixedCents +
      draft.allowanceCents +
      draft.variableCents +
      config.otherAddCents -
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

  return SalaryResult(
    fromDay: draft.fromDay,
    toDay: draft.toDay,
    mode: config.mode,
    baseCents: draft.baseCents,
    fixedCents: draft.fixedCents,
    allowanceCents: draft.allowanceCents,
    overtimeCents: draft.variableCents,
    otherAddCents: config.otherAddCents,
    leaveDeductCents: draft.leaveDeductCents,
    socialCents: social,
    housingFundCents: housing,
    taxCents: tax,
    otherDeductCents: config.otherDeductCents,
    grossBeforeTaxCents: gross,
    netCents: gross - social - housing - tax - config.otherDeductCents,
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
    warnings: List<String>.unmodifiable(draft.warnings),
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
