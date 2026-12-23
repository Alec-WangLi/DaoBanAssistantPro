// app/test/salary_tax_test.dart
//
// 社保 / 公积金分基数（Task 1.4）、年终奖单独计税与劳务报酬预扣（Task 1.5）
// 的纯函数边界与 finishSalary 接线。数字全为虚构。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/salary_calc.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_tax.dart';

DateTime _d(int y, int m, int day) => DateTime.utc(y, m, day);

bool _notStat(DateTime _) => false;
bool _notMake(DateTime _) => false;
bool _noSpan(DateTime _) => false;

SalaryResult _calc({
  required SalaryConfig config,
  required DateTime from,
  required DateTime to,
  List<int> priorGross = const [],
  List<int>? priorSocial,
  int? withheldSoFarCents,
}) {
  return salaryFor(
    config: config,
    from: from,
    to: to,
    isStatutory: _notStat,
    isMakeup: _notMake,
    isHolidaySpan: _noSpan,
    priorGross: priorGross,
    priorSocial: priorSocial,
    withheldSoFarCents: withheldSoFarCents,
  );
}

({List<int> priorGross, List<int> priorSocial, int withheld}) _ctx(
        SalaryConfig config, DateTime monthOf) =>
    taxContextForMonth(
      config: config,
      monthOf: monthOf,
      isStatutory: _notStat,
      isMakeup: _notMake,
      isHolidaySpan: _noSpan,
    );

void main() {
  setUp(() => L10n.locale = 'zh');

  group('Task 1.4 社保与公积金分基数', () {
    test('未设新字段：与旧行为一致，社保 / 公积金共用同一基数', () {
      const cfg = SalaryConfig(socialEnabled: true);
      expect(socialBaseCentsOf(cfg, 1000000), 1000000);
      expect(housingBaseCentsOf(cfg, 1000000), 1000000);
      final d = socialDeductionFor(cfg, 1000000);
      expect(d.baseCents, 1000000);
      expect(d.housingBaseCents, 1000000);
      expect(d.socialCents, 105000);
      expect(d.housingFundCents, 120000);
      expect(d.totalCents, 225000);
    });

    test('只设社保基数时公积金跟随同一基数', () {
      const cfg = SalaryConfig(
        socialEnabled: true,
        socialBaseMode: SocialBaseMode.manual,
        socialBaseManualCents: 600000,
      );
      final d = socialDeductionFor(cfg, 1000000);
      expect(d.baseCents, 600000);
      expect(d.housingBaseCents, 600000);
      expect(d.socialCents, 63000);
      expect(d.housingFundCents, 72000);
    });

    test('单独手填公积金基数：社保仍按自己的基数算', () {
      const cfg = SalaryConfig(
        socialEnabled: true,
        socialBaseMode: SocialBaseMode.manual,
        socialBaseManualCents: 600000,
        housingBaseManualCents: 800000,
      );
      expect(housingBaseCentsOf(cfg, 1000000), 800000);
      final d = socialDeductionFor(cfg, 1000000);
      expect(d.baseCents, 600000);
      expect(d.housingBaseCents, 800000);
      expect(d.socialCents, 63000);
      expect(d.housingFundCents, 96000);
    });

    test('公积金上下限：只夹公积金基数，不影响社保', () {
      const maxed = SalaryConfig(
        socialEnabled: true,
        housingBaseMaxCents: 500000,
      );
      final a = socialDeductionFor(maxed, 1000000);
      expect(a.baseCents, 1000000);
      expect(a.housingBaseCents, 500000);
      expect(a.housingFundCents, 60000);

      const floored = SalaryConfig(
        socialEnabled: true,
        housingBaseMinCents: 1200000,
      );
      final b = socialDeductionFor(floored, 1000000);
      expect(b.baseCents, 1000000);
      expect(b.housingBaseCents, 1200000);
      expect(b.housingFundCents, 144000);

      // 手填公积金基数也受公积金上下限夹。
      const manualClamped = SalaryConfig(
        socialEnabled: true,
        socialBaseMode: SocialBaseMode.manual,
        socialBaseManualCents: 400000,
        housingBaseManualCents: 900000,
        housingBaseMinCents: 300000,
        housingBaseMaxCents: 500000,
      );
      expect(housingBaseCentsOf(manualClamped, 1000000), 500000);
      // 手填公积金基数不受社保基数上限夹。
      const overSocialMax = SalaryConfig(
        socialEnabled: true,
        socialBaseMaxCents: 600000,
        housingBaseManualCents: 800000,
      );
      final c = socialDeductionFor(overSocialMax, 1000000);
      expect(c.baseCents, 600000);
      expect(c.housingBaseCents, 800000);
      expect(c.housingFundCents, 96000);

      // 没手填时取的是已夹过社保上下限的社保基数。
      const followSocial = SalaryConfig(
        socialEnabled: true,
        socialBaseMaxCents: 600000,
      );
      expect(housingBaseCentsOf(followSocial, 1000000), 600000);
    });

    test('manual 社保基数为 0 时回落用应发（留空 = 按应发）', () {
      const cfg = SalaryConfig(
        socialEnabled: true,
        socialBaseMode: SocialBaseMode.manual,
        socialBaseManualCents: 0,
        basicCents: 1000000,
      );
      expect(socialBaseCentsOf(cfg, 1000000), 1000000);
      final r = _calc(
        config: cfg,
        from: _d(2026, 1, 1),
        to: _d(2026, 1, 31),
      );
      expect(r.socialCents, 105000);
      expect(r.housingFundCents, 120000);
    });

    test('socialEnabled 关着：全 0（含公积金基数），不出扣款行', () {
      const cfg = SalaryConfig(
        basicCents: 1000000,
        socialBaseMode: SocialBaseMode.manual,
        socialBaseManualCents: 600000,
        housingBaseManualCents: 800000,
      );
      final d = socialDeductionFor(cfg, 1000000);
      expect(d.baseCents, 0);
      expect(d.housingBaseCents, 0);
      expect(d.socialCents, 0);
      expect(d.housingFundCents, 0);
      final r = _calc(
        config: cfg,
        from: _d(2026, 1, 1),
        to: _d(2026, 1, 31),
      );
      expect(r.socialCents, 0);
      expect(r.housingFundCents, 0);
      expect(r.lines.any((l) => l.label == L10n.salaryLineSocial), isFalse);
      expect(r.lines.any((l) => l.label == L10n.salaryLineHousingFund),
          isFalse);
    });

    test('finishSalary：社保 / 公积金明细行各用各自基数，计税合计两基数扣款', () {
      const cfg = SalaryConfig(
        basicCents: 1000000,
        socialEnabled: true,
        taxEnabled: true,
        socialBaseMode: SocialBaseMode.manual,
        socialBaseManualCents: 600000,
        housingBaseManualCents: 800000,
      );
      final r = _calc(
        config: cfg,
        from: _d(2026, 1, 1),
        to: _d(2026, 1, 31),
      );
      final social = r.lines.firstWhere((l) => l.label == L10n.salaryLineSocial);
      expect(social.amountCents, 63000);
      expect(social.detail, L10n.salarySocialDetail(600000));
      final housing =
          r.lines.firstWhere((l) => l.label == L10n.salaryLineHousingFund);
      expect(housing.amountCents, 96000);
      expect(housing.detail, L10n.salarySocialDetail(800000));
      // 应纳税所得额 = 10000 − 5000 − (630 + 960) = 3410 元 → 3% = 102.30 元。
      expect(r.taxCents, 10230);
      expect(r.netCents, 1000000 - 63000 - 96000 - 10230);
    });
  });

  group('Task 1.5 年终奖单独计税', () {
    test('yearEndBonusTaxCents：各档边界与速算扣除', () {
      expect(yearEndBonusTaxCents(0), 0);
      expect(yearEndBonusTaxCents(-100), 0);
      expect(yearEndBonusTaxCents(12000), 360, reason: '120 元 × 3% = 3.6 元');
      // ≤3000 元/月 → 3%：36000 元（3600000 分）仍在 3% 档。
      expect(yearEndBonusTaxCents(3600000), 108000);
      expect(yearEndBonusTaxCents(3600001), 339000);
      // ≤12000 元/月 → 10% / 210。
      expect(yearEndBonusTaxCents(14400000), 1419000);
      // ≤25000 元/月 → 20% / 1410。
      expect(yearEndBonusTaxCents(30000000), 5859000);
      // ≤35000 元/月 → 25% / 2660。
      expect(yearEndBonusTaxCents(42000000), 10234000);
      // ≤55000 元/月 → 30% / 4410。
      expect(yearEndBonusTaxCents(66000000), 19359000);
      // ≤80000 元/月 → 35% / 7160。
      expect(yearEndBonusTaxCents(96000000), 32884000);
      // >80000 元/月 → 45% / 15160。
      expect(yearEndBonusTaxCents(96000001), 41684000);
    });

    test('separate vs combined：当月税额差、明细行顺序、comprehensiveIncomeCents', () {
      const cfg = SalaryConfig(
        basicCents: 1000000,
        taxEnabled: true,
        yearEndBonuses: {202611: 6000000},
      );
      final combined = _calc(
        config: cfg,
        from: _d(2026, 11, 1),
        to: _d(2026, 11, 30),
      );
      // 并入综合所得：应发 70000 − 5000 = 65000 元 → 10% − 2520 = 3980 元。
      expect(combined.grossBeforeTaxCents, 7000000);
      expect(combined.taxCents, 398000);
      expect(combined.yearEndTaxCents, 0);
      expect(combined.comprehensiveIncomeCents, 7000000);
      expect(combined.warnings, contains(L10n.salaryWarnYearEndBonusTax));
      expect(combined.lines.any((l) => l.label == L10n.salaryLineYearEndTax),
          isFalse);

      final separate = _calc(
        config: cfg.copyWith(yearEndTaxMode: YearEndBonusTaxMode.separate),
        from: _d(2026, 11, 1),
        to: _d(2026, 11, 30),
      );
      // 综合所得：10000 − 5000 = 5000 元 → 150 元；年终奖单独：5790 元。
      expect(separate.grossBeforeTaxCents, 7000000);
      expect(separate.comprehensiveIncomeCents, 1000000);
      expect(separate.yearEndTaxCents, 579000);
      expect(separate.taxCents, 15000 + 579000);
      expect(separate.netCents, 7000000 - 594000);
      expect(separate.warnings, isNot(contains(L10n.salaryWarnYearEndBonusTax)));
      final taxIdx =
          separate.lines.indexWhere((l) => l.label == L10n.salaryLineTax);
      expect(taxIdx, isNonNegative);
      final taxLine = separate.lines[taxIdx];
      expect(taxLine.amountCents, 15000);
      expect(taxLine.isDeduction, isTrue);
      final yeLine = separate.lines[taxIdx + 1];
      expect(yeLine.label, L10n.salaryLineYearEndTax);
      expect(yeLine.amountCents, 579000);
      expect(yeLine.isDeduction, isTrue);
    });

    test('warning 只在 taxEnabled + 有年终奖 + combined 时挂；separate / 关个税不挂', () {
      const base = SalaryConfig(
        basicCents: 1000000,
        taxEnabled: true,
        yearEndBonuses: {202611: 300000},
      );
      final noTax = _calc(
        config: base.copyWith(taxEnabled: false),
        from: _d(2026, 11, 1),
        to: _d(2026, 11, 30),
      );
      expect(noTax.taxCents, 0);
      expect(noTax.yearEndTaxCents, 0);
      expect(noTax.warnings, isNot(contains(L10n.salaryWarnYearEndBonusTax)));
      final noBonus = _calc(
        config: base.copyWith(yearEndBonuses: const {}),
        from: _d(2026, 11, 1),
        to: _d(2026, 11, 30),
      );
      expect(noBonus.warnings, isNot(contains(L10n.salaryWarnYearEndBonusTax)));
      final sepNoTax = _calc(
        config: base.copyWith(
          taxEnabled: false,
          yearEndTaxMode: YearEndBonusTaxMode.separate,
        ),
        from: _d(2026, 11, 1),
        to: _d(2026, 11, 30),
      );
      expect(sepNoTax.yearEndTaxCents, 0);
      expect(sepNoTax.taxCents, 0);
      expect(sepNoTax.lines.any((l) => l.label == L10n.salaryLineYearEndTax),
          isFalse);
      // 没开个税时「单独计税」不生效：综合所得口径收入就是应发。
      expect(sepNoTax.grossBeforeTaxCents, 1300000);
      expect(sepNoTax.comprehensiveIncomeCents, sepNoTax.grossBeforeTaxCents);
    });

    test('单独计税 + 社保随应发：当月与跨月累计的社保都按实际实扣（含年终奖）', () {
      const cfg = SalaryConfig(
        basicCents: 1000000,
        socialEnabled: true,
        taxEnabled: true,
        yearEndTaxMode: YearEndBonusTaxMode.separate,
        yearEndBonuses: {202601: 6000000},
      );
      final jan = _calc(
        config: cfg,
        from: _d(2026, 1, 1),
        to: _d(2026, 1, 31),
      );
      // 应发 = 10000 + 60000 = 70000 元；社保 / 公积金按含年终奖的应发扣 22.5%。
      expect(jan.grossBeforeTaxCents, 7000000);
      expect(jan.socialCents, 735000, reason: '70000 × 10.5%');
      expect(jan.housingFundCents, 840000, reason: '70000 × 12%');
      expect(jan.comprehensiveIncomeCents, 1000000);
      // 综合所得 10000 − 5000 − 实际社保公积金 15750 < 0 → 工资个税 0；
      // 只有年终奖单独计税：60000 × 10% − 210 = 5790 元。
      expect(jan.taxCents, 579000);
      expect(jan.yearEndTaxCents, 579000);
      expect(jan.lines.any((l) => l.label == L10n.salaryLineTax), isFalse);
      expect(jan.lines.any((l) => l.label == L10n.salaryLineYearEndTax), isTrue);

      final ctx = _ctx(cfg, _d(2026, 2, 1));
      expect(ctx.priorGross, [1000000]);
      expect(ctx.priorSocial, [1575000],
          reason: '此前月份实际实扣的社保 + 公积金（按含年终奖应发）');
      expect(ctx.withheld, 0);

      final feb = _calc(
        config: cfg,
        from: _d(2026, 2, 1),
        to: _d(2026, 2, 28),
        priorGross: ctx.priorGross,
        priorSocial: ctx.priorSocial,
        withheldSoFarCents: ctx.withheld,
      );
      expect(feb.socialCents, 105000);
      expect(feb.housingFundCents, 120000);
      expect(feb.comprehensiveIncomeCents, 1000000);
      // 累计 20000 − 10000 − 15750 − 2250 < 0 → 0（不因少扣社保被误算成 82.5 元）。
      expect(feb.taxCents, 0);

      // manual 基数留空（0）回落应发，口径一致。
      final manual = cfg.copyWith(
        socialBaseMode: SocialBaseMode.manual,
        socialBaseManualCents: 0,
      );
      final janManual = _calc(
        config: manual,
        from: _d(2026, 1, 1),
        to: _d(2026, 1, 31),
      );
      expect(janManual.socialCents, 735000);
      expect(janManual.housingFundCents, 840000);
      expect(janManual.taxCents, 579000);

      // salaryForCalendarMonth 走完整上下文：2 月同样为 0。
      final febViaMonth = salaryForCalendarMonth(
        config: cfg,
        month: _d(2026, 2, 15),
        isStatutory: _notStat,
        isMakeup: _notMake,
        isHolidaySpan: _noSpan,
      );
      expect(febViaMonth.taxCents, 0);
    });

    test('单独计税跨月累计：此前月份按 comprehensiveIncomeCents 累计，不重复计税', () {
      const cfg = SalaryConfig(
        basicCents: 1000000,
        taxEnabled: true,
        yearEndTaxMode: YearEndBonusTaxMode.separate,
        yearEndBonuses: {202601: 6000000},
      );
      final jan = _calc(
        config: cfg,
        from: _d(2026, 1, 1),
        to: _d(2026, 1, 31),
      );
      expect(jan.comprehensiveIncomeCents, 1000000);
      expect(jan.taxCents, 15000 + 579000);
      expect(jan.yearEndTaxCents, 579000);

      final ctx = _ctx(cfg, _d(2026, 2, 1));
      expect(ctx.priorGross, [1000000], reason: '累计基数不含单独计税年终奖');
      expect(ctx.withheld, 15000, reason: '累计已预扣只含工资薪金部分');

      final feb = _calc(
        config: cfg,
        from: _d(2026, 2, 1),
        to: _d(2026, 2, 28),
        priorGross: ctx.priorGross,
        withheldSoFarCents: ctx.withheld,
      );
      // 累计应纳税所得额 = 20000 − 10000 = 10000 元 → 300 元 − 已预扣 150 元。
      expect(feb.taxCents, 15000);
      expect(feb.yearEndTaxCents, 0);
      expect(feb.comprehensiveIncomeCents, 1000000);

      // 年视图合计：应发含年终奖，累计基数与年终奖税单列。
      final sum = combineSalaryResults([jan, feb]);
      expect(sum.grossBeforeTaxCents, 8000000);
      expect(sum.comprehensiveIncomeCents, 2000000);
      expect(sum.yearEndTaxCents, 579000);
      expect(sum.taxCents, 15000 + 579000 + 15000);

      // combined 默认下累计基数仍等于应发，旧口径不变。
      final combinedCfg = cfg.copyWith(
          yearEndTaxMode: YearEndBonusTaxMode.combined);
      final combinedCtx = _ctx(combinedCfg, _d(2026, 2, 1));
      expect(combinedCtx.priorGross, [7000000]);
    });
  });

  group('Task 1.5 劳务报酬预扣', () {
    test('laborRemunerationTaxCents：800 / 4000 / 20000 / 50000 元边界', () {
      expect(laborRemunerationTaxCents(0), 0);
      expect(laborRemunerationTaxCents(-5), 0);
      expect(laborRemunerationTaxCents(80000), 0, reason: '单次 800 元不扣');
      expect(laborRemunerationTaxCents(81000), 200,
          reason: '(810 − 800) × 20% = 2 元');
      expect(laborRemunerationTaxCents(400000), 64000,
          reason: '(4000 − 800) × 20% = 640 元');
      expect(laborRemunerationTaxCents(400001), 64000);
      expect(laborRemunerationTaxCents(1000000), 160000,
          reason: '10000 × 80% × 20% = 1600 元');
      expect(laborRemunerationTaxCents(2500000), 400000,
          reason: '20000 × 80% × 20% = 4000 元');
      expect(laborRemunerationTaxCents(2500001), 400000);
      expect(laborRemunerationTaxCents(5000000), 1000000,
          reason: '40000 × 30% − 2000 = 10000 元');
      expect(laborRemunerationTaxCents(6250000), 1300000,
          reason: '50000 × 30% − 2000 = 13000 元');
      expect(laborRemunerationTaxCents(10000000), 2500000,
          reason: '80000 × 40% − 7000 = 25000 元');

      expect(laborRemunerationTaxableCents(80000), 0);
      expect(laborRemunerationTaxableCents(400000), 320000);
      expect(laborRemunerationTaxableCents(1000000), 800000);
    });

    test('monthlyTaxCents：labor 忽略此前月份与已预扣，不串累计预扣', () {
      const labor = SalaryConfig(
        taxEnabled: true,
        taxMode: SalaryIncomeTaxMode.labor,
      );
      expect(
        monthlyTaxCents(
          config: labor,
          grossBeforeTaxCents: 500000,
          priorGross: const [100000000],
          withheldSoFarCents: 99999999,
        ),
        80000,
        reason: '5000 × 80% = 4000 元 × 20% = 800 元；不串累计预扣',
      );
      expect(
        monthlyTaxCents(
          config: labor.copyWith(taxEnabled: false),
          grossBeforeTaxCents: 500000,
          priorGross: const [],
          withheldSoFarCents: 0,
        ),
        0,
      );
    });

    test('taxContextForMonth 对劳务报酬直接返回空上下文（月度不累计）', () {
      const labor = SalaryConfig(
        basicCents: 1000000,
        taxEnabled: true,
        taxMode: SalaryIncomeTaxMode.labor,
      );
      final ctx = _ctx(labor, _d(2026, 2, 1));
      expect(ctx.priorGross, isEmpty);
      expect(ctx.withheld, 0);
    });

    test('finishSalary：个税行走劳务报酬税额与 labor 明细；跨月不因 1 月收入变档', () {
      const labor = SalaryConfig(
        basicCents: 500000,
        taxEnabled: true,
        taxMode: SalaryIncomeTaxMode.labor,
      );
      final jan = _calc(
        config: labor,
        from: _d(2026, 1, 1),
        to: _d(2026, 1, 31),
      );
      final line = jan.lines.firstWhere((l) => l.label == L10n.salaryLineTax);
      expect(line.amountCents, 80000);
      expect(line.detail, L10n.salaryTaxDetailLabor(400000));
      expect(jan.taxCents, 80000);
      expect(jan.comprehensiveIncomeCents, 500000);

      final ctx = _ctx(labor, _d(2026, 2, 1));
      final feb = _calc(
        config: labor,
        from: _d(2026, 2, 1),
        to: _d(2026, 2, 28),
        priorGross: ctx.priorGross,
        withheldSoFarCents: ctx.withheld,
      );
      expect(feb.taxCents, 80000, reason: '2 月按当月收入单独预扣，不累计变档');
      // 工资薪金口径的明细文案不变。
      const wage = SalaryConfig(basicCents: 1000000, taxEnabled: true);
      final w = _calc(config: wage, from: _d(2026, 1, 1), to: _d(2026, 1, 31));
      final wLine = w.lines.firstWhere((l) => l.label == L10n.salaryLineTax);
      expect(wLine.detail, L10n.salaryTaxDetail(500000));
    });
  });
}
