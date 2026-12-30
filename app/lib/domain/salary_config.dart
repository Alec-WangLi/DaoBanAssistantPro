// app/lib/domain/salary_config.dart
//
// 「工资计算」的配置模型 —— 纯 Dart，只负责存什么、怎么容错解析，不算钱。
//
// 金额一律用「分」（int）存与算：浮点 0.1+0.2 那种误差在工资单上就是「差一分」，
// 而差一分是最容易招来反馈的那类问题。百分比用整数：倍率 / 扣款比例用「百分数」
// （150 = 150%），社保公积金用「基点」（800 = 8.00%）。
//
// 四种计薪方式（`SalaryPayMode`）决定工资页按什么算：
//   · monthly 月薪：倒班 / 常白班，按排班 + 请假加班 + 节假日算；
//   · hourly  时薪：小时工 / 兼职，按工时 × 时薪；
//   · daily   日薪：日结工，按出勤天 × 日薪；
//   · piece   计件：按件数 × 工序单价（记录在独立的表里）。
//
// 每一种方式都有「合理默认值 + 可改」：法定部分（21.75、150/200/300）取国标或
// 行业最常见口径，其余全部可在设置页改 —— 调研下来没有唯一法定算法，与其猜一个
// 唯一答案，不如把口径摊开让用户改。

import 'dart:convert' show jsonDecode, jsonEncode;

import 'salary_items.dart';

part 'salary_config_codec.dart';

/// 计薪方式。
enum SalaryPayMode {
  monthly,
  hourly,
  daily,
  piece;

  static SalaryPayMode fromName(String? s) {
    for (final m in values) {
      if (m.name == s) return m;
    }
    return monthly;
  }
}

/// 夜班津贴的计费方式。
enum NightAllowanceMode {
  /// 按班：一个夜班（上班且有夜班标记）给固定金额。
  perShift,

  /// 按小时：夜班上的实际工时小时数 × 每小时金额。
  perHour;

  static NightAllowanceMode fromName(String? s) =>
      s == 'perHour' ? perHour : perShift;
}

/// 加班基数口径。
enum OvertimeBaseMode {
  /// 只算基本工资（国标口径，默认）。
  basic,

  /// 基本工资 + 固定补贴。
  basicPlusFixed,

  /// 自己填一个基数。
  custom;

  static OvertimeBaseMode fromName(String? s) {
    for (final m in values) {
      if (m.name == s) return m;
    }
    return basic;
  }
}

/// 日薪制的加班基数口径（2026-12-30）。
enum DailyOvertimeBaseMode {
  /// 按日薪（默认，= 旧行为）：加班费与法定补差直接用 `dailyRateCents`。
  dailyRate,

  /// 自定义：按元/天另填 `dailyOvertimeBaseCustomCents`（0 时回落按日薪）。
  custom;

  static DailyOvertimeBaseMode fromName(String? s) =>
      s == 'custom' ? custom : dailyRate;
}

/// 社保公积金缴费基数口径。
enum SocialBaseMode {
  /// 按当月应发合计（自动）。
  gross,

  /// 按用户手填的基数。
  manual;

  static SocialBaseMode fromName(String? s) =>
      s == 'manual' ? manual : gross;
}

/// 综合工时制「月标准工时」的口径。
enum MonthlyStandardMode {
  /// 手填固定小时数（`monthlyStandardMinutes`，默认 165h20m）。
  fixed,

  /// 按当月法定工作日 × 日标准工时自动算（例如 11 月 21 天 × 8 = 168 小时）。
  statutoryWorkdays;

  static MonthlyStandardMode fromName(String? s) =>
      s == 'statutoryWorkdays' ? statutoryWorkdays : fixed;
}

/// 工资模板的合法 id（`templateId == ''` 表示未选模板 / 旧配置）。
const List<String> kSalaryTemplateIds = [
  'standard',
  'timed',
  'comprehensive',
  'performance',
];

/// 工厂计时模板的用工性质（决定社保 / 个税默认口径）。
enum SalaryEmploymentType {
  /// 非模板用户 / 未选择。
  none,

  /// 非全日制：结算 ≤15 日，多不缴社保。
  partTime,

  /// 劳务派遣：派遣单位缴五险一金。
  dispatch,

  /// 平台零工 / 日结（劳务关系）：个税按劳务报酬预扣。
  gig;

  static SalaryEmploymentType fromName(String? s) {
    for (final m in values) {
      if (m.name == s) return m;
    }
    return none;
  }
}

/// 年终奖的个税口径：并入综合所得（默认，旧行为）或单独计税。
enum YearEndBonusTaxMode {
  combined,
  separate;

  static YearEndBonusTaxMode fromName(String? s) =>
      s == 'separate' ? separate : combined;
}

/// 个税口径：工资薪金累计预扣（默认）或劳务报酬预扣。
enum SalaryIncomeTaxMode {
  wage,
  labor;

  static SalaryIncomeTaxMode fromName(String? s) =>
      s == 'labor' ? labor : wage;
}

/// 小时工资折算（分）：`base × 6000 ÷ (days × mins)`（半进位）。默认 21.75 天、
/// 480 分钟即「月工资 ÷ 21.75 ÷ 8」。全 app 的折算口径只有这一处（E19）。
///
/// 注意：这里返回的是**用来显示 / 整小时**的舍入值；按分钟算钱（加班、请假）
/// 走 `salary_tax.dart` 的 `salaryPayCentsForMinutes`，用整数分子一次舍完。
int hourlyFromBaseCents(int baseCents, int monthPaidDaysCenti, int dailyStandardMinutes) {
  final days = monthPaidDaysCenti <= 0 ? 2175 : monthPaidDaysCenti;
  final mins = dailyStandardMinutes <= 0 ? 480 : dailyStandardMinutes;
  final denom = days * mins;
  if (denom <= 0) return 0;
  return (baseCents * 6000 + denom ~/ 2) ~/ denom;
}

/// 一份工资配置。`const SalaryConfig()` 就是全部默认值。
class SalaryConfig {
  const SalaryConfig({
    this.mode = SalaryPayMode.monthly,
    this.name = '',
    this.basicCents = 0,
    this.fixedCents = 0,
    this.otherAllowanceCents = 0,
    this.otherAddCents = 0,
    this.otherDeductCents = 0,
    this.nightMode = NightAllowanceMode.perShift,
    this.nightAllowanceCents = 0,
    this.hourlyRateCents = 0,
    this.dailyRateCents = 0,
    this.overtimeBaseMode = OvertimeBaseMode.basic,
    this.overtimeBaseCustomCents = 0,
    this.dailyOvertimeBaseMode = DailyOvertimeBaseMode.dailyRate,
    this.dailyOvertimeBaseCustomCents = 0,
    this.overtimeWorkdayPercent = 150,
    this.overtimeRestPercent = 200,
    this.overtimeHolidayPercent = 300,
    this.holidayTotalMode = false,
    this.dailyStandardMinutes = 480,
    this.monthPaidDaysCenti = 2175,
    this.monthlyStandardMinutes = 9920,
    this.comprehensive = false,
    this.leaveAnnualPercent = 0,
    this.leavePersonalPercent = 100,
    this.leaveSickPercent = 100,
    this.leaveOtherPercent = 100,
    this.socialEnabled = false,
    this.socialBaseMode = SocialBaseMode.gross,
    this.socialBaseManualCents = 0,
    this.pensionBp = 800,
    this.medicalBp = 200,
    this.unemploymentBp = 50,
    this.housingFundBp = 1200,
    this.socialBaseMinCents = 0,
    this.socialBaseMaxCents = 0,
    this.taxEnabled = false,
    this.taxSpecialMonthlyCents = 0,
    this.taxOtherMonthlyCents = 0,
    this.taxPriorWithheldCents = 0,
    this.breakMinutesPerShift = 0,
    this.bonusCents = 0,
    this.annuityCents = 0,
    this.overtimeNextMonth = false,
    this.monthlyStandardMode = MonthlyStandardMode.fixed,
    this.monthAdjustments = const <int, int>{},
    this.monthlyBonusOverrides = const <int, int>{},
    this.yearEndBonuses = const <int, int>{},
    this.payday = 0,
    this.templateId = '',
    this.employmentType = SalaryEmploymentType.none,
    this.shownItems = const <String>[],
    this.customAddItems = const <SalaryCustomItem>[],
    this.customDeductItems = const <SalaryCustomItem>[],
    this.housingBaseManualCents = 0,
    this.housingBaseMinCents = 0,
    this.housingBaseMaxCents = 0,
    this.yearEndTaxMode = YearEndBonusTaxMode.combined,
    this.taxMode = SalaryIncomeTaxMode.wage,
  });

  final SalaryPayMode mode;

  /// 姓名（可选，只进导出表头）。
  final String name;

  // ── 工资构成（月薪制）──────────────────────────────────────────────────
  final int basicCents;
  final int fixedCents;
  final int otherAllowanceCents;
  final int otherAddCents;
  final int otherDeductCents;

  /// 月度奖金（默认每月相同，算进应发）；某个月不同就写进 [monthAdjustments]。
  final int bonusCents;

  // ── 夜班津贴（月薪 / 时薪）─────────────────────────────────────────────
  final NightAllowanceMode nightMode;
  final int nightAllowanceCents;

  // ── 时薪 / 日薪 ────────────────────────────────────────────────────────
  /// 时薪制：元/小时（分）。0 时退回用「加班基数」折算出的时薪。
  final int hourlyRateCents;

  /// 日薪制：元/天（分）。
  final int dailyRateCents;

  // ── 加班 ───────────────────────────────────────────────────────────────
  final OvertimeBaseMode overtimeBaseMode;
  final int overtimeBaseCustomCents;
  /// 日薪制加班基数口径（默认按日薪 = 旧行为）与自定义金额（分/天）。
  final DailyOvertimeBaseMode dailyOvertimeBaseMode;
  final int dailyOvertimeBaseCustomCents;

  /// 加班倍率（百分数）：工作日延长 / 休息日 / 法定节假日。
  final int overtimeWorkdayPercent;
  final int overtimeRestPercent;
  final int overtimeHolidayPercent;

  /// 法定节假日 300% 的口径：false = 另付 300%（当天正常工资照发，再付 3 倍，
  /// 合计约 400%，人社部主流口径）；true = 合计 300%（月薪里已含的 1 倍算在
  /// 3 倍里，额外再补 200%）。
  final bool holidayTotalMode;

  /// 日标准工时（分钟）：工作日超过这部分的工时按工作日加班倍率算。
  final int dailyStandardMinutes;

  /// 月计薪天数（×100）：21.75 → 2175。日/小时工资折算用。
  final int monthPaidDaysCenti;

  /// 综合工时制的月标准工时（分钟）：默认 165 小时 20 分（≈ 20.67 天 × 8）。
  final int monthlyStandardMinutes;

  /// 综合工时制的月标准工时口径（只作用于月薪制 + 综合工时）。
  final MonthlyStandardMode monthlyStandardMode;

  /// 是否综合计算工时制（只作用于月薪制）。
  final bool comprehensive;

  /// 加班（值班）费次月发放：月薪制下，本月工资里的加班费按**上个月**的排班
  /// 与加班记录算（本月排班产生的加班算到下个月）。默认 false。
  final bool overtimeNextMonth;

  // ── 请假扣款比例（百分数）───────────────────────────────────────────────
  final int leaveAnnualPercent;
  final int leavePersonalPercent;
  final int leaveSickPercent;
  final int leaveOtherPercent;

  // ── 社保公积金（可选）───────────────────────────────────────────────────
  final bool socialEnabled;
  final SocialBaseMode socialBaseMode;
  final int socialBaseManualCents;
  final int pensionBp;
  final int medicalBp;
  final int unemploymentBp;
  final int housingFundBp;

  /// 缴费基数上下限（分）；0 = 不限。
  final int socialBaseMinCents;
  final int socialBaseMaxCents;

  // ── 个税（可选）─────────────────────────────────────────────────────────
  final bool taxEnabled;

  /// 每月专项附加扣除合计（分）。
  final int taxSpecialMonthlyCents;

  /// 每月「其他扣除」（分）：个税 App「本期其他扣除」里不带扣款的项目（公务交通、
  /// 通讯补贴等免税部分）。只减少应纳税所得额，不从应发里扣钱。
  final int taxOtherMonthlyCents;

  /// 企业年金（个人部分，分/月）：既从应发里扣（进到手），也减少应纳税所得额。
  final int annuityCents;

  /// 本年此前已预扣税额（分）：年中开始用本 App 时填写，用来修正累计预扣。
  final int taxPriorWithheldCents;

  /// 每个班次扣除的休息 / 用餐时间（分钟）—— 12 小时班常见扣 30–90 分钟。
  final int breakMinutesPerShift;

  /// 按月补发 / 补扣：键 = 年 × 100 + 月，值 = 分；正数补发、负数补扣。
  /// 只有落在所算期间里的月份才生效（见 `monthAdjustmentFor`）。
  final Map<int, int> monthAdjustments;

  /// 某年某月的补发 / 补扣（分）；没设过返回 0。
  int monthAdjustmentFor(int year, int month) =>
      monthAdjustments[year * 100 + month] ?? 0;

  /// 按月覆盖的月度奖金 / 绩效（分）：键 = 年 × 100 + 月，值 = 分；0 是有效的
  /// 覆盖值（该月没有奖金）。有覆盖用覆盖值，否则用默认 [bonusCents]。
  /// 与 [monthAdjustments]（补发 / 补扣）互不混用。
  final Map<int, int> monthlyBonusOverrides;

  /// 某个年 / 月的年终奖（分）：键 = 年 × 100 + 月，只在该月生效；非负，0 不入表。
  final Map<int, int> yearEndBonuses;

  /// 每月发薪日（1–31；0 = 未设置）。桌面「工资 / 工时」卡的发薪日倒计时用它；
  /// 当月没有这一天时按当月最后一天算（如 31 → 2 月 28/29 日）。v0.15.14。
  final int payday;

  // ── 工资通用模板（2026-12-24，纯 JSON 字段、无 Drift 迁移）────────────────
  /// 已选模板 id：`standard` / `timed` / `comprehensive` / `performance`；
  /// 空串 = 未选模板（旧配置，行为与之前完全一致）。
  final String templateId;

  /// 工厂计时模板的用工性质。
  final SalaryEmploymentType employmentType;

  /// 对照工资条勾选的显示项 id（空 = 旧配置全部显示；只控制显示不删值）。
  final List<String> shownItems;

  /// 自定义加项：进应发、计税与社保基数。
  final List<SalaryCustomItem> customAddItems;

  /// 自定义减项：税后从到手扣（不减税）。
  final List<SalaryCustomItem> customDeductItems;

  /// 单独手填的公积金基数（分）；0 = 与社保基数相同。
  final int housingBaseManualCents;

  /// 公积金基数下限 / 上限（分）；0 = 不限。
  final int housingBaseMinCents;
  final int housingBaseMaxCents;

  /// 年终奖个税口径（默认并入综合所得，与旧行为一致）。
  final YearEndBonusTaxMode yearEndTaxMode;

  /// 个税口径（默认工资薪金累计预扣，与旧行为一致）。
  final SalaryIncomeTaxMode taxMode;

  /// 某年某月的月度奖金覆盖值（分）；没设过返回 null（走默认 [bonusCents]）。
  int? monthlyBonusOverrideFor(int year, int month) =>
      monthlyBonusOverrides[year * 100 + month];

  /// 某年某月实际生效的月度奖金（分）：覆盖优先（可为 0），否则默认 [bonusCents]。
  int effectiveBonusCentsForMonth(int year, int month) =>
      monthlyBonusOverrides[year * 100 + month] ?? bonusCents;

  /// 某年某月的年终奖（分）；没设过返回 0。
  int yearEndBonusForMonth(int year, int month) =>
      yearEndBonuses[year * 100 + month] ?? 0;

  /// 小时工资的分子分母口径（算钱时用）：
  /// 小时工资 = 加班基数 ÷ (月计薪天数/100) ÷ (日标准工时/60)。
  /// 这里只暴露一个折算工具，避免调用点各写一次算式。
  int get standardDailyMinutesForRate => dailyStandardMinutes;

  /// 加班基数（分）。
  int overtimeBaseCents() => switch (overtimeBaseMode) {
        OvertimeBaseMode.basic => basicCents,
        OvertimeBaseMode.basicPlusFixed => basicCents + fixedCents,
        OvertimeBaseMode.custom => overtimeBaseCustomCents,
      };

  /// 日薪制的加班基数（分/天）：自定义且金额 > 0 用自定义，否则按日薪。
  /// 只作用于日薪制的工作日超时加班、法定节假日补差与明细小时工资；
  /// 基本日薪（出勤天数 × 日薪）仍用 [dailyRateCents]。
  int dailyOvertimeBaseCents() =>
      dailyOvertimeBaseMode == DailyOvertimeBaseMode.custom &&
              dailyOvertimeBaseCustomCents > 0
          ? dailyOvertimeBaseCustomCents
          : dailyRateCents;

  /// 时薪制实际使用的时薪（分/小时）：填了 hourlyRateCents 直接用它，否则
  /// 按「加班基数」折算出小时工资（同一套 21.75 / 8 口径）。
  int effectiveHourlyCents() {
    if (mode == SalaryPayMode.hourly && hourlyRateCents > 0) {
      return hourlyRateCents;
    }
    return hourlyFromBaseCents(
        overtimeBaseCents(), monthPaidDaysCenti, dailyStandardMinutes);
  }

  SalaryConfig copyWith({
    SalaryPayMode? mode,
    String? name,
    int? basicCents,
    int? fixedCents,
    int? otherAllowanceCents,
    int? otherAddCents,
    int? otherDeductCents,
    NightAllowanceMode? nightMode,
    int? nightAllowanceCents,
    int? hourlyRateCents,
    int? dailyRateCents,
    OvertimeBaseMode? overtimeBaseMode,
    int? overtimeBaseCustomCents,
    DailyOvertimeBaseMode? dailyOvertimeBaseMode,
    int? dailyOvertimeBaseCustomCents,
    int? overtimeWorkdayPercent,
    int? overtimeRestPercent,
    int? overtimeHolidayPercent,
    bool? holidayTotalMode,
    int? dailyStandardMinutes,
    int? monthPaidDaysCenti,
    int? monthlyStandardMinutes,
    bool? comprehensive,
    int? leaveAnnualPercent,
    int? leavePersonalPercent,
    int? leaveSickPercent,
    int? leaveOtherPercent,
    bool? socialEnabled,
    SocialBaseMode? socialBaseMode,
    int? socialBaseManualCents,
    int? pensionBp,
    int? medicalBp,
    int? unemploymentBp,
    int? housingFundBp,
    int? socialBaseMinCents,
    int? socialBaseMaxCents,
    bool? taxEnabled,
    int? taxSpecialMonthlyCents,
    int? taxOtherMonthlyCents,
    int? taxPriorWithheldCents,
    int? breakMinutesPerShift,
    int? bonusCents,
    int? annuityCents,
    bool? overtimeNextMonth,
    MonthlyStandardMode? monthlyStandardMode,
    Map<int, int>? monthAdjustments,
    Map<int, int>? monthlyBonusOverrides,
    Map<int, int>? yearEndBonuses,
    int? payday,
    String? templateId,
    SalaryEmploymentType? employmentType,
    List<String>? shownItems,
    List<SalaryCustomItem>? customAddItems,
    List<SalaryCustomItem>? customDeductItems,
    int? housingBaseManualCents,
    int? housingBaseMinCents,
    int? housingBaseMaxCents,
    YearEndBonusTaxMode? yearEndTaxMode,
    SalaryIncomeTaxMode? taxMode,
  }) {
    return SalaryConfig(
      mode: mode ?? this.mode,
      name: name ?? this.name,
      basicCents: basicCents ?? this.basicCents,
      fixedCents: fixedCents ?? this.fixedCents,
      otherAllowanceCents: otherAllowanceCents ?? this.otherAllowanceCents,
      otherAddCents: otherAddCents ?? this.otherAddCents,
      otherDeductCents: otherDeductCents ?? this.otherDeductCents,
      bonusCents: bonusCents ?? this.bonusCents,
      nightMode: nightMode ?? this.nightMode,
      nightAllowanceCents: nightAllowanceCents ?? this.nightAllowanceCents,
      hourlyRateCents: hourlyRateCents ?? this.hourlyRateCents,
      dailyRateCents: dailyRateCents ?? this.dailyRateCents,
      overtimeBaseMode: overtimeBaseMode ?? this.overtimeBaseMode,
      overtimeBaseCustomCents:
          overtimeBaseCustomCents ?? this.overtimeBaseCustomCents,
      dailyOvertimeBaseMode:
          dailyOvertimeBaseMode ?? this.dailyOvertimeBaseMode,
      dailyOvertimeBaseCustomCents:
          dailyOvertimeBaseCustomCents ?? this.dailyOvertimeBaseCustomCents,
      overtimeWorkdayPercent:
          overtimeWorkdayPercent ?? this.overtimeWorkdayPercent,
      overtimeRestPercent: overtimeRestPercent ?? this.overtimeRestPercent,
      overtimeHolidayPercent:
          overtimeHolidayPercent ?? this.overtimeHolidayPercent,
      holidayTotalMode: holidayTotalMode ?? this.holidayTotalMode,
      dailyStandardMinutes:
          dailyStandardMinutes ?? this.dailyStandardMinutes,
      monthPaidDaysCenti: monthPaidDaysCenti ?? this.monthPaidDaysCenti,
      monthlyStandardMinutes:
          monthlyStandardMinutes ?? this.monthlyStandardMinutes,
      comprehensive: comprehensive ?? this.comprehensive,
      monthlyStandardMode: monthlyStandardMode ?? this.monthlyStandardMode,
      overtimeNextMonth: overtimeNextMonth ?? this.overtimeNextMonth,
      leaveAnnualPercent: leaveAnnualPercent ?? this.leaveAnnualPercent,
      leavePersonalPercent: leavePersonalPercent ?? this.leavePersonalPercent,
      leaveSickPercent: leaveSickPercent ?? this.leaveSickPercent,
      leaveOtherPercent: leaveOtherPercent ?? this.leaveOtherPercent,
      socialEnabled: socialEnabled ?? this.socialEnabled,
      socialBaseMode: socialBaseMode ?? this.socialBaseMode,
      socialBaseManualCents:
          socialBaseManualCents ?? this.socialBaseManualCents,
      pensionBp: pensionBp ?? this.pensionBp,
      medicalBp: medicalBp ?? this.medicalBp,
      unemploymentBp: unemploymentBp ?? this.unemploymentBp,
      housingFundBp: housingFundBp ?? this.housingFundBp,
      socialBaseMinCents: socialBaseMinCents ?? this.socialBaseMinCents,
      socialBaseMaxCents: socialBaseMaxCents ?? this.socialBaseMaxCents,
      taxEnabled: taxEnabled ?? this.taxEnabled,
      taxSpecialMonthlyCents:
          taxSpecialMonthlyCents ?? this.taxSpecialMonthlyCents,
      taxOtherMonthlyCents:
          taxOtherMonthlyCents ?? this.taxOtherMonthlyCents,
      taxPriorWithheldCents:
          taxPriorWithheldCents ?? this.taxPriorWithheldCents,
      breakMinutesPerShift:
          breakMinutesPerShift ?? this.breakMinutesPerShift,
      annuityCents: annuityCents ?? this.annuityCents,
      monthAdjustments: monthAdjustments ?? this.monthAdjustments,
      monthlyBonusOverrides:
          monthlyBonusOverrides ?? this.monthlyBonusOverrides,
      yearEndBonuses: yearEndBonuses ?? this.yearEndBonuses,
      payday: payday ?? this.payday,
      templateId: templateId ?? this.templateId,
      employmentType: employmentType ?? this.employmentType,
      shownItems: shownItems ?? this.shownItems,
      customAddItems: customAddItems ?? this.customAddItems,
      customDeductItems: customDeductItems ?? this.customDeductItems,
      housingBaseManualCents:
          housingBaseManualCents ?? this.housingBaseManualCents,
      housingBaseMinCents: housingBaseMinCents ?? this.housingBaseMinCents,
      housingBaseMaxCents: housingBaseMaxCents ?? this.housingBaseMaxCents,
      yearEndTaxMode: yearEndTaxMode ?? this.yearEndTaxMode,
      taxMode: taxMode ?? this.taxMode,
    );
  }

  /// 有没有填过任何东西（决定空状态与「打开开关后先引导去设置」）。
  bool get isConfigured {
    switch (mode) {
      case SalaryPayMode.monthly:
        return basicCents > 0;
      case SalaryPayMode.hourly:
        return effectiveHourlyCents() > 0;
      case SalaryPayMode.daily:
        return dailyRateCents > 0;
      case SalaryPayMode.piece:
        return true;
    }
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'version': 1,
        'mode': mode.name,
        'name': name,
        'basicCents': basicCents,
        'fixedCents': fixedCents,
        'otherAllowanceCents': otherAllowanceCents,
        'otherAddCents': otherAddCents,
        'otherDeductCents': otherDeductCents,
        'nightMode': nightMode.name,
        'nightAllowanceCents': nightAllowanceCents,
        'hourlyRateCents': hourlyRateCents,
        'dailyRateCents': dailyRateCents,
        'overtimeBaseMode': overtimeBaseMode.name,
        'overtimeBaseCustomCents': overtimeBaseCustomCents,
        'dailyOvertimeBaseMode': dailyOvertimeBaseMode.name,
        'dailyOvertimeBaseCustomCents': dailyOvertimeBaseCustomCents,
        'overtimeWorkdayPercent': overtimeWorkdayPercent,
        'overtimeRestPercent': overtimeRestPercent,
        'overtimeHolidayPercent': overtimeHolidayPercent,
        'holidayTotalMode': holidayTotalMode,
        'dailyStandardMinutes': dailyStandardMinutes,
        'monthPaidDaysCenti': monthPaidDaysCenti,
        'monthlyStandardMinutes': monthlyStandardMinutes,
        'comprehensive': comprehensive,
        'monthlyStandardMode': monthlyStandardMode.name,
        'overtimeNextMonth': overtimeNextMonth,
        'bonusCents': bonusCents,
        'annuityCents': annuityCents,
        'leaveAnnualPercent': leaveAnnualPercent,
        'leavePersonalPercent': leavePersonalPercent,
        'leaveSickPercent': leaveSickPercent,
        'leaveOtherPercent': leaveOtherPercent,
        'socialEnabled': socialEnabled,
        'socialBaseMode': socialBaseMode.name,
        'socialBaseManualCents': socialBaseManualCents,
        'pensionBp': pensionBp,
        'medicalBp': medicalBp,
        'unemploymentBp': unemploymentBp,
        'housingFundBp': housingFundBp,
        'socialBaseMinCents': socialBaseMinCents,
        'socialBaseMaxCents': socialBaseMaxCents,
        'taxEnabled': taxEnabled,
        'taxSpecialMonthlyCents': taxSpecialMonthlyCents,
        'taxOtherMonthlyCents': taxOtherMonthlyCents,
        'taxPriorWithheldCents': taxPriorWithheldCents,
        'breakMinutesPerShift': breakMinutesPerShift,
        // 存成规范 JSON 字符串（不是嵌套 Map）：`==` / `hashCode` 靠下面逐项
        // 比较 toJson 的值，嵌套 Map 比的是引用。
        'monthAdjust': monthAdjustmentsToJson(monthAdjustments),
        'monthlyBonusOverrides':
            monthlyBonusOverridesToJson(monthlyBonusOverrides),
        'yearEndBonuses': yearEndBonusesToJson(yearEndBonuses),
        'payday': payday,
        'templateId': templateId,
        'employmentType': employmentType.name,
        'shownItems': shownItemsToJson(shownItems),
        'customAddItems': salaryCustomItemsToJson(customAddItems),
        'customDeductItems': salaryCustomItemsToJson(customDeductItems),
        'housingBaseManualCents': housingBaseManualCents,
        'housingBaseMinCents': housingBaseMinCents,
        'housingBaseMaxCents': housingBaseMaxCents,
        'yearEndTaxMode': yearEndTaxMode.name,
        'taxMode': taxMode.name,
      };

  /// 容错解析：任何脏值 / 缺字段 / 越界值退回默认值或夹到合法区间，
  /// 绝不因为一条读不懂的配置让工资页打不开。
  static SalaryConfig fromJson(Object? raw) {
    if (raw is! Map) return const SalaryConfig();
    int intOf(String k, int fallback, {int min = 0, int? max}) {
      final v = raw[k];
      if (v is int) {
        var n = v;
        if (n < min) n = min;
        if (max != null && n > max) n = max;
        return n;
      }
      if (v is num) {
        // 非有限数（JSON `1e999` → Infinity）退回 fallback，别让 round() 抛异常。
        if (!v.isFinite) return fallback;
        var n = v.round();
        if (n < min) n = min;
        if (max != null && n > max) n = max;
        return n;
      }
      return fallback;
    }

    bool boolOf(String k, bool fallback) {
      final v = raw[k];
      return v is bool ? v : fallback;
    }

    String strOf(String k) {
      final v = raw[k];
      return v is String ? v : '';
    }

    const d = SalaryConfig();
    return SalaryConfig(
      mode: SalaryPayMode.fromName(raw['mode'] is String ? raw['mode'] as String : null),
      name: strOf('name'),
      basicCents: intOf('basicCents', d.basicCents),
      fixedCents: intOf('fixedCents', d.fixedCents),
      otherAllowanceCents: intOf('otherAllowanceCents', d.otherAllowanceCents),
      otherAddCents: intOf('otherAddCents', d.otherAddCents),
      otherDeductCents: intOf('otherDeductCents', d.otherDeductCents),
      nightMode: NightAllowanceMode.fromName(
          raw['nightMode'] is String ? raw['nightMode'] as String : null),
      nightAllowanceCents: intOf('nightAllowanceCents', d.nightAllowanceCents),
      hourlyRateCents: intOf('hourlyRateCents', d.hourlyRateCents),
      dailyRateCents: intOf('dailyRateCents', d.dailyRateCents),
      overtimeBaseMode: OvertimeBaseMode.fromName(raw['overtimeBaseMode'] is String
          ? raw['overtimeBaseMode'] as String
          : null),
      overtimeBaseCustomCents:
          intOf('overtimeBaseCustomCents', d.overtimeBaseCustomCents),
      // 日薪加班基数（2026-12-30）：旧 JSON 缺键 → 按日薪、自定义 0。
      dailyOvertimeBaseMode:
          dailyOvertimeBaseModeFrom(raw['dailyOvertimeBaseMode']),
      dailyOvertimeBaseCustomCents: intOf(
          'dailyOvertimeBaseCustomCents', d.dailyOvertimeBaseCustomCents,
          max: 9999999999),
      // 加班倍率下限 0（2026-12-30）：允许 0（= 该类加班不算钱）。
      overtimeWorkdayPercent:
          intOf('overtimeWorkdayPercent', d.overtimeWorkdayPercent, min: 0, max: 1000),
      overtimeRestPercent:
          intOf('overtimeRestPercent', d.overtimeRestPercent, min: 0, max: 1000),
      overtimeHolidayPercent:
          intOf('overtimeHolidayPercent', d.overtimeHolidayPercent, min: 0, max: 1000),
      holidayTotalMode: boolOf('holidayTotalMode', d.holidayTotalMode),
      dailyStandardMinutes:
          intOf('dailyStandardMinutes', d.dailyStandardMinutes, min: 60, max: 1440),
      monthPaidDaysCenti:
          intOf('monthPaidDaysCenti', d.monthPaidDaysCenti, min: 100, max: 3100),
      monthlyStandardMinutes: intOf(
          'monthlyStandardMinutes', d.monthlyStandardMinutes,
          min: 60, max: 744 * 60),
      comprehensive: boolOf('comprehensive', d.comprehensive),
      monthlyStandardMode: MonthlyStandardMode.fromName(
          raw['monthlyStandardMode'] is String
              ? raw['monthlyStandardMode'] as String
              : null),
      overtimeNextMonth: boolOf('overtimeNextMonth', d.overtimeNextMonth),
      bonusCents: intOf('bonusCents', d.bonusCents),
      annuityCents: intOf('annuityCents', d.annuityCents),
      leaveAnnualPercent:
          intOf('leaveAnnualPercent', d.leaveAnnualPercent, max: 100),
      leavePersonalPercent:
          intOf('leavePersonalPercent', d.leavePersonalPercent, max: 100),
      leaveSickPercent: intOf('leaveSickPercent', d.leaveSickPercent, max: 100),
      leaveOtherPercent:
          intOf('leaveOtherPercent', d.leaveOtherPercent, max: 100),
      socialEnabled: boolOf('socialEnabled', d.socialEnabled),
      socialBaseMode: SocialBaseMode.fromName(raw['socialBaseMode'] is String
          ? raw['socialBaseMode'] as String
          : null),
      socialBaseManualCents:
          intOf('socialBaseManualCents', d.socialBaseManualCents),
      pensionBp: intOf('pensionBp', d.pensionBp, max: 10000),
      medicalBp: intOf('medicalBp', d.medicalBp, max: 10000),
      unemploymentBp: intOf('unemploymentBp', d.unemploymentBp, max: 10000),
      housingFundBp: intOf('housingFundBp', d.housingFundBp, max: 10000),
      socialBaseMinCents: intOf('socialBaseMinCents', d.socialBaseMinCents),
      socialBaseMaxCents: intOf('socialBaseMaxCents', d.socialBaseMaxCents),
      taxEnabled: boolOf('taxEnabled', d.taxEnabled),
      taxSpecialMonthlyCents:
          intOf('taxSpecialMonthlyCents', d.taxSpecialMonthlyCents),
      taxOtherMonthlyCents:
          intOf('taxOtherMonthlyCents', d.taxOtherMonthlyCents),
      taxPriorWithheldCents:
          intOf('taxPriorWithheldCents', d.taxPriorWithheldCents),
      breakMinutesPerShift:
          intOf('breakMinutesPerShift', d.breakMinutesPerShift, max: 720),
      monthAdjustments: monthAdjustmentsFromJson(raw['monthAdjust']),
      monthlyBonusOverrides:
          monthlyBonusOverridesFromJson(raw['monthlyBonusOverrides']),
      yearEndBonuses: yearEndBonusesFromJson(raw['yearEndBonuses']),
      // 旧 JSON 没这个键 → 0（未设置）；越界夹到 0..31。
      payday: intOf('payday', d.payday, min: 0, max: 31),
      // 工资通用模板字段：旧 JSON 没这些键 → 默认值（行为不变）；未知模板 id
      // 回落空串，列表字段坏值降级为空表。
      templateId: raw['templateId'] is String &&
              kSalaryTemplateIds.contains(raw['templateId'])
          ? raw['templateId'] as String
          : '',
      employmentType: SalaryEmploymentType.fromName(
          raw['employmentType'] is String ? raw['employmentType'] as String : null),
      shownItems: shownItemsFromJson(raw['shownItems']),
      customAddItems: salaryCustomItemsFromJson(raw['customAddItems']),
      customDeductItems: salaryCustomItemsFromJson(raw['customDeductItems']),
      housingBaseManualCents:
          intOf('housingBaseManualCents', d.housingBaseManualCents,
              max: 9999999999),
      housingBaseMinCents:
          intOf('housingBaseMinCents', d.housingBaseMinCents, max: 9999999999),
      housingBaseMaxCents:
          intOf('housingBaseMaxCents', d.housingBaseMaxCents, max: 9999999999),
      yearEndTaxMode: YearEndBonusTaxMode.fromName(
          raw['yearEndTaxMode'] is String ? raw['yearEndTaxMode'] as String : null),
      taxMode: SalaryIncomeTaxMode.fromName(
          raw['taxMode'] is String ? raw['taxMode'] as String : null),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SalaryConfig && _sameJson(toJson(), other.toJson());

  @override
  int get hashCode => Object.hashAll(toJson().values);

  static bool _sameJson(Map<String, Object?> a, Map<String, Object?> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }

  @override
  String toString() => 'SalaryConfig(mode=${mode.name}, basic=$basicCents)';
}
