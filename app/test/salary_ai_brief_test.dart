// app/test/salary_ai_brief_test.dart
//
// 「我的工资资料」模板（v0.15.9）：空项省略、空分组不出标题、中英双语、
// 多行原文保留、虚构示例格式。所有数字都是虚构示例，不含任何真实工资信息。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/salary_ai_brief.dart';
import 'package:shiftassistantpro/domain/salary_config.dart'
    show MonthlyStandardMode, SalaryEmploymentType, SalaryIncomeTaxMode,
        YearEndBonusTaxMode;

void main() {
  setUp(() => L10n.locale = 'zh');
  tearDown(() => L10n.locale = 'zh');

  test('空资料 / 只有月份：不输出任何分组', () {
    expect(buildSalaryAiBriefText(const SalaryAiBrief()), '');
    expect(buildSalaryAiBriefText(const SalaryAiBrief(year: 2026, month: 11)),
        '');
    expect(const SalaryAiBrief().isEmpty, isTrue);
    expect(const SalaryAiBrief(year: 2026, month: 11).isEmpty, isTrue);
  });

  test('完整资料（中文）：按固定格式输出三组', () {
    const b = SalaryAiBrief(
      year: 2026,
      month: 11,
      grossYuan: 9800,
      netYuan: 8200.5,
      incomeTaxYuan: 85.25,
      payslipItems: '岗位工资 5000\n奖金 800\n夜班津贴 400',
      taxAppIncomeYuan: 9800,
      specialDeductionMonthlyYuan: 1500,
      taxOtherDeductionItems: '年金 200\n公务交通 200',
      priorWithheldTaxYuan: 900,
      shiftPattern: '白夜休休',
      shiftHours: 12,
      breakMinutesPerShift: 60,
      workShifts: 15,
      nightShifts: 7,
      overtimeNextMonth: true,
      comprehensive: true,
      monthlyStandardMode: MonthlyStandardMode.statutoryWorkdays,
      overtimeBase: SalaryBriefOvertimeBase.basic,
      bonusPattern: SalaryBriefBonusPattern.variableMonthly,
      socialBaseYuan: 5000,
      housingFundBaseYuan: 5000,
      otherNotes: '法定节假日照常上班\n加班费按季度结算',
    );
    final text = buildSalaryAiBriefText(b);
    expect(text, '''
【工资条 · 2026年11月】
应发小计：9800 元
实发：8200.5 元
个人所得税：85.25 元
工资条项目：
岗位工资 5000
奖金 800
夜班津贴 400

【个税 App · 2026年11月】
本期收入：9800 元
专项附加扣除：1500 元/月
本期其他扣除明细：
年金 200
公务交通 200
本年此前已预扣个税：900 元

【排班与口径】
排班方式：白夜休休
每班时长：12 小时；每班扣休息：60 分钟
本月：上班 15 个班，其中夜班 7 个
加班费归属：上月排班
工时制度：综合计算工时；月标准口径：当月法定工作日 × 日标准工时
加班基数：基本工资
奖金发放：每月浮动
社保缴费基数：5000 元；公积金缴费基数：5000 元
其他说明：
法定节假日照常上班
加班费按季度结算''');
  });

  test('英文：标签与数值文案走英文，不含中文分组标题', () {
    L10n.locale = 'en';
    const b = SalaryAiBrief(
      year: 2026,
      month: 11,
      grossYuan: 9800,
      shiftPattern: 'day-night-rest-rest',
      shiftHours: 8,
      breakMinutesPerShift: 0,
      workShifts: 20,
      overtimeNextMonth: false,
      comprehensive: false,
      overtimeBase: SalaryBriefOvertimeBase.custom,
      overtimeBaseCustomYuan: 5000,
      bonusPattern: SalaryBriefBonusPattern.fixedMonthly,
      socialBaseYuan: 5000,
    );
    final text = buildSalaryAiBriefText(b);
    expect(text, contains('[Payslip · 2026-11]'));
    expect(text, contains('Gross subtotal: CNY 9800'));
    expect(text, contains('[Schedule & conventions]'));
    expect(text, contains('Shift pattern: day-night-rest-rest'));
    expect(text, contains('Hours per shift: 8 h; Break per shift: 0 min'));
    expect(text, contains('This month: 20 shifts worked'));
    expect(text, contains('Overtime paid from: this month\'s schedule'));
    expect(text, contains('Working-hour system: Standard hours'));
    expect(text, contains('Overtime base: custom amount (CNY 5000)'));
    expect(text, contains('Bonus pattern: Fixed every month'));
    expect(text, contains('Social insurance base: CNY 5000'));
    expect(text, isNot(contains('【')));
    expect(text, isNot(contains('元')));
    expect(text, isNot(contains('工时制度')));
  });

  test('留空项省略：每行只输出填了的字段；空分组不出标题', () {
    const onlyPayslip = SalaryAiBrief(grossYuan: 5000);
    final p = buildSalaryAiBriefText(onlyPayslip);
    expect(p, '【工资条】\n应发小计：5000 元');
    expect(p, isNot(contains('个税 App')));
    expect(p, isNot(contains('排班与口径')));

    const onlyTax = SalaryAiBrief(specialDeductionMonthlyYuan: 0);
    expect(buildSalaryAiBriefText(onlyTax), '【个税 App】\n专项附加扣除：0 元/月',
        reason: '0 是填了的值（没有专项附加扣除），不是留空');

    const onlyNight = SalaryAiBrief(nightShifts: 6);
    expect(buildSalaryAiBriefText(onlyNight),
        '【排班与口径】\n本月：其中夜班 6 个');

    const onlyWork = SalaryAiBrief(workShifts: 21);
    expect(buildSalaryAiBriefText(onlyWork), '【排班与口径】\n本月：上班 21 个班');

    const onlyStandard = SalaryAiBrief(
      comprehensive: true,
      monthlyStandardMode: MonthlyStandardMode.fixed,
      monthlyStandardHours: 168,
      overtimeBase: SalaryBriefOvertimeBase.unsure,
    );
    final s = buildSalaryAiBriefText(onlyStandard);
    expect(s, contains('工时制度：综合计算工时；月标准口径：固定小时数（168 小时）'));
    expect(s, contains('加班基数：不确定（让 AI 按加班费反推）'));
    expect(s, isNot(contains('排班方式')));
    expect(s, isNot(contains('奖金发放')));

    // 综合工时但没选月标准口径：只出工时制度。
    const stdOnly = SalaryAiBrief(comprehensive: false);
    expect(buildSalaryAiBriefText(stdOnly),
        '【排班与口径】\n工时制度：标准工时');

    // 每班休息单独填也能出。
    const breakOnly = SalaryAiBrief(breakMinutesPerShift: 30);
    expect(buildSalaryAiBriefText(breakOnly),
        '【排班与口径】\n每班扣休息：30 分钟');

    // 只有公积金基数。
    const housingOnly = SalaryAiBrief(housingFundBaseYuan: 3000);
    expect(buildSalaryAiBriefText(housingOnly),
        '【排班与口径】\n公积金缴费基数：3000 元');
  });

  test('多行原文：统一换行、去掉首尾空行与行尾空白，保留中间内容', () {
    const b = SalaryAiBrief(
      payslipItems: '\r\n  岗位工资 5000  \r\n\r\n奖金 800\r\n\r\n',
    );
    final text = buildSalaryAiBriefText(b);
    expect(text, '【工资条】\n工资条项目：\n  岗位工资 5000\n\n奖金 800');
  });

  test('资料填了但只有空白文本不算内容', () {
    const b = SalaryAiBrief(payslipItems: '   \n  ', otherNotes: '\n');
    expect(buildSalaryAiBriefText(b), '');
    expect(b.isEmpty, isTrue);
  });

  test('v0.15.17 口径字段：模板 / 用工性质 / 个税口径 / 年终奖计税按填写输出（中英）',
      () {
    const b = SalaryAiBrief(
      templateId: 'timed',
      employmentType: SalaryEmploymentType.dispatch,
      taxMode: SalaryIncomeTaxMode.labor,
      yearEndTaxMode: YearEndBonusTaxMode.separate,
    );
    final zh = buildSalaryAiBriefText(b);
    expect(zh, contains('模板：工厂计时'));
    expect(zh, contains('用工性质：劳务派遣'));
    expect(zh, contains('个税口径：劳务报酬（预扣）'));
    expect(zh, contains('年终奖计税：单独计税'));
    expect(const SalaryAiBrief(templateId: '').isEmpty, isTrue,
        reason: '空模板串不算填了内容');

    L10n.locale = 'en';
    final en = buildSalaryAiBriefText(b);
    expect(en, contains('Template: Factory hourly'));
    expect(en, contains('Employment type: Dispatch'));
    expect(en, contains('Income tax method: Labor remuneration'));
    expect(en, contains('Year-end bonus tax: Separate'));
    expect(en, isNot(contains('模板')));
    L10n.locale = 'zh';
  });

  test('复制给 AI 的完整内容：有资料时提示词 + 分隔线 + 资料，无资料时只有提示词', () {
    expect(buildSalaryAiBundleText(null), L10n.salaryAiPrompt);
    expect(buildSalaryAiBundleText(const SalaryAiBrief(year: 2026, month: 9)),
        L10n.salaryAiPrompt, reason: '空资料不附分隔线');
    const b = SalaryAiBrief(year: 2026, month: 9, grossYuan: 5000);
    final bundle = buildSalaryAiBundleText(b);
    expect(bundle,
        '${L10n.salaryAiPrompt}${L10n.salaryAiBundleDivider}${buildSalaryAiBriefText(b)}');
    expect(bundle, contains('\n\n---\n以下是我的工资信息：\n'));
    expect(bundle, endsWith('【工资条 · 2026年9月】\n应发小计：5000 元'));
    L10n.locale = 'en';
    final en = buildSalaryAiBundleText(b);
    expect(en, contains('Here is my pay information:'));
    expect(en, isNot(contains('以下是我的工资信息')));
    L10n.locale = 'zh';
  });
}
