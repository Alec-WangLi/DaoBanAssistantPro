// app/test/salary_config_test.dart
//
// 工资配置模型：默认值、copyWith、JSON 往返、容错解析（脏值 / 缺字段 / 越界）、
// 小时工资折算与「是否填过」判据。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';

void main() {
  test('默认值：月薪制、国标倍率 150/200/300、另付、21.75 天、8 小时、社保个税关', () {
    const c = SalaryConfig();
    expect(c.mode, SalaryPayMode.monthly);
    expect(c.basicCents, 0);
    expect(c.overtimeWorkdayPercent, 150);
    expect(c.overtimeRestPercent, 200);
    expect(c.overtimeHolidayPercent, 300);
    expect(c.holidayTotalMode, isFalse);
    expect(c.monthPaidDaysCenti, 2175);
    expect(c.dailyStandardMinutes, 480);
    expect(c.monthlyStandardMinutes, 9920);
    expect(c.comprehensive, isFalse);
    expect(c.leaveAnnualPercent, 0);
    expect(c.leavePersonalPercent, 100);
    expect(c.leaveSickPercent, 100);
    expect(c.leaveOtherPercent, 100);
    expect(c.socialEnabled, isFalse);
    expect(c.pensionBp, 800);
    expect(c.medicalBp, 200);
    expect(c.unemploymentBp, 50);
    expect(c.housingFundBp, 1200);
    expect(c.taxEnabled, isFalse);
    expect(c.breakMinutesPerShift, 0);
    expect(c.isConfigured, isFalse);
    expect(c.overtimeBaseCents(), 0);
  });

  test('加班基数三种口径；时薪的显式值与兜底折算', () {
    const base = SalaryConfig(basicCents: 435000, fixedCents: 65000);
    expect(base.overtimeBaseCents(), 435000, reason: '默认只算基本工资');
    expect(base.copyWith(overtimeBaseMode: OvertimeBaseMode.basicPlusFixed)
        .overtimeBaseCents(), 500000);
    expect(
        base
            .copyWith(
                overtimeBaseMode: OvertimeBaseMode.custom,
                overtimeBaseCustomCents: 300000)
            .overtimeBaseCents(),
        300000);

    // 时薪制：填了 hourlyRateCents 直接用它。
    expect(
        base
            .copyWith(mode: SalaryPayMode.hourly, hourlyRateCents: 2800)
            .effectiveHourlyCents(),
        2800);
    // 没填就按加班基数折算：4350 ÷ 21.75 ÷ 8 = 25 元。
    expect(
        base
            .copyWith(mode: SalaryPayMode.hourly)
            .effectiveHourlyCents(),
        2500);
    // 月薪制即使填了 hourlyRateCents 也按基数折算（字段只服务时薪制）。
    expect(base.copyWith(hourlyRateCents: 2800).effectiveHourlyCents(), 2500);
  });

  test('isConfigured 按计薪方式判定', () {
    expect(const SalaryConfig(basicCents: 1).isConfigured, isTrue);
    expect(const SalaryConfig(mode: SalaryPayMode.hourly).isConfigured, isFalse);
    expect(
        const SalaryConfig(mode: SalaryPayMode.hourly, hourlyRateCents: 100)
            .isConfigured,
        isTrue);
    expect(const SalaryConfig(mode: SalaryPayMode.daily).isConfigured, isFalse);
    expect(
        const SalaryConfig(mode: SalaryPayMode.daily, dailyRateCents: 100)
            .isConfigured,
        isTrue);
    expect(const SalaryConfig(mode: SalaryPayMode.piece).isConfigured, isTrue);
  });

  test('copyWith 只改指定字段；JSON 往返相等', () {
    const c = SalaryConfig(
      mode: SalaryPayMode.hourly,
      name: '张三',
      basicCents: 435000,
      fixedCents: 65000,
      otherAllowanceCents: 20000,
      otherAddCents: 10000,
      otherDeductCents: 5000,
      nightMode: NightAllowanceMode.perHour,
      nightAllowanceCents: 500,
      hourlyRateCents: 2800,
      dailyRateCents: 30000,
      overtimeBaseMode: OvertimeBaseMode.basicPlusFixed,
      overtimeBaseCustomCents: 500000,
      overtimeWorkdayPercent: 150,
      overtimeRestPercent: 200,
      overtimeHolidayPercent: 300,
      holidayTotalMode: true,
      dailyStandardMinutes: 450,
      monthPaidDaysCenti: 2200,
      monthlyStandardMinutes: 10000,
      comprehensive: true,
      leaveAnnualPercent: 0,
      leavePersonalPercent: 100,
      leaveSickPercent: 60,
      leaveOtherPercent: 100,
      socialEnabled: true,
      socialBaseMode: SocialBaseMode.manual,
      socialBaseManualCents: 600000,
      pensionBp: 800,
      medicalBp: 200,
      unemploymentBp: 50,
      housingFundBp: 1000,
      socialBaseMinCents: 400000,
      socialBaseMaxCents: 900000,
      taxEnabled: true,
      taxSpecialMonthlyCents: 150000,
      taxPriorWithheldCents: 20000,
      breakMinutesPerShift: 60,
    );
    final back = SalaryConfig.fromJson(c.toJson());
    expect(back, c);
    expect(back.hashCode, c.hashCode);
    expect(back.name, '张三');
    expect(back.leaveSickPercent, 60);

    final changed = c.copyWith(basicCents: 1, socialEnabled: false);
    expect(changed.basicCents, 1);
    expect(changed.socialEnabled, isFalse);
    expect(changed.fixedCents, c.fixedCents);
    expect(changed, isNot(c));
  });

  test('容错解析：非 Map / 缺字段 / 脏类型 / 越界值都退回默认或夹住', () {
    expect(SalaryConfig.fromJson(null), const SalaryConfig());
    expect(SalaryConfig.fromJson('x'), const SalaryConfig());
    expect(SalaryConfig.fromJson(<Object?>[]), const SalaryConfig());

    final dirty = SalaryConfig.fromJson(<String, Object?>{
      'mode': 'unknown',
      'basicCents': 'abc',
      'fixedCents': -50,
      'nightMode': 3,
      'overtimeBaseMode': 7,
      'socialBaseMode': 1,
      'overtimeWorkdayPercent': 0,
      'overtimeRestPercent': 99999,
      'dailyStandardMinutes': 5,
      'monthPaidDaysCenti': 99999,
      'monthlyStandardMinutes': -1,
      'leaveSickPercent': 500,
      'pensionBp': 99999,
      'breakMinutesPerShift': 9999,
      'socialEnabled': 'yes',
      'comprehensive': 1,
      'name': 123,
      'taxEnabled': true,
      'basicCents2': 1,
    });
    expect(dirty.mode, SalaryPayMode.monthly);
    expect(dirty.basicCents, 0);
    expect(dirty.fixedCents, 0);
    expect(dirty.nightMode, NightAllowanceMode.perShift);
    expect(dirty.overtimeBaseMode, OvertimeBaseMode.basic);
    expect(dirty.socialBaseMode, SocialBaseMode.gross);
    expect(dirty.overtimeWorkdayPercent, 1);
    expect(dirty.overtimeRestPercent, 1000);
    expect(dirty.dailyStandardMinutes, 60);
    expect(dirty.monthPaidDaysCenti, 3100);
    expect(dirty.monthlyStandardMinutes, 60);
    expect(dirty.leaveSickPercent, 100);
    expect(dirty.pensionBp, 10000);
    expect(dirty.breakMinutesPerShift, 720);
    expect(dirty.socialEnabled, isFalse);
    expect(dirty.comprehensive, isFalse);
    expect(dirty.name, '');
    expect(dirty.taxEnabled, isTrue);
    // double 类型的数值也能读（JSON 解析可能给出 double）。
    final dbl = SalaryConfig.fromJson(<String, Object?>{'basicCents': 435000.0});
    expect(dbl.basicCents, 435000);
  });

  test('枚举 fromName 容错', () {
    expect(SalaryPayMode.fromName('hourly'), SalaryPayMode.hourly);
    expect(SalaryPayMode.fromName('daily'), SalaryPayMode.daily);
    expect(SalaryPayMode.fromName('piece'), SalaryPayMode.piece);
    expect(SalaryPayMode.fromName('nope'), SalaryPayMode.monthly);
    expect(SalaryPayMode.fromName(null), SalaryPayMode.monthly);
    expect(NightAllowanceMode.fromName('perHour'), NightAllowanceMode.perHour);
    expect(NightAllowanceMode.fromName('x'), NightAllowanceMode.perShift);
    expect(OvertimeBaseMode.fromName('basicPlusFixed'),
        OvertimeBaseMode.basicPlusFixed);
    expect(OvertimeBaseMode.fromName('custom'), OvertimeBaseMode.custom);
    expect(OvertimeBaseMode.fromName('x'), OvertimeBaseMode.basic);
    expect(SocialBaseMode.fromName('manual'), SocialBaseMode.manual);
    expect(SocialBaseMode.fromName('x'), SocialBaseMode.gross);
  });

  test('v0.15.7 新字段默认值：奖金 / 年金 / 其他税前扣除 / 次月发加班 / 月标准口径 / 按月补发', () {
    const c = SalaryConfig();
    expect(c.bonusCents, 0);
    expect(c.annuityCents, 0);
    expect(c.taxOtherMonthlyCents, 0);
    expect(c.overtimeNextMonth, isFalse);
    expect(c.monthlyStandardMode, MonthlyStandardMode.fixed);
    expect(c.monthAdjustments, isEmpty);
    expect(c.monthAdjustmentFor(2026, 11), 0);
  });

  test('v0.15.7 新字段 copyWith + JSON 往返（含按月补发与正负值）', () {
    const c = SalaryConfig(
      basicCents: 435000,
      bonusCents: 150000,
      annuityCents: 20000,
      taxOtherMonthlyCents: 30000,
      overtimeNextMonth: true,
      monthlyStandardMode: MonthlyStandardMode.statutoryWorkdays,
      monthAdjustments: {202611: 8000, 202612: -4000},
    );
    expect(c.copyWith(bonusCents: 1).bonusCents, 1);
    expect(c.copyWith(bonusCents: 1).annuityCents, 20000);
    expect(c.copyWith(annuityCents: 1).taxOtherMonthlyCents, 30000);
    expect(c.copyWith(taxOtherMonthlyCents: 1).overtimeNextMonth, isTrue);
    expect(c.copyWith(overtimeNextMonth: false).bonusCents, 150000);
    expect(c.copyWith(monthlyStandardMode: MonthlyStandardMode.fixed)
        .monthlyStandardMode, MonthlyStandardMode.fixed);
    expect(c.copyWith(monthAdjustments: const {202701: 100}).monthAdjustments,
        {202701: 100});

    final back = SalaryConfig.fromJson(
        Map<String, Object?>.from(c.toJson()));
    expect(back, c);
    expect(back.hashCode, c.hashCode);
    expect(back.monthAdjustmentFor(2026, 11), 8000);
    expect(back.monthAdjustmentFor(2026, 12), -4000);
    expect(back.monthAdjustmentFor(2027, 1), 0);
    expect(c.toJson()['monthAdjust'], '{"2026-11":8000,"2026-12":-4000}');
  });

  test('MonthlyStandardMode.fromName 容错', () {
    expect(MonthlyStandardMode.fromName('statutoryWorkdays'),
        MonthlyStandardMode.statutoryWorkdays);
    expect(MonthlyStandardMode.fromName('fixed'), MonthlyStandardMode.fixed);
    expect(MonthlyStandardMode.fromName('nope'), MonthlyStandardMode.fixed);
    expect(MonthlyStandardMode.fromName(null), MonthlyStandardMode.fixed);
  });

  test('按月补发 / 补扣 JSON：排序、丢 0 与越界、容错坏数据', () {
    expect(monthAdjustmentsToJson(const {202612: 8000, 202601: -4000, 202602: 0}),
        '{"2026-01":-4000,"2026-12":8000}');
    expect(monthAdjustmentsToJson(const {}), '{}');
    expect(monthAdjustmentsToJson(const {202613: 100, 199901: 100}), '{}');
    expect(monthAdjustmentsFromJson('{"2026-11":8000,"2026-12":-4000}'),
        {202611: 8000, 202612: -4000});
    // 已经解好的 Map 也接受。
    expect(monthAdjustmentsFromJson(<String, Object?>{'2026-11': 8000.0}),
        {202611: 8000});
    // 坏键 / 坏值 / 越界逐条丢弃。
    expect(
        monthAdjustmentsFromJson(
            '{"2026-11":8000,"2026-13":100,"bad":100,"2026-12":"x","2026-10":0}'),
        {202611: 8000});
    expect(monthAdjustmentsFromJson('not json'), isEmpty);
    expect(monthAdjustmentsFromJson(null), isEmpty);
    expect(monthAdjustmentsFromJson(''), isEmpty);
    // 超上限丢弃。
    expect(monthAdjustmentsFromJson('{"2026-11":99999999999}'), isEmpty);
  });
}
