// app/lib/domain/salary_templates.dart
//
// 工资通用模板的预设（批次 1 Task 1.2）：4 套模板只改「结构性默认」
// （计薪方式 / 工时制 / 社保个税开关与口径 / 默认勾项），**不改任何金额字段**，
// 也保留姓名、发薪日、三张按月表与自定义加减项 —— 用户填过的钱不能因为换模板丢。
//
// 模板依据与口径见 docs/superpowers/specs/2026-12-24-salary-template-generalization-design.md
// §6；倒班 ≠ 综合工时：只有 comprehensive 模板开综合工时，且须用户确认单位获批。

import 'salary_config.dart';
import 'salary_items.dart';

/// 把 [base] 套用模板 [templateId] 的结构性默认；未知 id 原样返回。
///
/// 每次都会把模板表里列出的字段显式设到位，保证从一套模板切到另一套时
/// 综合工时 / 个税口径 / 用工性质 / 节假日口径都能复位。
SalaryConfig applySalaryTemplate(
  SalaryConfig base,
  String templateId, {
  SalaryEmploymentType employment = SalaryEmploymentType.none,
}) {
  if (!kSalaryTemplateIds.contains(templateId)) return base;
  switch (templateId) {
    case 'standard':
      return base.copyWith(
        templateId: 'standard',
        mode: SalaryPayMode.monthly,
        employmentType: SalaryEmploymentType.none,
        comprehensive: false,
        monthlyStandardMode: MonthlyStandardMode.fixed,
        overtimeBaseMode: OvertimeBaseMode.basic,
        holidayTotalMode: false,
        socialEnabled: true,
        socialBaseMode: SocialBaseMode.manual,
        taxEnabled: true,
        taxMode: SalaryIncomeTaxMode.wage,
        yearEndTaxMode: YearEndBonusTaxMode.combined,
        shownItems: defaultShownItemsFor('standard'),
      );
    case 'timed':
      // 未传 / 非法用工性质按非全日制处理（向导默认第一项）。
      final emp = employment == SalaryEmploymentType.none
          ? SalaryEmploymentType.partTime
          : employment;
      return base.copyWith(
        templateId: 'timed',
        mode: SalaryPayMode.hourly,
        employmentType: emp,
        comprehensive: false,
        monthlyStandardMode: MonthlyStandardMode.fixed,
        overtimeBaseMode: OvertimeBaseMode.basic,
        holidayTotalMode: false,
        socialEnabled: emp == SalaryEmploymentType.dispatch,
        socialBaseMode: SocialBaseMode.manual,
        taxEnabled: true,
        taxMode: emp == SalaryEmploymentType.gig
            ? SalaryIncomeTaxMode.labor
            : SalaryIncomeTaxMode.wage,
        yearEndTaxMode: YearEndBonusTaxMode.combined,
        shownItems: defaultShownItemsFor('timed', employment: emp),
      );
    case 'comprehensive':
      return base.copyWith(
        templateId: 'comprehensive',
        mode: SalaryPayMode.monthly,
        employmentType: SalaryEmploymentType.none,
        comprehensive: true,
        monthlyStandardMode: MonthlyStandardMode.statutoryWorkdays,
        overtimeBaseMode: OvertimeBaseMode.basic,
        holidayTotalMode: false,
        socialEnabled: true,
        socialBaseMode: SocialBaseMode.manual,
        taxEnabled: true,
        taxMode: SalaryIncomeTaxMode.wage,
        yearEndTaxMode: YearEndBonusTaxMode.combined,
        shownItems: defaultShownItemsFor('comprehensive'),
      );
    case 'performance':
      return base.copyWith(
        templateId: 'performance',
        mode: SalaryPayMode.monthly,
        employmentType: SalaryEmploymentType.none,
        comprehensive: false,
        monthlyStandardMode: MonthlyStandardMode.fixed,
        overtimeBaseMode: OvertimeBaseMode.basic,
        holidayTotalMode: false,
        socialEnabled: true,
        socialBaseMode: SocialBaseMode.manual,
        taxEnabled: true,
        taxMode: SalaryIncomeTaxMode.wage,
        yearEndTaxMode: YearEndBonusTaxMode.combined,
        shownItems: defaultShownItemsFor('performance'),
      );
  }
  // kSalaryTemplateIds 与上面的分支一一对应，走不到这里。
  return base;
}

/// 模板默认的「对照工资条勾项」；合法值全部在 [kSalaryItemIds] 内。
List<String> defaultShownItemsFor(
  String templateId, {
  SalaryEmploymentType employment = SalaryEmploymentType.none,
}) {
  switch (templateId) {
    // 返回可增长副本：批次 2 UI 可能就地 add / remove，不能给 const 列表。
    case 'standard':
      return List<String>.of(const [
        'fixed', 'bonus', 'allowance', 'night', 'overtime', 'leave', 'social',
        'tax',
      ]);
    case 'timed':
      // 非全日制 / 平台零工多不缴社保；劳务派遣由派遣单位缴五险一金。
      return employment == SalaryEmploymentType.dispatch
          ? List<String>.of(const [
              'night', 'tax', 'customAdd', 'customDeduct', 'monthAdjust',
              'social',
            ])
          : List<String>.of(const [
              'night', 'tax', 'customAdd', 'customDeduct', 'monthAdjust',
            ]);
    case 'comprehensive':
      return List<String>.of(const [
        'fixed', 'bonus', 'night', 'overtime', 'hours', 'leave', 'social',
        'tax',
      ]);
    case 'performance':
      return List<String>.of(const [
        'fixed', 'bonus', 'night', 'overtime', 'leave', 'social', 'tax',
        'customAdd',
      ]);
    default:
      return <String>[];
  }
}
