// app/test/salary_custom_items_test.dart
//
// 自定义加 / 减项接入 finishSalary（批次 1 Task 1.3）：四种计薪方式都进
// 应发 / 到手与明细行，顺序固定，年视图合计正确，无自定义项时输出不变。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/piece_work.dart';
import 'package:shiftassistantpro/domain/salary_calc.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_items.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';

DateTime _d(int y, int m, int day) => DateTime.utc(y, m, day);
int _n(int y, int m, int day) => dayNumber(_d(y, m, day));

SalaryResult _calc({
  required SalaryConfig config,
  required DateTime from,
  required DateTime to,
  Map<int, Map<int, DayExtra>> extras = const {},
  List<PieceEntry> pieceEntries = const [],
}) {
  return salaryFor(
    config: config,
    from: from,
    to: to,
    extras: extras,
    isStatutory: (_) => false,
    isMakeup: (_) => false,
    isHolidaySpan: (_) => false,
    pieceEntries: pieceEntries,
  );
}

void main() {
  setUp(() => L10n.locale = 'zh');

  const addItems = [
    SalaryCustomItem(id: 'a', label: '岗位工资', amountCents: 80000),
    SalaryCustomItem(id: 'b', label: '全勤奖', amountCents: 20000),
  ];
  const deductItems = [
    SalaryCustomItem(id: 'c', label: '宿舍费', amountCents: 15000),
  ];

  test('月薪：两加一减的顺序 / 标签 / 金额 / 应发 / 到手 / 汇总字段', () {
    final cfg = const SalaryConfig(
      basicCents: 500000,
      otherAddCents: 5000,
      otherDeductCents: 3000,
      monthAdjustments: {202601: 2000},
      customAddItems: addItems,
      customDeductItems: deductItems,
    );
    final r = _calc(
      config: cfg,
      from: _d(2026, 1, 1),
      to: _d(2026, 1, 31),
    );
    expect(r.lines.map((l) => l.label).toList(), [
      L10n.salaryLineBasic,
      L10n.salaryLineOtherAdd,
      '岗位工资',
      '全勤奖',
      L10n.salaryLineBackPay,
      L10n.salaryLineOtherDeduct,
      '宿舍费',
    ]);
    final post = r.lines.firstWhere((l) => l.label == '岗位工资');
    expect(post.amountCents, 80000);
    expect(post.isDeduction, isFalse);
    expect(post.detail, isNull);
    final full = r.lines.firstWhere((l) => l.label == '全勤奖');
    expect(full.amountCents, 20000);
    expect(full.isDeduction, isFalse);
    final dorm = r.lines.firstWhere((l) => l.label == '宿舍费');
    expect(dorm.amountCents, 15000);
    expect(dorm.isDeduction, isTrue);

    // 应发 = 5000 + 其他加项 50 + 自定义加项 1000 + 补发 20 = 6070 元。
    expect(r.grossBeforeTaxCents, 607000);
    // 到手 = 6070 − 其他扣项 30 − 自定义减项 150 = 5890 元。
    expect(r.netCents, 589000);
    expect(r.otherAddCents, 105000);
    expect(r.otherDeductCents, 18000);
    expect(r.hasDeductions, isTrue);
  });

  test('自定义加项进计税与社保基数；自定义减项只从税后到手扣、不减税', () {
    const base = SalaryConfig(
      basicCents: 1000000,
      socialEnabled: true,
      taxEnabled: true,
      customAddItems: [
        SalaryCustomItem(id: 'a', label: '岗位工资', amountCents: 200000),
      ],
    );
    final r = _calc(
      config: base,
      from: _d(2026, 1, 1),
      to: _d(2026, 1, 31),
    );
    // 应发 = 10000 + 2000 = 12000 元；社保基数跟着应发走。
    expect(r.grossBeforeTaxCents, 1200000);
    expect(r.socialCents, 126000, reason: '12000 × 10.5%');
    expect(r.housingFundCents, 144000, reason: '12000 × 12%');
    // 应纳税所得额 = 12000 − 5000 − 2700 = 4300 元 → 3% = 129 元。
    expect(r.taxCents, 12900);
    expect(r.netCents, 1200000 - 270000 - 12900);

    final withDeduct = _calc(
      config: base.copyWith(customDeductItems: deductItems),
      from: _d(2026, 1, 1),
      to: _d(2026, 1, 31),
    );
    expect(withDeduct.grossBeforeTaxCents, 1200000,
        reason: '自定义减项是税后扣，不进应发');
    expect(withDeduct.taxCents, 12900, reason: '自定义减项不减税');
    expect(withDeduct.netCents, r.netCents - 15000);
    expect(withDeduct.otherDeductCents, 15000);
  });

  test('时薪制：自定义加 / 减项同样出行', () {
    const cfg = SalaryConfig(
      mode: SalaryPayMode.hourly,
      hourlyRateCents: 3000,
      customAddItems: addItems,
      customDeductItems: deductItems,
    );
    final r = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      extras: {
        _n(2026, 11, 2): {0: const DayExtra(overtimeMinutes: 480)},
      },
    );
    expect(r.lines.map((l) => l.label).toList(),
        [L10n.salaryLineHourlyPay, '岗位工资', '全勤奖', '宿舍费']);
    // 8h × 30 元 = 240 元 + 自定义加项 1000 元。
    expect(r.grossBeforeTaxCents, 24000 + 100000);
    expect(r.netCents, 124000 - 15000);
    expect(r.otherAddCents, 100000);
    expect(r.otherDeductCents, 15000);
  });

  test('日薪制：自定义加 / 减项同样出行', () {
    const cfg = SalaryConfig(
      mode: SalaryPayMode.daily,
      dailyRateCents: 30000,
      customAddItems: [
        SalaryCustomItem(id: 'a', label: '交通补贴', amountCents: 10000),
      ],
      customDeductItems: [
        SalaryCustomItem(id: 'c', label: '水电费', amountCents: 5000),
      ],
    );
    final r = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      extras: {
        _n(2026, 11, 2): {0: const DayExtra(overtimeMinutes: 480)},
      },
    );
    expect(r.lines.map((l) => l.label).toList(),
        [L10n.salaryLineDailyPay, '交通补贴', '水电费']);
    expect(r.grossBeforeTaxCents, 40000);
    expect(r.netCents, 35000);
    expect(r.otherAddCents, 10000);
    expect(r.otherDeductCents, 5000);
  });

  test('计件制：自定义加 / 减项同样出行', () {
    const cfg = SalaryConfig(
      mode: SalaryPayMode.piece,
      customAddItems: [
        SalaryCustomItem(id: 'a', label: '岗位工资', amountCents: 5000),
      ],
      customDeductItems: [
        SalaryCustomItem(id: 'c', label: '宿舍费', amountCents: 2000),
      ],
    );
    final r = _calc(
      config: cfg,
      from: _d(2026, 11, 1),
      to: _d(2026, 11, 30),
      pieceEntries: [
        PieceEntry(
            day: _n(2026, 11, 2),
            processName: '车缝',
            unitPriceCents: 250,
            count: 100),
      ],
    );
    expect(r.lines.map((l) => l.label).toList(), ['车缝', '岗位工资', '宿舍费']);
    expect(r.grossBeforeTaxCents, 25000 + 5000);
    expect(r.netCents, 30000 - 2000);
    expect(r.otherAddCents, 5000);
    expect(r.otherDeductCents, 2000);
  });

  test('年视图 combineSalaryResults：跨月合计 otherAdd / otherDeduct，同名行合并', () {
    const cfg = SalaryConfig(
      basicCents: 100000,
      customAddItems: [
        SalaryCustomItem(id: 'a', label: '岗位工资', amountCents: 10000),
      ],
      customDeductItems: [
        SalaryCustomItem(id: 'c', label: '宿舍费', amountCents: 5000),
      ],
    );
    final jan = _calc(config: cfg, from: _d(2026, 1, 1), to: _d(2026, 1, 31));
    final feb = _calc(config: cfg, from: _d(2026, 2, 1), to: _d(2026, 2, 28));
    expect(jan.otherAddCents, 10000);
    expect(jan.otherDeductCents, 5000);

    final sum = combineSalaryResults([jan, feb]);
    expect(sum.otherAddCents, 20000);
    expect(sum.otherDeductCents, 10000);
    expect(sum.grossBeforeTaxCents, 220000);
    expect(sum.netCents, 210000);
    final adds =
        sum.lines.where((l) => l.label == '岗位工资').toList();
    expect(adds, hasLength(1));
    expect(adds.single.amountCents, 20000);
    expect(adds.single.isDeduction, isFalse);
    final deducts = sum.lines.where((l) => l.label == '宿舍费').toList();
    expect(deducts, hasLength(1));
    expect(deducts.single.amountCents, 10000);
    expect(deducts.single.isDeduction, isTrue);
  });

  test('自定义项名称按字素簇截断：第 40 个是代理对也不劈开', () {
    final label = '${'a' * 39}😀tail';
    final fromJson = salaryCustomItemsFromJson([
      {'id': 'x', 'label': label, 'amountCents': 100},
    ]);
    expect(fromJson.single.label, '${'a' * 39}😀');
    expect(fromJson.single.label.runes.last, 0x1F600);
    final normalized = normalizeSalaryCustomItems([
      SalaryCustomItem(id: 'x', label: label, amountCents: 100),
    ]);
    expect(normalized.single.label, '${'a' * 39}😀');
  });

  test('无自定义项时输出与旧行为逐字段一致（不新增明细行）', () {
    const cfg = SalaryConfig(basicCents: 435000);
    final r = _calc(config: cfg, from: _d(2026, 1, 1), to: _d(2026, 1, 31));
    expect(r.lines.map((l) => l.label).toList(), [L10n.salaryLineBasic]);
    expect(r.grossBeforeTaxCents, 435000);
    expect(r.netCents, 435000);
    expect(r.otherAddCents, 0);
    expect(r.otherDeductCents, 0);
    expect(r.hasDeductions, isFalse);
    expect(r.comprehensiveIncomeCents, 435000);
    expect(r.yearEndTaxCents, 0);
  });
}
