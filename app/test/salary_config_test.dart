// app/test/salary_config_test.dart
//
// 工资配置模型：默认值、copyWith、JSON 往返、容错解析（脏值 / 缺字段 / 越界）、
// 小时工资折算与「是否填过」判据。
import 'dart:convert' show jsonDecode, jsonEncode;

import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_items.dart';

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
    expect(dirty.overtimeWorkdayPercent, 0, reason: '倍率下限 0');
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

  test('v0.15.9 月度奖金覆盖与年终奖：默认值 / 便捷方法 / copyWith / JSON 往返',
      () {
    const c = SalaryConfig();
    expect(c.monthlyBonusOverrides, isEmpty);
    expect(c.yearEndBonuses, isEmpty);
    expect(c.monthlyBonusOverrideFor(2026, 11), isNull);
    expect(c.effectiveBonusCentsForMonth(2026, 11), 0);
    expect(c.yearEndBonusForMonth(2026, 12), 0);

    const full = SalaryConfig(
      bonusCents: 150000,
      monthlyBonusOverrides: {202611: 80000, 202612: 0},
      yearEndBonuses: {202612: 500000},
    );
    expect(full.monthlyBonusOverrideFor(2026, 11), 80000);
    expect(full.monthlyBonusOverrideFor(2026, 12), 0);
    expect(full.monthlyBonusOverrideFor(2026, 10), isNull);
    expect(full.effectiveBonusCentsForMonth(2026, 11), 80000);
    expect(full.effectiveBonusCentsForMonth(2026, 12), 0,
        reason: '0 是有效覆盖，不回落默认');
    expect(full.effectiveBonusCentsForMonth(2026, 10), 150000);
    expect(full.yearEndBonusForMonth(2026, 12), 500000);
    expect(full.yearEndBonusForMonth(2026, 1), 0);

    final copied = full.copyWith(basicCents: 1);
    expect(copied.monthlyBonusOverrides, {202611: 80000, 202612: 0});
    expect(copied.yearEndBonuses, {202612: 500000});
    expect(copied.copyWith(monthlyBonusOverrides: const {202701: 100})
        .monthlyBonusOverrides, {202701: 100});
    expect(copied.copyWith(yearEndBonuses: const {}).yearEndBonuses, isEmpty);

    final json = Map<String, Object?>.from(full.toJson());
    expect(json['monthlyBonusOverrides'], '{"2026-11":80000,"2026-12":0}');
    expect(json['yearEndBonuses'], '{"2026-12":500000}');
    final back = SalaryConfig.fromJson(json);
    expect(back, full);
    expect(back.hashCode, full.hashCode);

    // 旧的 monthAdjust 仍独立往返，互不混用。
    final withAdjust = full.copyWith(monthAdjustments: const {202611: 4000});
    final back2 =
        SalaryConfig.fromJson(Map<String, Object?>.from(withAdjust.toJson()));
    expect(back2.monthAdjustmentFor(2026, 11), 4000);
    expect(back2.monthlyBonusOverrides, full.monthlyBonusOverrides);
    expect(back2.yearEndBonuses, full.yearEndBonuses);
  });

  test('v0.15.9 月度奖金覆盖 / 年终奖 JSON：丢负数与越界、容错坏数据', () {
    expect(monthlyBonusOverridesToJson(const {202612: 0, 202601: 80000}),
        '{"2026-01":80000,"2026-12":0}');
    expect(monthlyBonusOverridesToJson(const {}), '{}');
    expect(monthlyBonusOverridesToJson(const {202611: -1, 202613: 100}), '{}');
    expect(
        monthlyBonusOverridesFromJson(
            '{"2026-11":0,"2026-12":80000,"2026-13":1,"bad":1,"2026-10":-5,"2026-09":"x"}'),
        {202611: 0, 202612: 80000});
    expect(monthlyBonusOverridesFromJson(<String, Object?>{'2026-11': 800.0}),
        {202611: 800});
    expect(monthlyBonusOverridesFromJson('not json'), isEmpty);
    expect(monthlyBonusOverridesFromJson(''), isEmpty);
    expect(monthlyBonusOverridesFromJson(null), isEmpty);

    expect(yearEndBonusesToJson(const {202612: 0, 202601: 500000}),
        '{"2026-01":500000}');
    expect(
        yearEndBonusesFromJson(
            '{"2026-12":0,"2026-01":500000,"2026-02":-1,"bad":1}'),
        {202601: 500000});
    expect(yearEndBonusesFromJson(<String, Object?>{'2026-12': 5000.0}),
        {202612: 5000});
    expect(yearEndBonusesFromJson('not json'), isEmpty);
    expect(yearEndBonusesFromJson(null), isEmpty);

    final cfg = SalaryConfig.fromJson(<String, Object?>{
      'monthlyBonusOverrides': '{"2026-11":80000,"2026-12":0,"2026-13":5}',
      'yearEndBonuses': '{"2026-12":500000,"2026-01":-1}',
    });
    expect(cfg.monthlyBonusOverrides, {202611: 80000, 202612: 0});
    expect(cfg.yearEndBonuses, {202612: 500000});
  });

  test('v0.15.9 按区间命中月份取生效奖金 / 年终奖', () {
    final cfg = const SalaryConfig(
      bonusCents: 100000,
      monthlyBonusOverrides: {202611: 80000, 202612: 0},
      yearEndBonuses: {202611: 300000, 202612: 500000},
    );
    int day(int y, int m, int d) =>
        DateTime.utc(y, m, d).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    expect(salaryMonthsInRange(day(2026, 11, 1), day(2026, 11, 30)),
        [202611]);
    expect(
        salaryMonthsInRange(day(2026, 11, 15), day(2027, 1, 2)),
        [202611, 202612, 202701]);
    expect(salaryMonthsInRange(day(2026, 12, 2), day(2026, 12, 1)), isEmpty);

    final nov = effectiveBonusInRange(
        cfg, day(2026, 11, 1), day(2026, 11, 30));
    expect(nov.cents, 80000);
    expect(nov.overridden, isTrue);
    final dec = effectiveBonusInRange(
        cfg, day(2026, 12, 1), day(2026, 12, 31));
    expect(dec.cents, 0);
    expect(dec.overridden, isTrue);
    final oct = effectiveBonusInRange(
        cfg, day(2026, 10, 1), day(2026, 10, 31));
    expect(oct.cents, 100000);
    expect(oct.overridden, isFalse);
    final span = effectiveBonusInRange(
        cfg, day(2026, 10, 1), day(2026, 11, 30));
    expect(span.cents, 180000, reason: '10 月默认 1000 + 11 月覆盖 800');
    expect(span.overridden, isTrue);

    expect(yearEndBonusInRange(cfg, day(2026, 11, 1), day(2026, 11, 30)),
        300000);
    expect(yearEndBonusInRange(cfg, day(2026, 10, 1), day(2026, 12, 31)),
        800000);
    expect(yearEndBonusInRange(cfg, day(2026, 10, 1), day(2026, 10, 31)), 0);
  });

  // ── v0.15.14：发薪日（桌面工资工时卡用）──────────────────────────────────
  group('v0.15.14 发薪日 payday', () {
    test('默认 0（未设置）；copyWith 可改；JSON 往返保留', () {
      expect(const SalaryConfig().payday, 0);
      const c = SalaryConfig(basicCents: 500000, payday: 15);
      expect(c.payday, 15);
      expect(c.copyWith(payday: 31).payday, 31);
      expect(c.copyWith(basicCents: 1).payday, 15);
      final back = SalaryConfig.fromJson(c.toJson());
      expect(back.payday, 15);
      expect(back, c);
    });

    test('旧 JSON 没有 payday 键 → 读成 0（不需要迁移）', () {
      final old = <String, Object?>{
        'version': 1,
        'mode': 'monthly',
        'basicCents': 500000,
      };
      final c = SalaryConfig.fromJson(old);
      expect(c.payday, 0);
      expect(c.basicCents, 500000);
    });

    test('容错：越界夹到 0..31，脏类型退回 0', () {
      expect(SalaryConfig.fromJson({'payday': 99}).payday, 31);
      expect(SalaryConfig.fromJson({'payday': -3}).payday, 0);
      expect(SalaryConfig.fromJson({'payday': 15.4}).payday, 15);
      expect(SalaryConfig.fromJson({'payday': '15'}).payday, 0);
      expect(SalaryConfig.fromJson({'payday': null}).payday, 0);
    });
  });

  // ── 批次 1（工资通用模板）：新配置字段 JSON 契约 ──────────────────────────
  group('工资通用模板新字段（Task 1.1）', () {
    test('默认值：未选模板、旧配置语义不变', () {
      const c = SalaryConfig();
      expect(c.templateId, '');
      expect(c.employmentType, SalaryEmploymentType.none);
      expect(c.shownItems, isEmpty);
      expect(c.customAddItems, isEmpty);
      expect(c.customDeductItems, isEmpty);
      expect(c.housingBaseManualCents, 0);
      expect(c.housingBaseMinCents, 0);
      expect(c.housingBaseMaxCents, 0);
      expect(c.yearEndTaxMode, YearEndBonusTaxMode.combined);
      expect(c.taxMode, SalaryIncomeTaxMode.wage);
    });

    test('新枚举 fromName 容错：未知值回落默认', () {
      expect(SalaryEmploymentType.fromName('partTime'),
          SalaryEmploymentType.partTime);
      expect(SalaryEmploymentType.fromName('dispatch'),
          SalaryEmploymentType.dispatch);
      expect(SalaryEmploymentType.fromName('gig'), SalaryEmploymentType.gig);
      expect(SalaryEmploymentType.fromName('none'),
          SalaryEmploymentType.none);
      expect(SalaryEmploymentType.fromName('nope'),
          SalaryEmploymentType.none);
      expect(SalaryEmploymentType.fromName(null),
          SalaryEmploymentType.none);
      expect(YearEndBonusTaxMode.fromName('separate'),
          YearEndBonusTaxMode.separate);
      expect(YearEndBonusTaxMode.fromName('combined'),
          YearEndBonusTaxMode.combined);
      expect(YearEndBonusTaxMode.fromName('x'),
          YearEndBonusTaxMode.combined);
      expect(YearEndBonusTaxMode.fromName(null),
          YearEndBonusTaxMode.combined);
      expect(SalaryIncomeTaxMode.fromName('labor'),
          SalaryIncomeTaxMode.labor);
      expect(SalaryIncomeTaxMode.fromName('wage'), SalaryIncomeTaxMode.wage);
      expect(SalaryIncomeTaxMode.fromName('x'), SalaryIncomeTaxMode.wage);
      expect(SalaryIncomeTaxMode.fromName(null),
          SalaryIncomeTaxMode.wage);
    });

    test('round-trip：新字段（含列表）copyWith / toJson / fromJson / 相等性', () {
      const c = SalaryConfig(
        templateId: 'timed',
        employmentType: SalaryEmploymentType.dispatch,
        shownItems: ['fixed', 'tax'],
        customAddItems: [
          SalaryCustomItem(id: 'a', label: '岗位工资', amountCents: 80000),
          SalaryCustomItem(id: 'b', label: '全勤奖', amountCents: 20000),
        ],
        customDeductItems: [
          SalaryCustomItem(id: 'c', label: '宿舍费', amountCents: 15000),
        ],
        housingBaseManualCents: 600000,
        housingBaseMinCents: 200000,
        housingBaseMaxCents: 900000,
        yearEndTaxMode: YearEndBonusTaxMode.separate,
        taxMode: SalaryIncomeTaxMode.labor,
      );
      final json = Map<String, Object?>.from(c.toJson());
      expect(json['templateId'], 'timed');
      expect(json['employmentType'], 'dispatch');
      expect(json['shownItems'], '["fixed","tax"]');
      expect(json['customAddItems'],
          '[{"id":"a","label":"岗位工资","amountCents":80000},{"id":"b","label":"全勤奖","amountCents":20000}]');
      expect(json['customDeductItems'],
          '[{"id":"c","label":"宿舍费","amountCents":15000}]');
      expect(json['housingBaseManualCents'], 600000);
      expect(json['housingBaseMinCents'], 200000);
      expect(json['housingBaseMaxCents'], 900000);
      expect(json['yearEndTaxMode'], 'separate');
      expect(json['taxMode'], 'labor');

      final back = SalaryConfig.fromJson(json);
      expect(back, c);
      expect(back.hashCode, c.hashCode);
      expect(back.customAddItems.map((e) => e.label), ['岗位工资', '全勤奖']);
      expect(back.customDeductItems.single.amountCents, 15000);

      final copied = c.copyWith(
        templateId: 'standard',
        employmentType: SalaryEmploymentType.gig,
        shownItems: const ['night'],
        customAddItems: const [],
        customDeductItems: const [],
        housingBaseManualCents: 0,
        housingBaseMinCents: 0,
        housingBaseMaxCents: 0,
        yearEndTaxMode: YearEndBonusTaxMode.combined,
        taxMode: SalaryIncomeTaxMode.wage,
      );
      expect(copied.templateId, 'standard');
      expect(copied.employmentType, SalaryEmploymentType.gig);
      expect(copied.shownItems, ['night']);
      expect(copied.customAddItems, isEmpty);
      expect(copied.customDeductItems, isEmpty);
      expect(copied.housingBaseManualCents, 0);
      expect(copied.yearEndTaxMode, YearEndBonusTaxMode.combined);
      expect(copied.taxMode, SalaryIncomeTaxMode.wage);
      // 没改的字段原样保留。
      expect(c.copyWith(taxMode: SalaryIncomeTaxMode.wage).customAddItems,
          c.customAddItems);
      expect(c.copyWith(templateId: 'standard').housingBaseManualCents,
          600000);
    });

    test('旧配置 JSON（没有新键）解析结果与 const SalaryConfig() 逐字段一致', () {
      final oldJson = <String, Object?>{
        'version': 1,
        'mode': 'monthly',
        'name': '',
        'basicCents': 0,
        'fixedCents': 0,
        'otherAllowanceCents': 0,
        'otherAddCents': 0,
        'otherDeductCents': 0,
        'nightMode': 'perShift',
        'nightAllowanceCents': 0,
        'hourlyRateCents': 0,
        'dailyRateCents': 0,
        'overtimeBaseMode': 'basic',
        'overtimeBaseCustomCents': 0,
        'overtimeWorkdayPercent': 150,
        'overtimeRestPercent': 200,
        'overtimeHolidayPercent': 300,
        'holidayTotalMode': false,
        'dailyStandardMinutes': 480,
        'monthPaidDaysCenti': 2175,
        'monthlyStandardMinutes': 9920,
        'comprehensive': false,
        'monthlyStandardMode': 'fixed',
        'overtimeNextMonth': false,
        'bonusCents': 0,
        'annuityCents': 0,
        'leaveAnnualPercent': 0,
        'leavePersonalPercent': 100,
        'leaveSickPercent': 100,
        'leaveOtherPercent': 100,
        'socialEnabled': false,
        'socialBaseMode': 'gross',
        'socialBaseManualCents': 0,
        'pensionBp': 800,
        'medicalBp': 200,
        'unemploymentBp': 50,
        'housingFundBp': 1200,
        'socialBaseMinCents': 0,
        'socialBaseMaxCents': 0,
        'taxEnabled': false,
        'taxSpecialMonthlyCents': 0,
        'taxOtherMonthlyCents': 0,
        'taxPriorWithheldCents': 0,
        'breakMinutesPerShift': 0,
      };
      final parsed = SalaryConfig.fromJson(oldJson);
      expect(parsed, const SalaryConfig());
      expect(parsed.hashCode, const SalaryConfig().hashCode);
      // 旧配置里带自己的值也照常读，新字段仍是默认。
      final legacy = SalaryConfig.fromJson(
          <String, Object?>{'basicCents': 500000, 'mode': 'hourly'});
      expect(legacy, const SalaryConfig(basicCents: 500000,
          mode: SalaryPayMode.hourly));
      expect(legacy.templateId, '');
      expect(legacy.shownItems, isEmpty);
    });

    test('新字段容错：未知模板回落空串、未知枚举回落默认、负/超大金额夹断', () {
      final dirty = SalaryConfig.fromJson(<String, Object?>{
        'templateId': 'not-a-template',
        'employmentType': 'bogus',
        'shownItems': '["fixed","bogus","fixed","tax"]',
        'customAddItems': 'not json',
        'customDeductItems': '[{"id":"a","label":"","amountCents":100}]',
        'housingBaseManualCents': -50,
        'housingBaseMinCents': 99999999999999,
        'housingBaseMaxCents': 'abc',
        'yearEndTaxMode': 'bogus',
        'taxMode': 'bogus',
      });
      expect(dirty.templateId, '');
      expect(dirty.employmentType, SalaryEmploymentType.none);
      expect(dirty.shownItems, ['fixed', 'tax']);
      expect(dirty.customAddItems, isEmpty);
      expect(dirty.customDeductItems, isEmpty);
      expect(dirty.housingBaseManualCents, 0);
      expect(dirty.housingBaseMinCents, 9999999999);
      expect(dirty.housingBaseMaxCents, 0);
      expect(dirty.yearEndTaxMode, YearEndBonusTaxMode.combined);
      expect(dirty.taxMode, SalaryIncomeTaxMode.wage);
      // 合法模板 id 照收。
      expect(SalaryConfig.fromJson({'templateId': 'comprehensive'}).templateId,
          'comprehensive');
      expect(SalaryConfig.fromJson({'templateId': 123}).templateId, '');
    });

    test('shownItems：去重、未知 id 丢弃、按标准顺序规范化、接受原生 List', () {
      expect(kSalaryItemIds, [
        'fixed', 'bonus', 'allowance', 'night', 'overtime', 'hours', 'leave',
        'social', 'tax', 'customAdd', 'customDeduct', 'monthAdjust',
      ]);
      expect(shownItemsFromJson('["tax","fixed","bogus","fixed"]'),
          ['fixed', 'tax']);
      expect(shownItemsFromJson(['monthAdjust', 'night']),
          ['night', 'monthAdjust']);
      expect(shownItemsFromJson('not json'), isEmpty);
      expect(shownItemsFromJson(''), isEmpty);
      expect(shownItemsFromJson(null), isEmpty);
      expect(shownItemsFromJson(42), isEmpty);
      expect(shownItemsFromJson(['fixed', 3, null]), ['fixed']);
      expect(shownItemsToJson(['tax', 'fixed', 'bogus', 'fixed']),
          '["fixed","tax"]');
      expect(shownItemsToJson(const []), '[]');
      expect(SalaryConfig.fromJson({'shownItems': ['fixed', 'bogus']})
          .shownItems, ['fixed']);
    });

    test('自定义加减项：清洗空名/零金额/负数、label trim 与截断、金额夹断、id 补齐与去重、最多 30 条', () {
      final items = salaryCustomItemsFromJson(jsonEncode([
        {'id': 'a', 'label': '  岗位工资  ', 'amountCents': 80000},
        {'label': '全勤奖', 'amountCents': 20000},
        {'id': '', 'label': '餐补', 'amountCents': 15000},
        {'id': 'a', 'label': '交通补贴', 'amountCents': 10000},
        {'label': '   ', 'amountCents': 100},
        {'label': '零金额', 'amountCents': 0},
        {'label': '负数', 'amountCents': -1},
        {'label': '超大', 'amountCents': 99999999999999},
        {'label': '小数', 'amountCents': 1999.6},
        'not a map',
        null,
      ]));
      expect(items.map((e) => e.id),
          ['a', 'item2', 'item3', 'a_2', 'item8', 'item9']);
      expect(items.map((e) => e.label),
          ['岗位工资', '全勤奖', '餐补', '交通补贴', '超大', '小数']);
      expect(items.map((e) => e.amountCents),
          [80000, 20000, 15000, 10000, 9999999999, 2000]);
      // 名称超 40 字符截断。
      final long = salaryCustomItemsFromJson([
        {'label': '一' * 45, 'amountCents': 100},
      ]);
      expect(long.single.label.length, 40);
      // 最多 30 条。
      final many = salaryCustomItemsFromJson([
        for (var i = 0; i < 40; i++) {'label': '项$i', 'amountCents': 100 + i},
      ]);
      expect(many, hasLength(30));
      // 坏输入一律空表，不抛异常。
      expect(salaryCustomItemsFromJson('not json'), isEmpty);
      expect(salaryCustomItemsFromJson(''), isEmpty);
      expect(salaryCustomItemsFromJson(null), isEmpty);
      expect(salaryCustomItemsFromJson({'x': 1}), isEmpty);
      // 规范编码可往返且相等。
      final again = salaryCustomItemsFromJson(
          salaryCustomItemsToJson(items));
      expect(again, items);
      expect(again.map((e) => e.toJson()).toList(),
          items.map((e) => e.toJson()).toList());
    });

    test('两个独立构造但内容相同的配置 == 且 hashCode 相等', () {
      final a = SalaryConfig(
        templateId: 'standard',
        shownItems: const ['tax', 'fixed'],
        customAddItems: const [
          SalaryCustomItem(id: 'a', label: '岗位工资', amountCents: 80000),
        ],
        customDeductItems: const [
          SalaryCustomItem(id: 'c', label: '宿舍费', amountCents: 15000),
        ],
      );
      final b = SalaryConfig(
        templateId: 'standard',
        shownItems: const ['fixed', 'tax'],
        customAddItems: const [
          SalaryCustomItem(id: 'a', label: '岗位工资', amountCents: 80000),
        ],
        customDeductItems: const [
          SalaryCustomItem(id: 'c', label: '宿舍费', amountCents: 15000),
        ],
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(b.copyWith(templateId: 'timed')));
      expect(
          a,
          isNot(b.copyWith(customAddItems: const [
            SalaryCustomItem(id: 'a', label: '岗位工资', amountCents: 80001),
          ])));
    });

    test('非有限数容错：JSON 1e999 → Infinity / NaN 不让整份配置回落或抛异常', () {
      final cfg = SalaryConfig.fromJson(<String, Object?>{
        'basicCents': double.infinity,
        'payday': double.negativeInfinity,
        'housingBaseManualCents': double.nan,
      });
      expect(cfg.basicCents, 0);
      expect(cfg.payday, 0);
      expect(cfg.housingBaseManualCents, 0);

      // JSON 里的 1e999 解析为 Infinity：同份配置其余字段照常读出。
      final parsed =
          parseSalaryConfig('{"basicCents": 500000, "fixedCents": 1e999}');
      expect(parsed.basicCents, 500000);
      expect(parsed.fixedCents, 0);

      final items = salaryCustomItemsFromJson(
          '[{"label":"正常项","amountCents":1000},'
          '{"label":"无穷","amountCents":1e999},'
          '{"label":"负无穷","amountCents":-1e999}]');
      expect(items.map((e) => e.label), ['正常项']);
      expect(items.single.amountCents, 1000);
      expect(
        salaryCustomItemsFromJson([
          {'label': 'NaN', 'amountCents': double.nan},
          {'label': 'Inf', 'amountCents': double.infinity},
        ]),
        isEmpty,
      );

      // 三张按月表里的同类写法也容错（坏值逐条丢弃）。
      expect(monthAdjustmentsFromJson('{"2026-01": 1e999, "2026-02": 5000}'),
          {202602: 5000});
      expect(
          monthlyBonusOverridesFromJson(
              '{"2026-01": 1e999, "2026-02": 5000}'),
          {202602: 5000});
      expect(yearEndBonusesFromJson('{"2026-01": 1e999, "2026-02": 5000}'),
          {202602: 5000});
    });

    test('parseSalaryConfig：空串 / 脏 JSON 仍是默认配置；新字段可解析', () {
      expect(parseSalaryConfig(''), const SalaryConfig());
      expect(parseSalaryConfig(null), const SalaryConfig());
      expect(parseSalaryConfig('{broken'), const SalaryConfig());
      final parsed = parseSalaryConfig(String.fromCharCodes('{}'.codeUnits));
      expect(parsed, const SalaryConfig());
      final raw = jsonEncode(const SalaryConfig(
        templateId: 'performance',
        taxMode: SalaryIncomeTaxMode.labor,
        yearEndTaxMode: YearEndBonusTaxMode.separate,
      ).toJson());
      final c = parseSalaryConfig(raw);
      expect(c.templateId, 'performance');
      expect(c.taxMode, SalaryIncomeTaxMode.labor);
      expect(c.yearEndTaxMode, YearEndBonusTaxMode.separate);
    });
  });

  // ── 2026-12-30：加班倍率可为 0；日薪独立加班基数 ──────────────────────────
  test('加班倍率下限 0：0 读回仍是 0，负值夹到 0，上限仍 1000', () {
    final zero = SalaryConfig.fromJson(<String, Object?>{
      'overtimeWorkdayPercent': 0,
      'overtimeRestPercent': 0,
      'overtimeHolidayPercent': 0,
    });
    expect(zero.overtimeWorkdayPercent, 0);
    expect(zero.overtimeRestPercent, 0);
    expect(zero.overtimeHolidayPercent, 0);
    final round = SalaryConfig.fromJson(jsonDecode(
        jsonEncode(zero.toJson())) as Map<String, Object?>);
    expect(round.overtimeWorkdayPercent, 0, reason: '保存后读回仍是 0，不是 1');
    expect(round, zero);

    final neg = SalaryConfig.fromJson(<String, Object?>{
      'overtimeWorkdayPercent': -5,
      'overtimeRestPercent': 1001,
    });
    expect(neg.overtimeWorkdayPercent, 0);
    expect(neg.overtimeRestPercent, 1000);
  });

  test('日薪加班基数：默认按日薪；自定义模式与金额往返；枚举容错', () {
    const d = SalaryConfig();
    expect(d.dailyOvertimeBaseMode, DailyOvertimeBaseMode.dailyRate);
    expect(d.dailyOvertimeBaseCustomCents, 0);
    expect(
        const SalaryConfig(dailyRateCents: 30000).dailyOvertimeBaseCents(),
        30000,
        reason: '默认按日薪 = 旧行为');
    expect(
        const SalaryConfig(
                dailyRateCents: 30000,
                dailyOvertimeBaseMode: DailyOvertimeBaseMode.custom,
                dailyOvertimeBaseCustomCents: 20000)
            .dailyOvertimeBaseCents(),
        20000);
    expect(
        const SalaryConfig(
                dailyRateCents: 30000,
                dailyOvertimeBaseMode: DailyOvertimeBaseMode.custom)
            .dailyOvertimeBaseCents(),
        30000,
        reason: '自定义金额为 0 时回落日薪');

    final c = d.copyWith(
      dailyRateCents: 30000,
      dailyOvertimeBaseMode: DailyOvertimeBaseMode.custom,
      dailyOvertimeBaseCustomCents: 20000,
    );
    expect(c.dailyOvertimeBaseCustomCents, 20000);
    final back = SalaryConfig.fromJson(
        jsonDecode(jsonEncode(c.toJson())) as Map<String, Object?>);
    expect(back, c);
    expect(back.dailyOvertimeBaseMode, DailyOvertimeBaseMode.custom);
    expect(back.dailyOvertimeBaseCustomCents, 20000);

    // 缺字段（旧配置）→ 按日薪、自定义 0。
    final legacy = SalaryConfig.fromJson(<String, Object?>{
      'mode': 'daily',
      'dailyRateCents': 30000,
    });
    expect(legacy.dailyOvertimeBaseMode, DailyOvertimeBaseMode.dailyRate);
    expect(legacy.dailyOvertimeBaseCustomCents, 0);
    expect(legacy, const SalaryConfig(mode: SalaryPayMode.daily,
        dailyRateCents: 30000));

    // 脏值：未知枚举回落按日薪，负金额夹到 0。
    final dirty = SalaryConfig.fromJson(<String, Object?>{
      'dailyOvertimeBaseMode': 'bogus',
      'dailyOvertimeBaseCustomCents': -100,
    });
    expect(dirty.dailyOvertimeBaseMode, DailyOvertimeBaseMode.dailyRate);
    expect(dirty.dailyOvertimeBaseCustomCents, 0);
    expect(DailyOvertimeBaseMode.fromName('custom'),
        DailyOvertimeBaseMode.custom);
    expect(DailyOvertimeBaseMode.fromName('x'),
        DailyOvertimeBaseMode.dailyRate);
  });
}
