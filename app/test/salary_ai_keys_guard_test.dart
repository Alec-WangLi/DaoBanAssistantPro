// app/test/salary_ai_keys_guard_test.dart
//
// 守门（v0.15.17 同步）：AI 填写助手支持的键必须与 `SalaryConfig` 的业务字段
// 一一对应 —— 加了配置字段却忘了让 AI「认、写、读」时这里直接红。
//   · 配置 JSON 键 → AI 键的映射双向相等（排除显式不交给 AI 的键）；
//   · 中英提示词的「可用的字段键」清单与这份键集合逐字相等；
//   · 每个键给一个合法值喂给解析器，任何一个进 ignored 都算漏了。
// 所有数字均为虚构示例，不含任何真实工资信息。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/salary_ai_assistant.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';

/// SalaryConfig.toJson() 键 → AI 提示词键。
const Map<String, String> _configToAiKey = {
  'mode': 'mode',
  'basicCents': 'basic',
  'fixedCents': 'fixed',
  'otherAllowanceCents': 'otherAllowance',
  'otherAddCents': 'otherAdd',
  'otherDeductCents': 'otherDeduct',
  'bonusCents': 'bonus',
  'nightMode': 'nightMode',
  'nightAllowanceCents': 'night',
  'hourlyRateCents': 'hourly',
  'dailyRateCents': 'daily',
  'overtimeBaseMode': 'overtimeBaseMode',
  'overtimeBaseCustomCents': 'overtimeBaseCustom',
  'overtimeWorkdayPercent': 'rateWorkday',
  'overtimeRestPercent': 'rateRest',
  'overtimeHolidayPercent': 'rateHoliday',
  'holidayTotalMode': 'holidayTotalMode',
  'dailyStandardMinutes': 'dailyStandardHours',
  'monthPaidDaysCenti': 'monthPaidDays',
  'monthlyStandardMinutes': 'monthStandardHours',
  'monthlyStandardMode': 'monthStandardMode',
  'comprehensive': 'comprehensive',
  'overtimeNextMonth': 'overtimeNextMonth',
  'annuityCents': 'annuity',
  'leaveAnnualPercent': 'leaveAnnual',
  'leavePersonalPercent': 'leavePersonal',
  'leaveSickPercent': 'leaveSick',
  'leaveOtherPercent': 'leaveOther',
  'socialEnabled': 'socialEnabled',
  'socialBaseMode': 'socialBaseMode',
  'socialBaseManualCents': 'socialBase',
  'pensionBp': 'pension',
  'medicalBp': 'medical',
  'unemploymentBp': 'unemployment',
  'housingFundBp': 'housingFund',
  'socialBaseMinCents': 'socialMin',
  'socialBaseMaxCents': 'socialMax',
  'taxEnabled': 'taxEnabled',
  'taxSpecialMonthlyCents': 'taxSpecial',
  'taxOtherMonthlyCents': 'taxOther',
  'taxPriorWithheldCents': 'taxPriorWithheld',
  'breakMinutesPerShift': 'breakMinutes',
  'monthAdjust': 'monthAdjust',
  'monthlyBonusOverrides': 'monthlyBonus',
  'yearEndBonuses': 'yearEndBonus',
  'templateId': 'templateId',
  'employmentType': 'employmentType',
  'shownItems': 'shownItems',
  'customAddItems': 'customAddItems',
  'customDeductItems': 'customDeductItems',
  'housingBaseManualCents': 'housingBase',
  'housingBaseMinCents': 'housingMin',
  'housingBaseMaxCents': 'housingMax',
  'yearEndTaxMode': 'yearEndTaxMode',
  'taxMode': 'taxMode',
};

/// 显式不交给 AI 的配置键（各有理由）。
const Set<String> _notAiKeys = {
  'version', // 不是业务字段
  'name', // 姓名不进 AI（隐私；现有用例钉着 name=某人 进 ignored）
  'payday', // 只影响桌面卡片倒计时，不是工资口径
  'dailyOvertimeBaseMode', // 日薪侧加班基数（2026-12-30），AI 助手暂不认
  'dailyOvertimeBaseCustomCents', // 同上
};

/// 每个 AI 键一个合法样例（全部虚构数字）。
const Map<String, String> _samples = {
  'mode': 'monthly',
  'basic': '1000',
  'fixed': '100',
  'otherAllowance': '100',
  'bonus': '100',
  'monthlyBonus': '2026-11:100',
  'otherAdd': '100',
  'otherDeduct': '100',
  'nightMode': 'perShift',
  'night': '10',
  'hourly': '20',
  'daily': '200',
  'overtimeBaseMode': 'basic',
  'overtimeBaseCustom': '1000',
  'rateWorkday': '150',
  'rateRest': '200',
  'rateHoliday': '300',
  'holidayTotalMode': 'true',
  'dailyStandardHours': '8',
  'monthPaidDays': '21.75',
  'monthStandardHours': '168',
  'monthStandardMode': 'statutoryWorkdays',
  'comprehensive': 'true',
  'overtimeNextMonth': 'true',
  'breakMinutes': '30',
  'leaveAnnual': '0',
  'leavePersonal': '100',
  'leaveSick': '60',
  'leaveOther': '100',
  'socialEnabled': 'true',
  'socialBaseMode': 'manual',
  'socialBase': '5000',
  'pension': '8',
  'medical': '2',
  'unemployment': '0.5',
  'housingFund': '12',
  'socialMin': '1000',
  'socialMax': '30000',
  'taxEnabled': 'true',
  'taxSpecial': '1500',
  'taxOther': '300',
  'annuity': '200',
  'taxPriorWithheld': '0',
  'monthAdjust': '2026-11:80',
  'yearEndBonus': '2026-11:1000',
  'templateId': 'standard',
  'employmentType': 'partTime',
  'shownItems': '["fixed","bonus"]',
  'customAddItems': '[{"label":"岗位工资","amount":300}]',
  'customDeductItems': '[{"label":"住宿费","amount":100}]',
  'housingBase': '3000',
  'housingMin': '1000',
  'housingMax': '30000',
  'yearEndTaxMode': 'separate',
  'taxMode': 'labor',
};

/// 从提示词里「可用的字段键」标题的**下一行**抽出键集合。
Set<String> _promptKeys(String prompt, String marker) {
  final i = prompt.indexOf(marker);
  expect(i, greaterThanOrEqualTo(0), reason: '提示词缺少「$marker」段');
  final rest = prompt.substring(i + marker.length);
  final headEnd = rest.indexOf('\n');
  expect(headEnd, greaterThanOrEqualTo(0));
  final afterHead = rest.substring(headEnd + 1);
  final nl = afterHead.indexOf('\n');
  final line = (nl < 0 ? afterHead : afterHead.substring(0, nl)).trim();
  return line
      .replaceAll(RegExp(r'[。.]+$'), '')
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toSet();
}

void main() {
  setUp(() => L10n.locale = 'zh');
  tearDown(() => L10n.locale = 'zh');

  test('AI 支持键与 SalaryConfig 业务字段一一对应（加字段必须同步 AI 助手）', () {
    final configKeys =
        SalaryConfig.fromJson(const SalaryConfig().toJson()).toJson().keys
            .toSet()
            .difference(_notAiKeys);
    expect(_configToAiKey.keys.toSet(), configKeys,
        reason: 'SalaryConfig 加了字段却没在 _configToAiKey 里给出 AI 键映射');
    final aiKeys = _configToAiKey.values.toSet();
    expect(aiKeys, hasLength(_configToAiKey.length), reason: 'AI 键不可重复');

    // 中英提示词的键清单必须与映射一致。
    expect(_promptKeys(buildSalaryAiPrompt(), '可用的字段键'), aiKeys);
    L10n.locale = 'en';
    expect(_promptKeys(buildSalaryAiPrompt(), 'Accepted field keys'), aiKeys);
    L10n.locale = 'zh';

    // 每个键的合法样例都能被解析器认出来（不能落进 ignored）。
    expect(_samples.keys.toSet(), aiKeys, reason: '新增键必须带解析样例');
    final reply = _samples.entries.map((e) => '${e.key}=${e.value}').join('\n');
    final r = parseSalaryAiReply(reply, base: const SalaryConfig());
    expect(r.ignored, isEmpty);

    // 整段 JSON 形态下的列表键 / 枚举键 / 数值键也能被识别。
    final rj = parseSalaryAiReply(
      '{"shownItems":["fixed"],"customAddItems":[{"label":"岗位工资","amount":300}],'
      '"customDeductItems":[{"label":"住宿费","amount":100}],'
      '"templateId":"standard","employmentType":"partTime",'
      '"yearEndTaxMode":"separate","taxMode":"labor",'
      '"housingBase":3000,"housingMin":1000,"housingMax":30000}',
      base: const SalaryConfig(),
    );
    expect(rj.ignored, isEmpty);
  });
}
