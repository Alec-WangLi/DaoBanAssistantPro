// app/test/salary_reconcile_test.dart
//
// 发薪后对账（v0.15.9）：月度 / 年度实际收入 JSON 编解码与容错、差额、
// 两种快捷处理（记入本月奖金 / 记入补发补扣）与年度汇总、两个新 prefs 字段
// 的读写。所有数字都是虚构示例，不含任何真实工资信息。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_reconcile.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

void main() {
  test('月度实际收入 JSON：键 YYYYMM 排序、丢负数与越界，解析容错两种键写法', () {
    expect(salaryMonthlyActualsToJson(const {202612: 520000, 202601: 500000}),
        '{"202601":500000,"202612":520000}');
    expect(salaryMonthlyActualsToJson(const {}), '{}');
    expect(salaryMonthlyActualsToJson(const {202611: -1, 202613: 100}), '{}');
    expect(
        salaryMonthlyActualsFromJson(
            '{"202611":500000,"2026-12":520000.0,"2026-13":1,"bad":1,"2026-10":-5,"2026-09":"x"}'),
        {202611: 500000, 202612: 520000});
    expect(salaryMonthlyActualsFromJson(<String, Object?>{'2026-11': 500000}),
        {202611: 500000});
    expect(salaryMonthlyActualsFromJson('not json'), isEmpty);
    expect(salaryMonthlyActualsFromJson(''), isEmpty);
    expect(salaryMonthlyActualsFromJson(null), isEmpty);
    expect(salaryMonthlyActualsFromJson('{"202611":0}'), {202611: 0});
  });

  test('年度实际收入 JSON：键 YYYY、丢负数与越界，解析容错', () {
    expect(salaryAnnualActualsToJson(const {2026: 6200000, 2025: 6000000}),
        '{"2025":6000000,"2026":6200000}');
    expect(salaryAnnualActualsToJson(const {}), '{}');
    expect(salaryAnnualActualsToJson(const {2026: -1, 1999: 100}), '{}');
    expect(
        salaryAnnualActualsFromJson(
            '{"2026":6200000,"2025":6000000.0,"2027":-1,"bad":1,"2024":"x"}'),
        {2025: 6000000, 2026: 6200000});
    expect(salaryAnnualActualsFromJson('not json'), isEmpty);
    expect(salaryAnnualActualsFromJson(null), isEmpty);
  });

  test('差额 = 实际 − 估算；没录实际收入返回 null', () {
    expect(salaryReconcileDiffCents(actualCents: 520000, estimatedCents: 500000),
        20000);
    expect(salaryReconcileDiffCents(actualCents: 480000, estimatedCents: 500000),
        -20000);
    expect(salaryReconcileDiffCents(actualCents: 500000, estimatedCents: 500000),
        0);
    expect(
        salaryMonthReconcileDiff(actualCents: 520000, estimatedCents: 500000),
        20000);
    expect(salaryMonthReconcileDiff(actualCents: null, estimatedCents: 500000),
        isNull);
    expect(salaryMonthReconcileDiff(actualCents: 500000, estimatedCents: 500000),
        0);
  });

  test('快捷处理 ①：记入本月奖金 = 当前生效奖金 + 差额，负值不可用', () {
    const cfg = SalaryConfig(
      bonusCents: 100000,
      monthlyBonusOverrides: {202611: 80000},
    );
    // 11 月有覆盖 800 元：+200 → 1000 元。
    expect(salaryBonusOverrideAfterDiff(cfg, 2026, 11, 20000), 100000);
    // 11 月覆盖被扣成负数 → 不可用。
    expect(salaryBonusOverrideAfterDiff(cfg, 2026, 11, -90000), isNull);
    expect(salaryBonusOverrideAfterDiff(cfg, 2026, 11, -80000), 0,
        reason: '刚好减到 0 仍可用（本月无奖金）');
    // 12 月没覆盖，用默认 1000 元：−300 → 700 元。
    expect(salaryBonusOverrideAfterDiff(cfg, 2026, 12, -30000), 70000);
    // 12 月默认 1000 元不够扣 → 不可用。
    expect(salaryBonusOverrideAfterDiff(cfg, 2026, 12, -100001), isNull);
  });

  test('快捷处理 ②：记入补发补扣 = monthAdjustments[月] += 差额，0 删键', () {
    const cfg = SalaryConfig(
      monthAdjustments: {202611: 8000, 202610: -4000},
    );
    final plus = salaryMonthAdjustmentsAfterDiff(cfg, 2026, 11, 20000);
    expect(plus[202611], 28000);
    expect(plus[202610], -4000);
    expect(cfg.monthAdjustments[202611], 8000, reason: '不改原表');

    // 抵回 0：删键。
    final cancel = salaryMonthAdjustmentsAfterDiff(cfg, 2026, 11, -8000);
    expect(cancel.containsKey(202611), isFalse);
    expect(cancel[202610], -4000);

    // 新月份直接写入；补扣为负。
    final fresh = salaryMonthAdjustmentsAfterDiff(cfg, 2026, 12, -15000);
    expect(fresh[202612], -15000);

    // 新月份差额 0：不产生键。
    final zero = salaryMonthAdjustmentsAfterDiff(cfg, 2026, 12, 0);
    expect(zero.containsKey(202612), isFalse);
  });

  test('年度汇总：全年应发 / 已录与未录月份 / 逐月差额 / 全年收入对比 / 全年对上', () {
    // 虚构：每月估算 5000 元；1、2 月已录，1 月对上、2 月多 200 元。
    final estimated = <int, int>{
      for (var m = 1; m <= 12; m++) 2026 * 100 + m: 500000,
    };
    final actuals = <int, int>{202601: 500000, 202602: 520000};
    final r = salaryAnnualReconcile(
      year: 2026,
      estimatedGrossByMonthCents: estimated,
      monthlyActuals: actuals,
      annualIncomeCents: 6050000,
    );
    expect(r.year, 2026);
    expect(r.estimatedGrossCents, 6000000);
    expect(r.monthsRecorded, 2);
    expect(r.monthsMissing, 10);
    expect(r.recordedActualCents, 1020000);
    expect(r.recordedEstimateCents, 1000000);
    expect(r.recordedDiffCents, 20000);
    expect(r.diffByMonth, {202601: 0, 202602: 20000});
    expect(r.annualIncomeCents, 6050000);
    expect(r.annualDiffCents, 50000);
    expect(r.allMatched, isFalse);

    // 别年份的实际收入不算进来。
    final otherYear = salaryAnnualReconcile(
      year: 2026,
      estimatedGrossByMonthCents: estimated,
      monthlyActuals: const {202501: 999999, 202601: 500000},
    );
    expect(otherYear.monthsRecorded, 1);
    expect(otherYear.recordedActualCents, 500000);
    expect(otherYear.annualIncomeCents, isNull);
    expect(otherYear.annualDiffCents, isNull);

    // 12 个月都录且逐月对上 → 全年已对上。
    final matched = salaryAnnualReconcile(
      year: 2026,
      estimatedGrossByMonthCents: estimated,
      monthlyActuals: {
        for (var m = 1; m <= 12; m++) 2026 * 100 + m: 500000,
      },
    );
    expect(matched.monthsRecorded, 12);
    expect(matched.monthsMissing, 0);
    expect(matched.recordedDiffCents, 0);
    expect(matched.allMatched, isTrue);

    // 12 个月都录但有一个月差 1 分 → 不算对上。
    final offByOne = salaryAnnualReconcile(
      year: 2026,
      estimatedGrossByMonthCents: estimated,
      monthlyActuals: {
        for (var m = 1; m <= 12; m++) 2026 * 100 + m: 500000,
        202612: 500001,
      },
    );
    expect(offByOne.allMatched, isFalse);
    expect(offByOne.diffByMonth[202612], 1);
  });

  test('AppSettings：两个新 prefs 字段读取 / 写入 / 重启后读回', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSalaryMonthlyActualsKey: '{"202611":520000}',
      kSalaryAnnualActualsKey: '{"2026":6050000}',
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(appSettingsProvider.notifier);
    await pumpEventQueue();
    expect(container.read(appSettingsProvider).salaryMonthlyActualsJson,
        '{"202611":520000}');
    expect(container.read(appSettingsProvider).salaryAnnualActualsJson,
        '{"2026":6050000}');

    await notifier.setSalaryMonthlyActualsJson('{"202611":530000}');
    await notifier.setSalaryAnnualActualsJson('{"2026":6100000}');
    expect(container.read(appSettingsProvider).salaryMonthlyActualsJson,
        '{"202611":530000}');
    expect(container.read(appSettingsProvider).salaryAnnualActualsJson,
        '{"2026":6100000}');
    final sp = await SharedPreferences.getInstance();
    expect(sp.getString(kSalaryMonthlyActualsKey), '{"202611":530000}');
    expect(sp.getString(kSalaryAnnualActualsKey), '{"2026":6100000}');

    // 解析回纯函数表。
    expect(
        salaryMonthlyActualsFromJson(
            container.read(appSettingsProvider).salaryMonthlyActualsJson),
        {202611: 530000});
    expect(
        salaryAnnualActualsFromJson(
            container.read(appSettingsProvider).salaryAnnualActualsJson),
        {2026: 6100000});
  });
}
