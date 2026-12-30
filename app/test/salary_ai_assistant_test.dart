// app/test/salary_ai_assistant_test.dart
//
// AI 填写助手（v0.15.7）：提示词覆盖所有可导入字段、解析器对提示词格式 /
// 脏格式 / JSON 回退 / 未知键 / 非法值的处理，以及「只覆盖给出的字段」。
// 所有数字都是虚构示例，不含任何真实工资信息。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/salary_ai_assistant.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_items.dart';
import 'package:shiftassistantpro/domain/salary_model.dart' show formatYuan;

void main() {
  setUp(() => L10n.locale = 'zh');
  tearDown(() => L10n.locale = 'zh');

  test('提示词：中英文都列出所有可导入的键，且注明只给字段不给用户数字', () {
    const keys = [
      'mode',
      'basic',
      'fixed',
      'otherAllowance',
      'bonus',
      'monthlyBonus',
      'otherAdd',
      'otherDeduct',
      'nightMode',
      'night',
      'hourly',
      'daily',
      'overtimeBaseMode',
      'overtimeBaseCustom',
      'rateWorkday',
      'rateRest',
      'rateHoliday',
      'holidayTotalMode',
      'dailyStandardHours',
      'monthPaidDays',
      'monthStandardHours',
      'monthStandardMode',
      'comprehensive',
      'overtimeNextMonth',
      'breakMinutes',
      'leaveAnnual',
      'leavePersonal',
      'leaveSick',
      'leaveOther',
      'socialEnabled',
      'socialBaseMode',
      'socialBase',
      'pension',
      'medical',
      'unemployment',
      'housingFund',
      'socialMin',
      'socialMax',
      'taxEnabled',
      'taxSpecial',
      'taxOther',
      'annuity',
      'taxPriorWithheld',
      'monthAdjust',
      'yearEndBonus',
      // v0.15.17 工资通用模板新键
      'templateId',
      'employmentType',
      'shownItems',
      'customAddItems',
      'customDeductItems',
      'housingBase',
      'housingMin',
      'housingMax',
      'yearEndTaxMode',
      'taxMode',
    ];
    L10n.locale = 'zh';
    final zh = buildSalaryAiPrompt();
    L10n.locale = 'en';
    final en = buildSalaryAiPrompt();
    expect(zh, isNot(equals(en)));
    for (final k in keys) {
      expect(zh, contains(k), reason: '中文提示词缺 $k');
      expect(en, contains(k), reason: '英文提示词缺 $k');
    }
    expect(zh, contains('虚构'));
    expect(en.toLowerCase(), contains('fictional'));
  });

  test('按提示词格式的干净回复：每个字段都落到配置里，预览列出改动', () {
    const base = SalaryConfig();
    const reply = '''
下面是建议的设置（数字均为虚构）：
mode=monthly
basic=5000
fixed=500
otherAllowance=300
bonus=1000
otherAdd=0
otherDeduct=0
nightMode=perShift
night=50
overtimeBaseMode=basic
rateWorkday=150
rateRest=200
rateHoliday=300
holidayTotalMode=false
dailyStandardHours=8
monthPaidDays=21.75
monthStandardHours=168
monthStandardMode=statutoryWorkdays
comprehensive=true
overtimeNextMonth=true
breakMinutes=60
leaveAnnual=0
leavePersonal=100
leaveSick=60
leaveOther=100
socialEnabled=true
socialBaseMode=manual
socialBase=5000
pension=8
medical=2
unemployment=0.5
housingFund=12
socialMin=0
socialMax=0
taxEnabled=true
taxSpecial=1500
taxOther=300
annuity=200
taxPriorWithheld=0
monthAdjust=2026-11:80
monthAdjust=2026-10:-40
''';
    final r = parseSalaryAiReply(reply, base: base);
    expect(r.ignored, isEmpty);
    final c = r.config;
    expect(c.mode, SalaryPayMode.monthly);
    expect(c.basicCents, 500000);
    expect(c.fixedCents, 50000);
    expect(c.otherAllowanceCents, 30000);
    expect(c.bonusCents, 100000);
    expect(c.otherAddCents, 0);
    expect(c.otherDeductCents, 0);
    expect(c.nightMode, NightAllowanceMode.perShift);
    expect(c.nightAllowanceCents, 5000);
    expect(c.overtimeBaseMode, OvertimeBaseMode.basic);
    expect(c.overtimeWorkdayPercent, 150);
    expect(c.overtimeRestPercent, 200);
    expect(c.overtimeHolidayPercent, 300);
    expect(c.holidayTotalMode, isFalse);
    expect(c.dailyStandardMinutes, 480);
    expect(c.monthPaidDaysCenti, 2175);
    expect(c.monthlyStandardMinutes, 168 * 60);
    expect(c.monthlyStandardMode, MonthlyStandardMode.statutoryWorkdays);
    expect(c.comprehensive, isTrue);
    expect(c.overtimeNextMonth, isTrue);
    expect(c.breakMinutesPerShift, 60);
    expect(c.leaveAnnualPercent, 0);
    expect(c.leavePersonalPercent, 100);
    expect(c.leaveSickPercent, 60);
    expect(c.leaveOtherPercent, 100);
    expect(c.socialEnabled, isTrue);
    expect(c.socialBaseMode, SocialBaseMode.manual);
    expect(c.socialBaseManualCents, 500000);
    expect(c.pensionBp, 800);
    expect(c.medicalBp, 200);
    expect(c.unemploymentBp, 50);
    expect(c.housingFundBp, 1200);
    expect(c.taxEnabled, isTrue);
    expect(c.taxSpecialMonthlyCents, 150000);
    expect(c.taxOtherMonthlyCents, 30000);
    expect(c.annuityCents, 20000);
    expect(c.monthAdjustmentFor(2026, 11), 8000);
    expect(c.monthAdjustmentFor(2026, 10), -4000);

    // 预览：基本工资一行从 ¥0 → ¥5,000；零值字段没变就不列。
    final basic =
        r.changes.firstWhere((x) => x.label == L10n.salaryBasicSalary);
    expect(basic.oldValue, formatYuan(0));
    expect(basic.newValue, formatYuan(500000));
    expect(r.changes.any((x) => x.label == L10n.salaryOtherAdd), isFalse);
    final adj = r.changes.firstWhere((x) => x.label == L10n.salaryMonthAdjustTitle);
    expect(adj.newValue, contains('2026-10'));
    expect(adj.newValue, contains('-¥40'));
    expect(adj.newValue, contains('+¥80'));
    expect(r.hasChanges, isTrue);
  });

  test('脏格式：围栏 / 列表 / 加粗 / 反引号 / 全角冒号 / 单位 / 中文枚举都能认', () {
    const reply = '''
好的，下面是可以直接粘贴的设置：

```text
- **mode**：月薪制
- `basic`：¥5,000.00
* fixed = 500元
+ otherAllowance : 300
- bonus: 1000元/月
- nightMode：按班
- night：50元/班
- overtimeBaseMode = 基本+固定
- rateWorkday = 150%
- dailyStandardHours：8小时
- monthPaidDays：21.75 天
- monthStandardMode：当月法定工作日
- comprehensive：是
- overtimeNextMonth：否
- socialEnabled = true
- socialBaseMode：手动
- socialBase：5000
- pension：8%
- medical = 2%
- unemployment = 0.5%
- housingFund：12%
- taxEnabled：打开
- taxSpecial：1500
- taxOther：300
- annuity：200
- monthAdjust：2026-11 = 80
- monthAdjust：2026-12: -40 元
```
''';
    final r = parseSalaryAiReply(reply, base: const SalaryConfig());
    expect(r.ignored, isEmpty, reason: '全部行都应认出来');
    final c = r.config;
    expect(c.mode, SalaryPayMode.monthly);
    expect(c.basicCents, 500000);
    expect(c.fixedCents, 50000);
    expect(c.otherAllowanceCents, 30000);
    expect(c.bonusCents, 100000);
    expect(c.nightMode, NightAllowanceMode.perShift);
    expect(c.nightAllowanceCents, 5000);
    expect(c.overtimeBaseMode, OvertimeBaseMode.basicPlusFixed);
    expect(c.overtimeWorkdayPercent, 150);
    expect(c.dailyStandardMinutes, 480);
    expect(c.monthPaidDaysCenti, 2175);
    expect(c.monthlyStandardMode, MonthlyStandardMode.statutoryWorkdays);
    expect(c.comprehensive, isTrue);
    expect(c.overtimeNextMonth, isFalse);
    expect(c.socialEnabled, isTrue);
    expect(c.socialBaseMode, SocialBaseMode.manual);
    expect(c.socialBaseManualCents, 500000);
    expect(c.pensionBp, 800);
    expect(c.medicalBp, 200);
    expect(c.unemploymentBp, 50);
    expect(c.housingFundBp, 1200);
    expect(c.taxEnabled, isTrue);
    expect(c.taxSpecialMonthlyCents, 150000);
    expect(c.taxOtherMonthlyCents, 30000);
    expect(c.annuityCents, 20000);
    expect(c.monthAdjustmentFor(2026, 11), 8000);
    expect(c.monthAdjustmentFor(2026, 12), -4000);
    expect(r.hasChanges, isTrue);
  });

  test('未知键与非法值进 ignored，其余有效字段照常生效，不抛异常', () {
    const reply = '''
basic=abc
fixed=500
pension=abc
rateWorkday=0
rateHoliday=5000
dailyStandardHours=100
monthPaidDays=0
monthAdjust=2026-13:80
monthAdjust=bad
mode=nope
nightMode=weird
unknownField=123
name=某人
not a key value line
overtimeNextMonth=maybe
otherAllowance=300
''';
    final r = parseSalaryAiReply(reply, base: const SalaryConfig());
    final c = r.config;
    expect(c.basicCents, 0);
    expect(c.fixedCents, 50000);
    expect(c.pensionBp, 800, reason: '非法值不改默认');
    expect(c.overtimeWorkdayPercent, 0, reason: '倍率下限 0：rateWorkday=0 合法生效');
    expect(c.overtimeHolidayPercent, 300);
    expect(c.dailyStandardMinutes, 480);
    expect(c.monthPaidDaysCenti, 2175);
    expect(c.monthAdjustments, isEmpty);
    expect(c.mode, SalaryPayMode.monthly);
    expect(c.nightMode, NightAllowanceMode.perShift);
    expect(c.name, '');
    expect(c.otherAllowanceCents, 30000);
    expect(r.ignored, contains('basic=abc'));
    expect(r.ignored, contains('pension=abc'));
    // 2026-12-30：倍率下限放开到 0 —— rateWorkday=0 现在是合法值（不再进 ignored）。
    expect(r.ignored, isNot(contains('rateworkday=0')));
    expect(c.overtimeWorkdayPercent, 0);
    expect(r.ignored, contains('rateholiday=5000'));
    expect(r.ignored, contains('monthadjust=bad'));
    expect(r.ignored, contains('mode=nope'));
    expect(r.ignored, contains('unknownfield=123'));
    expect(r.ignored, contains('name=某人'));
    expect(r.ignored, contains('overtimenextmonth=maybe'));
    expect(r.hasChanges, isTrue);
    expect(r.changes.any((x) => x.label == L10n.salaryBasicSalary), isFalse);
  });

  test('JSON 形态的回复也能解析（数字、布尔、字符串、monthAdjust 对象）', () {
    const reply = '''
{
  "mode": "monthly",
  "basic": 5000,
  "bonus": 1000,
  "nightMode": "perShift",
  "night": 50,
  "comprehensive": true,
  "overtimeNextMonth": true,
  "monthStandardMode": "statutoryWorkdays",
  "monthStandardHours": 168,
  "pension": 8,
  "unemployment": 0.5,
  "taxEnabled": true,
  "taxOther": 300,
  "annuity": 200,
  "monthAdjust": {"2026-11": 80, "2026-10": -40}
}
''';
    final r = parseSalaryAiReply(reply, base: const SalaryConfig());
    expect(r.ignored, isEmpty);
    final c = r.config;
    expect(c.basicCents, 500000);
    expect(c.bonusCents, 100000);
    expect(c.nightAllowanceCents, 5000);
    expect(c.comprehensive, isTrue);
    expect(c.overtimeNextMonth, isTrue);
    expect(c.monthlyStandardMode, MonthlyStandardMode.statutoryWorkdays);
    expect(c.monthlyStandardMinutes, 10080);
    expect(c.pensionBp, 800);
    expect(c.unemploymentBp, 50);
    expect(c.taxEnabled, isTrue);
    expect(c.taxOtherMonthlyCents, 30000);
    expect(c.annuityCents, 20000);
    expect(c.monthAdjustmentFor(2026, 11), 8000);
    expect(c.monthAdjustmentFor(2026, 10), -4000);
  });

  test('只给部分字段时其余保留原配置；和现值相同的字段不列进改动', () {
    const base = SalaryConfig(
      basicCents: 435000,
      fixedCents: 65000,
      nightAllowanceCents: 5000,
      pensionBp: 800,
      monthAdjustments: {202611: 8000},
    );
    final r = parseSalaryAiReply(
      'basic=4350\nfixed=800\npension=8\nmonthAdjust=2026-11:80\n',
      base: base,
    );
    final c = r.config;
    expect(c.basicCents, 435000);
    expect(c.fixedCents, 80000);
    expect(c.nightAllowanceCents, 5000, reason: '没提到的字段保留');
    expect(c.pensionBp, 800);
    expect(c.monthAdjustmentFor(2026, 11), 8000);
    expect(r.changes.length, 1, reason: '只有 fixed 真变了');
    expect(r.changes.single.label, L10n.salaryFixedAllowance);
    expect(r.changes.single.oldValue, formatYuan(65000));
    expect(r.changes.single.newValue, formatYuan(80000));
  });

  test('空文本 / 纯闲聊：没有改动也没有异常', () {
    for (final text in ['', '   ', '我无法根据这些信息判断，请补充工资条。']) {
      final r = parseSalaryAiReply(text, base: const SalaryConfig());
      expect(r.changes, isEmpty);
      expect(r.hasChanges, isFalse);
      expect(r.ignored, isEmpty);
      expect(r.config, const SalaryConfig());
    }
  });

  test('未设月标准口径时综合工时不改；货币单位后缀（元/小时、元/天）可识别', () {
    final r = parseSalaryAiReply(
      'mode=时薪制\nhourly=28.74元/小时\ndaily=300元/天\n',
      base: const SalaryConfig(),
    );
    expect(r.ignored, isEmpty);
    expect(r.config.mode, SalaryPayMode.hourly);
    expect(r.config.hourlyRateCents, 2874);
    expect(r.config.dailyRateCents, 30000);
    expect(r.config.monthlyStandardMode, MonthlyStandardMode.fixed);
  });

  test('v0.15.8 提示词：示例是虚构且自洽的值，并含防照抄默认值与高风险字段规则', () {
    L10n.locale = 'zh';
    final zh = buildSalaryAiPrompt();
    expect(zh, contains('monthAdjust=2026-11:40'));
    expect(zh, isNot(contains('monthAdjust=2026-11:0\n')));
    expect(zh, contains('statutoryWorkdays'));
    expect(zh, contains('comprehensive=true'));
    expect(zh, contains('overtimeBaseMode=basic'));
    expect(zh, contains('taxSpecial'));
    expect(zh, contains('不要'));
    // 提示词本身仍然不含任何用户数字：示例只有小整数 / 整百整千。
    expect(zh, contains('5000'));
    expect(zh, contains('虚构'));
    L10n.locale = 'en';
    final en = buildSalaryAiPrompt();
    expect(en, contains('monthAdjust=2026-11:40'));
    expect(en, contains('statutoryWorkdays'));
    expect(en, contains('fictional'));
  });

  test('v0.15.8 说明 / 假设段落进 notes，不再混进 ignored', () {
    const reply = '''
说明：假设每月固定有 8 个夜班，每个夜班 70 元
假设你本月没有请假
basic=5000
unknownField=1
''';
    final r = parseSalaryAiReply(reply, base: const SalaryConfig());
    expect(r.changes.single.key, 'basic');
    expect(r.notes, hasLength(2));
    expect(r.notes.first, contains('说明：假设'));
    expect(r.notes.last, contains('假设你本月没有请假'));
    expect(r.ignored, contains('unknownfield=1'));
    expect(r.ignored, hasLength(1), reason: '说明行不算无效行');
    expect(r.hasFields, isTrue);
  });

  test('v0.15.8 与现值相同的字段进 unchanged，仍可看到 AI 给出的值', () {
    const base = SalaryConfig(
      basicCents: 500000,
      comprehensive: false,
      nightAllowanceCents: 7000,
    );
    final r = parseSalaryAiReply(
      'basic=5000\ncomprehensive=false\nnight=70\n',
      base: base,
    );
    expect(r.changes, isEmpty);
    expect(r.hasChanges, isFalse);
    expect(r.unchanged, hasLength(3));
    expect(r.hasFields, isTrue, reason: '只有未变字段也算解析出了内容');
    final comp =
        r.unchanged.firstWhere((x) => x.label == L10n.salaryComprehensive);
    expect(comp.newValue, comp.oldValue);
    expect(r.applySelected(base, {'basic'}).basicCents, 500000);
  });

  test('v0.15.8 按勾选应用：没勾的保持原值；把已有值改 0 / 关的标 needsConfirm',
      () {
    const base = SalaryConfig(
      basicCents: 400000,
      fixedCents: 30000,
      nightAllowanceCents: 5000,
      socialEnabled: true,
    );
    final r = parseSalaryAiReply(
      'basic=5000\nfixed=800\nnight=0\nsocialEnabled=false\ncomprehensive=true\n',
      base: base,
    );
    final byKey = {for (final c in r.changes) c.key: c};
    expect(byKey['basic']!.needsConfirm, isFalse);
    expect(byKey['fixed']!.needsConfirm, isFalse);
    expect(byKey['night']!.needsConfirm, isTrue);
    expect(byKey['socialenabled']!.needsConfirm, isTrue);
    expect(byKey['comprehensive']!.needsConfirm, isFalse,
        reason: '关 → 开不算清空已有值');

    final picked = r.applySelected(base, {'basic', 'comprehensive'});
    expect(picked.basicCents, 500000);
    expect(picked.comprehensive, isTrue);
    expect(picked.fixedCents, 30000, reason: '没勾的 fixed 保持原值');
    expect(picked.nightAllowanceCents, 5000, reason: '没勾的 night 保持原值');
    expect(picked.socialEnabled, isTrue);
  });

  test('v0.15.8 按月补发补扣整组：可勾选应用；与原表相同则进 unchanged', () {
    const base = SalaryConfig(monthAdjustments: {202611: 8000});
    final r = parseSalaryAiReply(
      'monthAdjust=2026-11:0\nmonthAdjust=2026-12:40\n',
      base: base,
    );
    final ch = r.changes.single;
    expect(ch.key, 'monthadjust');
    expect(ch.needsConfirm, isFalse, reason: '新表非空，不是清空整组');
    expect(ch.newValue, isNot(contains('2026-11')));
    expect(ch.newValue, contains('2026-12'));
    final skipped = r.applySelected(base, <String>{});
    expect(skipped.monthAdjustments, {202611: 8000});
    final picked = r.applySelected(base, {'monthadjust'});
    expect(picked.monthAdjustmentFor(2026, 12), 4000);
    expect(picked.monthAdjustmentFor(2026, 11), 0);

    final cleared = parseSalaryAiReply(
      'monthAdjust=2026-11:0\n',
      base: base,
    );
    expect(cleared.changes.single.needsConfirm, isTrue);

    final same = parseSalaryAiReply(
      'monthAdjust=2026-11:80\n',
      base: base,
    );
    expect(same.changes, isEmpty);
    expect(same.unchanged.single.key, 'monthadjust');
  });

  test('v0.15.9 提示词：新增 monthlyBonus / yearEndBonus 键、规则与虚构示例行', () {
    for (final locale in ['zh', 'en']) {
      L10n.locale = locale;
      final p = buildSalaryAiPrompt();
      expect(p, contains('monthlyBonus'));
      expect(p, contains('yearEndBonus'));
      expect(p, contains('monthlyBonus=2026-11:800'));
      expect(p, contains('YYYY-MM'));
      // 旧示例仍在，没有把既有内容删掉。
      expect(p, contains('monthAdjust=2026-11:40'));
    }
    L10n.locale = 'zh';
    final zh = buildSalaryAiPrompt();
    expect(zh, contains('只覆盖该月'));
    expect(zh, contains('0 是有效的覆盖值'));
    expect(zh, contains('年终奖'));
    expect(zh, contains('十三薪'));
    expect(zh, isNot(contains('monthlyBonus=2026-11:0')));
    L10n.locale = 'en';
    final en = buildSalaryAiPrompt();
    expect(en, contains('overrides that month only'));
    expect(en, contains('0 is a valid override'));
    expect(en, contains('13th-month bonus'));
    expect(en.toLowerCase(), contains('fictional'));
  });

  test('v0.15.9 monthlyBonus / yearEndBonus：多行解析、0 覆盖有效、与原表合并', () {
    const base = SalaryConfig(
      bonusCents: 100000,
      monthlyBonusOverrides: {202610: 90000},
      yearEndBonuses: {202401: 200000},
    );
    const reply = '''
monthlyBonus=2026-11:800
monthlyBonus=2026-12:0
yearEndBonus=2026-12:5000
yearEndBonus=2026-11 = 3000元
yearEndBonus=2024-01:0
''';
    final r = parseSalaryAiReply(reply, base: base);
    expect(r.ignored, isEmpty);
    final c = r.config;
    expect(c.monthlyBonusOverrides, {202610: 90000, 202611: 80000, 202612: 0});
    expect(c.yearEndBonuses, {202612: 500000, 202611: 300000});
    final mb = r.changes.firstWhere((x) => x.key == 'monthlybonus');
    expect(mb.label, L10n.salaryMonthlyBonusTitle);
    expect(mb.newValue, contains('2026-11'));
    expect(mb.newValue, contains('¥800'));
    expect(mb.newValue, contains('¥0'));
    expect(mb.needsConfirm, isTrue, reason: '12 月把默认奖金 1000 改成 0');
    final ye = r.changes.firstWhere((x) => x.key == 'yearendbonus');
    expect(ye.label, L10n.salaryYearEndBonusTitle);
    expect(ye.newValue, contains('¥5,000'));
    expect(ye.newValue, contains('¥3,000'));
    expect(ye.newValue, isNot(contains('2024-01')));
    expect(ye.needsConfirm, isTrue, reason: '把已有的 2024-01 年终奖清零');

    // 只勾选 monthlybonus：年终奖保持原样。
    final picked = r.applySelected(base, {'monthlybonus'});
    expect(picked.monthlyBonusOverrides[202611], 80000);
    expect(picked.monthlyBonusOverrides[202612], 0);
    expect(picked.yearEndBonuses, {202401: 200000});
    final both = r.applySelected(base, {'monthlybonus', 'yearendbonus'});
    expect(both.yearEndBonuses, {202612: 500000, 202611: 300000});
    expect(both.monthlyBonusOverrides, {202610: 90000, 202611: 80000, 202612: 0});
  });

  test('v0.15.9 monthlyBonus / yearEndBonus：相同进 unchanged、非法值进 ignored', () {
    const base = SalaryConfig(
      bonusCents: 100000,
      monthlyBonusOverrides: {202611: 80000},
      yearEndBonuses: {202612: 500000},
    );
    final same = parseSalaryAiReply(
      'monthlyBonus=2026-11:800\nyearEndBonus=2026-12:5000\n',
      base: base,
    );
    expect(same.changes, isEmpty);
    expect(same.unchanged.map((c) => c.key),
        containsAll(['monthlybonus', 'yearendbonus']));

    final bad = parseSalaryAiReply(
      'monthlyBonus=2026-11:-5\nmonthlyBonus=bad\nmonthlyBonus=2026-13:100\nyearEndBonus=2026-12:-1\nyearEndBonus=oops\n',
      base: base,
    );
    expect(bad.changes, isEmpty);
    expect(bad.ignored, hasLength(5));
    expect(bad.config, base);

    // 把已有非零生效奖金 / 年终奖改成 0 才 needsConfirm；原本就是 0 的不提醒。
    const zeroBase = SalaryConfig(
      bonusCents: 0,
      monthlyBonusOverrides: {202611: 0, 202612: 80000},
    );
    final clear = parseSalaryAiReply(
      'monthlyBonus=2026-11:0\nmonthlyBonus=2026-12:0\n',
      base: zeroBase,
    );
    final ch = clear.changes.single;
    expect(ch.key, 'monthlybonus');
    expect(ch.needsConfirm, isTrue);
    final clearOnlyZero = parseSalaryAiReply(
      'monthlyBonus=2026-11:0\n',
      base: zeroBase,
    );
    expect(clearOnlyZero.changes, isEmpty);

    final clearYearEnd = parseSalaryAiReply(
      'yearEndBonus=2026-12:0\n',
      base: base,
    );
    expect(clearYearEnd.changes.single.needsConfirm, isTrue);
    expect(clearYearEnd.config.yearEndBonuses, isEmpty);
  });

  test('v0.15.9 JSON 形态：monthlyBonus / yearEndBonus 对象与数组都能解析', () {
    const reply = '''
{
  "basic": 5000,
  "monthlyBonus": {"2026-11": 800, "2026-12": 0},
  "yearEndBonus": ["2026-12:5000"]
}
''';
    final r = parseSalaryAiReply(reply, base: const SalaryConfig());
    expect(r.ignored, isEmpty);
    expect(r.config.monthlyBonusOverrides, {202611: 80000, 202612: 0});
    expect(r.config.yearEndBonuses, {202612: 500000});
  });

  test('v0.15.17 新键：templateId / employmentType / housingBase* / 个税口径都能解析', () {
    const base = SalaryConfig(
      basicCents: 500000,
      fixedCents: 30000,
      mode: SalaryPayMode.monthly,
    );
    const reply = '''
templateId=standard
employmentType=partTime
housingBase=3500
housingMin=2000
housingMax=30000
yearEndTaxMode=separate
taxMode=labor
''';
    final r = parseSalaryAiReply(reply, base: base);
    expect(r.ignored, isEmpty);
    final c = r.config;
    expect(c.templateId, 'standard');
    expect(c.employmentType, SalaryEmploymentType.partTime);
    expect(c.housingBaseManualCents, 350000);
    expect(c.housingBaseMinCents, 200000);
    expect(c.housingBaseMaxCents, 3000000);
    expect(c.yearEndTaxMode, YearEndBonusTaxMode.separate);
    expect(c.taxMode, SalaryIncomeTaxMode.labor);
    // 只给 templateId 时只设模板标记，不按模板默认值覆盖已有金额与其他字段。
    expect(c.basicCents, 500000);
    expect(c.fixedCents, 30000);
    expect(c.mode, SalaryPayMode.monthly);
    expect(c.shownItems, isEmpty, reason: '不套用模板默认勾项');
    expect(c.socialEnabled, isFalse);
    expect(c.taxEnabled, isFalse);
    expect(
      r.changes.map((x) => x.key),
      containsAll([
        'templateid',
        'employmenttype',
        'housingbase',
        'housingmin',
        'housingmax',
        'yearendtaxmode',
        'taxmode',
      ]),
    );
    final tpl = r.changes.firstWhere((x) => x.key == 'templateid');
    expect(tpl.label, L10n.salaryTemplateLabel);
    expect(tpl.oldValue, L10n.salaryAiTemplateNone);
    expect(tpl.newValue, L10n.salaryTemplateName('standard'));
  });

  test('v0.15.17 新键：中文枚举值也能认；非法值进 ignored', () {
    final zh = parseSalaryAiReply(
      'templateId=工厂计时\nemploymentType=劳务派遣\n'
      'yearEndTaxMode=单独计税\ntaxMode=劳务报酬\n',
      base: const SalaryConfig(),
    );
    expect(zh.ignored, isEmpty);
    expect(zh.config.templateId, 'timed');
    expect(zh.config.employmentType, SalaryEmploymentType.dispatch);
    expect(zh.config.yearEndTaxMode, YearEndBonusTaxMode.separate);
    expect(zh.config.taxMode, SalaryIncomeTaxMode.labor);

    final bad = parseSalaryAiReply(
      'templateId=unknown\nemploymentType=weird\nhousingBase=-1\n'
      'yearEndTaxMode=maybe\ntaxMode=nope\n',
      base: const SalaryConfig(),
    );
    expect(bad.changes, isEmpty);
    expect(bad.ignored, hasLength(5));
    expect(bad.config, const SalaryConfig());
  });

  test('v0.15.17 新键：templateId 混合短语「综合工时（按计时算）」判综合工时而非计时',
      () {
    final r = parseSalaryAiReply(
      'templateId=综合工时（按计时算）\n',
      base: const SalaryConfig(),
    );
    expect(r.ignored, isEmpty);
    expect(r.config.templateId, 'comprehensive');
  });

  test('v0.15.17 列表键：key=value 行里的 JSON 数组 / 逗号分隔都能展开', () {
    const base = SalaryConfig(basicCents: 500000);
    const reply = '''
shownItems=["bonus","fixed","night"]
customAddItems=[{"label":"岗位工资","amount":300},{"label":"全勤奖","amount":100}]
customDeductItems=[{"label":"住宿费","amountCents":15000}]
''';
    final r = parseSalaryAiReply(reply, base: base);
    expect(r.ignored, isEmpty);
    final c = r.config;
    expect(c.shownItems, ['fixed', 'bonus', 'night'],
        reason: '按 kSalaryItemIds 规范化顺序');
    expect(c.customAddItems, hasLength(2));
    expect(c.customAddItems[0].label, '岗位工资');
    expect(c.customAddItems[0].amountCents, 30000);
    expect(c.customAddItems[1].label, '全勤奖');
    expect(c.customAddItems[1].amountCents, 10000);
    expect(c.customDeductItems.single.label, '住宿费');
    expect(c.customDeductItems.single.amountCents, 15000);
    final keys = r.changes.map((x) => x.key).toList();
    expect(keys, containsAll(['shownitems', 'customadditems', 'customdeductitems']));
    expect(r.changes.firstWhere((x) => x.key == 'customadditems').newValue,
        contains('岗位工资'));

    // 只勾选自定义加项：其余列表保持 base。
    final picked = r.applySelected(base, {'customadditems'});
    expect(picked.customAddItems, hasLength(2));
    expect(picked.shownItems, isEmpty);
    expect(picked.customDeductItems, isEmpty);

    // 逗号 / 顿号分隔的 shownItems 也认。
    final plain = parseSalaryAiReply('shownItems=fixed, bonus、monthAdjust\n',
        base: base);
    expect(plain.ignored, isEmpty);
    expect(plain.config.shownItems, ['fixed', 'bonus', 'monthAdjust']);
  });

  test('v0.15.17 列表键：整段 JSON 回复里的数组形态也能解析', () {
    const reply = '''
{
  "templateId": "timed",
  "employmentType": "gig",
  "shownItems": ["tax", "social"],
  "customAddItems": [{"label": "岗位工资", "amount": 300}],
  "customDeductItems": [{"label": "住宿费", "amount": 100}],
  "housingBase": 3000,
  "housingMin": 1000,
  "housingMax": 30000,
  "yearEndTaxMode": "separate",
  "taxMode": "labor"
}
''';
    final r = parseSalaryAiReply(reply, base: const SalaryConfig());
    expect(r.ignored, isEmpty);
    final c = r.config;
    expect(c.templateId, 'timed');
    expect(c.employmentType, SalaryEmploymentType.gig);
    expect(c.shownItems, ['social', 'tax']);
    expect(c.customAddItems.single.amountCents, 30000);
    expect(c.customDeductItems.single.amountCents, 10000);
    expect(c.housingBaseManualCents, 300000);
    expect(c.housingBaseMinCents, 100000);
    expect(c.housingBaseMaxCents, 3000000);
    expect(c.yearEndTaxMode, YearEndBonusTaxMode.separate);
    expect(c.taxMode, SalaryIncomeTaxMode.labor);
  });

  test('v0.15.17 列表键：非法结构 / 未知勾项 / 非正金额进 ignored，其余照常', () {
    const base = SalaryConfig(fixedCents: 30000);
    const reply = '''
shownItems=["fixed","nope"]
shownItems=garbage
customAddItems=[{"label":"岗位工资","amount":0}]
customAddItems=notjson
customDeductItems=[{"amount":100}]
basic=5000
''';
    final r = parseSalaryAiReply(reply, base: base);
    expect(r.config.basicCents, 500000);
    expect(r.config.shownItems, isEmpty);
    expect(r.config.customAddItems, isEmpty);
    expect(r.config.customDeductItems, isEmpty);
    expect(r.ignored, hasLength(5));
    expect(r.changes.single.key, 'basic');
  });

  test('v0.15.17 列表键与枚举：相同进 unchanged；清空自定义项标 needsConfirm', () {
    const base = SalaryConfig(
      templateId: 'standard',
      employmentType: SalaryEmploymentType.partTime,
      yearEndTaxMode: YearEndBonusTaxMode.separate,
      taxMode: SalaryIncomeTaxMode.labor,
      shownItems: ['fixed'],
      customAddItems: [
        SalaryCustomItem(id: 'a', label: '岗位工资', amountCents: 30000),
      ],
    );
    final r = parseSalaryAiReply(
      'templateId=standard\nemploymentType=partTime\n'
      'yearEndTaxMode=separate\ntaxMode=labor\n'
      'shownItems=["fixed"]\ncustomAddItems=[]\n',
      base: base,
    );
    expect(r.changes.single.key, 'customadditems');
    expect(r.changes.single.needsConfirm, isTrue, reason: '清空已有自定义加项');
    expect(r.unchanged.map((x) => x.key), containsAll([
      'templateid',
      'employmenttype',
      'yearendtaxmode',
      'taxmode',
      'shownitems',
    ]));
    expect(r.applySelected(base, <String>{}).customAddItems, base.customAddItems);
    expect(r.applySelected(base, {'customadditems'}).customAddItems, isEmpty);
  });

  test('v0.15.17 提示词：中英都说明新键与新口径（公积金分基数 / 年终奖单独计税 / 劳务报酬）', () {
    L10n.locale = 'zh';
    final zh = buildSalaryAiPrompt();
    expect(zh, contains('customAddItems=[{"label"'));
    expect(zh, contains('housingBase'));
    expect(zh, contains('单独计税'));
    expect(zh, contains('劳务报酬'));
    expect(zh, isNot(contains('公积金常按同一基数')));
    L10n.locale = 'en';
    final en = buildSalaryAiPrompt();
    expect(en, contains('customAddItems=[{"label"'));
    expect(en, contains('housingBase'));
    expect(en, contains('separate'));
    expect(en, contains('labor remuneration'));
  });
}
