// app/test/salary_templates_test.dart
//
// 工资模板预设（批次 1 Task 1.2）：四套模板的结构性默认、用工性质分叉、
// 金额字段不被改动、切模板能复位、默认勾项全部合法。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_items.dart';
import 'package:shiftassistantpro/domain/salary_templates.dart';

void main() {
  group('applySalaryTemplate 四套模板', () {
    test('standard：月薪 + 标准工时 + 社保个税开 + 手填基数 + 工资薪金', () {
      final c = applySalaryTemplate(const SalaryConfig(), 'standard');
      expect(c.templateId, 'standard');
      expect(c.mode, SalaryPayMode.monthly);
      expect(c.employmentType, SalaryEmploymentType.none);
      expect(c.comprehensive, isFalse);
      expect(c.monthlyStandardMode, MonthlyStandardMode.fixed);
      expect(c.overtimeBaseMode, OvertimeBaseMode.basic);
      expect(c.holidayTotalMode, isFalse);
      expect(c.socialEnabled, isTrue);
      expect(c.socialBaseMode, SocialBaseMode.manual);
      expect(c.taxEnabled, isTrue);
      expect(c.taxMode, SalaryIncomeTaxMode.wage);
      expect(c.yearEndTaxMode, YearEndBonusTaxMode.combined);
    });

    test('timed：时薪 + 三用工性质（nonce → partTime；dispatch 开社保；gig 劳务报酬）', () {
      final none = applySalaryTemplate(const SalaryConfig(), 'timed');
      expect(none.templateId, 'timed');
      expect(none.mode, SalaryPayMode.hourly);
      expect(none.employmentType, SalaryEmploymentType.partTime,
          reason: '非法/未传用工性质按非全日制');
      expect(none.comprehensive, isFalse);
      expect(none.monthlyStandardMode, MonthlyStandardMode.fixed);
      expect(none.overtimeBaseMode, OvertimeBaseMode.basic);
      expect(none.holidayTotalMode, isFalse);
      expect(none.socialEnabled, isFalse);
      expect(none.socialBaseMode, SocialBaseMode.manual);
      expect(none.taxEnabled, isTrue);
      expect(none.taxMode, SalaryIncomeTaxMode.wage);
      expect(none.yearEndTaxMode, YearEndBonusTaxMode.combined);

      final part = applySalaryTemplate(const SalaryConfig(), 'timed',
          employment: SalaryEmploymentType.partTime);
      expect(part.employmentType, SalaryEmploymentType.partTime);
      expect(part.socialEnabled, isFalse);
      expect(part.taxMode, SalaryIncomeTaxMode.wage);

      final dispatch = applySalaryTemplate(const SalaryConfig(), 'timed',
          employment: SalaryEmploymentType.dispatch);
      expect(dispatch.employmentType, SalaryEmploymentType.dispatch);
      expect(dispatch.socialEnabled, isTrue);
      expect(dispatch.taxMode, SalaryIncomeTaxMode.wage);

      final gig = applySalaryTemplate(const SalaryConfig(), 'timed',
          employment: SalaryEmploymentType.gig);
      expect(gig.employmentType, SalaryEmploymentType.gig);
      expect(gig.socialEnabled, isFalse);
      expect(gig.taxMode, SalaryIncomeTaxMode.labor);
    });

    test('comprehensive：月薪 + 综合工时 + 按法定工作日算月标准', () {
      final c = applySalaryTemplate(const SalaryConfig(), 'comprehensive');
      expect(c.templateId, 'comprehensive');
      expect(c.mode, SalaryPayMode.monthly);
      expect(c.employmentType, SalaryEmploymentType.none);
      expect(c.comprehensive, isTrue);
      expect(c.monthlyStandardMode, MonthlyStandardMode.statutoryWorkdays);
      expect(c.overtimeBaseMode, OvertimeBaseMode.basic);
      expect(c.holidayTotalMode, isFalse);
      expect(c.socialEnabled, isTrue);
      expect(c.socialBaseMode, SocialBaseMode.manual);
      expect(c.taxEnabled, isTrue);
      expect(c.taxMode, SalaryIncomeTaxMode.wage);
      expect(c.yearEndTaxMode, YearEndBonusTaxMode.combined);
    });

    test('performance：月薪 + 标准工时 + 社保个税开', () {
      final c = applySalaryTemplate(const SalaryConfig(), 'performance');
      expect(c.templateId, 'performance');
      expect(c.mode, SalaryPayMode.monthly);
      expect(c.employmentType, SalaryEmploymentType.none);
      expect(c.comprehensive, isFalse);
      expect(c.monthlyStandardMode, MonthlyStandardMode.fixed);
      expect(c.overtimeBaseMode, OvertimeBaseMode.basic);
      expect(c.holidayTotalMode, isFalse);
      expect(c.socialEnabled, isTrue);
      expect(c.socialBaseMode, SocialBaseMode.manual);
      expect(c.taxEnabled, isTrue);
      expect(c.taxMode, SalaryIncomeTaxMode.wage);
      expect(c.yearEndTaxMode, YearEndBonusTaxMode.combined);
    });
  });

  group('applySalaryTemplate 的保留与复位', () {
    const rich = SalaryConfig(
      name: '张三',
      basicCents: 500000,
      fixedCents: 80000,
      bonusCents: 60000,
      otherAllowanceCents: 10000,
      otherAddCents: 5000,
      otherDeductCents: 3000,
      hourlyRateCents: 3000,
      dailyRateCents: 30000,
      nightAllowanceCents: 7000,
      socialBaseManualCents: 600000,
      housingBaseManualCents: 550000,
      housingBaseMinCents: 200000,
      housingBaseMaxCents: 900000,
      payday: 15,
      monthAdjustments: {202611: 4000},
      monthlyBonusOverrides: {202612: 50000},
      yearEndBonuses: {202612: 300000},
      customAddItems: [
        SalaryCustomItem(id: 'a', label: '岗位工资', amountCents: 80000),
      ],
      customDeductItems: [
        SalaryCustomItem(id: 'c', label: '宿舍费', amountCents: 15000),
      ],
    );

    test('不改任何金额字段，保留姓名 / 发薪日 / 三张按月表 / 自定义项', () {
      for (final id in kSalaryTemplateIds) {
        final c = applySalaryTemplate(rich, id);
        expect(c.basicCents, 500000, reason: id);
        expect(c.fixedCents, 80000, reason: id);
        expect(c.bonusCents, 60000, reason: id);
        expect(c.otherAllowanceCents, 10000, reason: id);
        expect(c.otherAddCents, 5000, reason: id);
        expect(c.otherDeductCents, 3000, reason: id);
        expect(c.hourlyRateCents, 3000, reason: id);
        expect(c.dailyRateCents, 30000, reason: id);
        expect(c.nightAllowanceCents, 7000, reason: id);
        expect(c.socialBaseManualCents, 600000, reason: id);
        expect(c.housingBaseManualCents, 550000, reason: id);
        expect(c.housingBaseMinCents, 200000, reason: id);
        expect(c.housingBaseMaxCents, 900000, reason: id);
        expect(c.name, '张三', reason: id);
        expect(c.payday, 15, reason: id);
        expect(c.monthAdjustments, {202611: 4000}, reason: id);
        expect(c.monthlyBonusOverrides, {202612: 50000}, reason: id);
        expect(c.yearEndBonuses, {202612: 300000}, reason: id);
        expect(c.customAddItems, rich.customAddItems, reason: id);
        expect(c.customDeductItems, rich.customDeductItems, reason: id);
      }
    });

    test('切模板能复位：综合工时 / 劳务报酬 / 用工性质 / 节假日口径都回到模板默认', () {
      final comprehensive = applySalaryTemplate(
          rich.copyWith(
            comprehensive: true,
            monthlyStandardMode: MonthlyStandardMode.statutoryWorkdays,
            holidayTotalMode: true,
            overtimeBaseMode: OvertimeBaseMode.custom,
            overtimeBaseCustomCents: 500000,
            socialBaseMode: SocialBaseMode.gross,
            taxEnabled: false,
            socialEnabled: false,
            taxMode: SalaryIncomeTaxMode.labor,
            yearEndTaxMode: YearEndBonusTaxMode.separate,
            employmentType: SalaryEmploymentType.gig,
          ),
          'comprehensive');
      expect(comprehensive.comprehensive, isTrue);
      // 切到 standard：综合工时、月标准口径、节假日口径全部复位。
      final standard = applySalaryTemplate(comprehensive, 'standard');
      expect(standard.templateId, 'standard');
      expect(standard.comprehensive, isFalse);
      expect(standard.monthlyStandardMode, MonthlyStandardMode.fixed);
      expect(standard.holidayTotalMode, isFalse);
      expect(standard.overtimeBaseMode, OvertimeBaseMode.basic);
      expect(standard.socialBaseMode, SocialBaseMode.manual);
      expect(standard.socialEnabled, isTrue);
      expect(standard.taxEnabled, isTrue);
      expect(standard.taxMode, SalaryIncomeTaxMode.wage);
      expect(standard.employmentType, SalaryEmploymentType.none);
      expect(standard.yearEndTaxMode, YearEndBonusTaxMode.combined);
      // 切到 timed（gig）：employmentType / taxMode 跟着入参走。
      final timed = applySalaryTemplate(comprehensive, 'timed',
          employment: SalaryEmploymentType.gig);
      expect(timed.comprehensive, isFalse);
      expect(timed.mode, SalaryPayMode.hourly);
      expect(timed.employmentType, SalaryEmploymentType.gig);
      expect(timed.taxMode, SalaryIncomeTaxMode.labor);
      expect(timed.socialEnabled, isFalse);
      // 再切回 standard：gig 的劳务报酬 / 用工性质复位。
      final back = applySalaryTemplate(timed, 'standard');
      expect(back.mode, SalaryPayMode.monthly);
      expect(back.employmentType, SalaryEmploymentType.none);
      expect(back.taxMode, SalaryIncomeTaxMode.wage);
    });

    test('未知 templateId 原样返回（金额与结构都不动）', () {
      final c = applySalaryTemplate(rich, 'nope');
      expect(c, rich);
      expect(applySalaryTemplate(rich, ''), rich);
    });

    test('shownItems 随模板与用工性质复位，且是可增长副本', () {
      final standard = applySalaryTemplate(
          rich.copyWith(shownItems: const ['hours']), 'standard');
      expect(standard.shownItems, defaultShownItemsFor('standard'));
      standard.shownItems.add('hours');
      expect(standard.shownItems, contains('hours'));
      final timed = applySalaryTemplate(rich, 'timed',
          employment: SalaryEmploymentType.gig);
      expect(timed.shownItems,
          defaultShownItemsFor('timed', employment: SalaryEmploymentType.gig));
      timed.shownItems.remove('night');
      expect(timed.shownItems, isNot(contains('night')));
    });
  });

  group('defaultShownItemsFor', () {
    test('四套模板 + timed 三用工性质，全部 id 在 kSalaryItemIds 内', () {
      expect(defaultShownItemsFor('standard'), [
        'fixed', 'bonus', 'allowance', 'night', 'overtime', 'leave', 'social',
        'tax',
      ]);
      final part = defaultShownItemsFor('timed');
      expect(part, ['night', 'tax', 'customAdd', 'customDeduct', 'monthAdjust']);
      expect(
          defaultShownItemsFor('timed',
              employment: SalaryEmploymentType.partTime),
          part);
      expect(
          defaultShownItemsFor('timed',
              employment: SalaryEmploymentType.gig),
          part);
      expect(
          defaultShownItemsFor('timed',
              employment: SalaryEmploymentType.dispatch),
          ['night', 'tax', 'customAdd', 'customDeduct', 'monthAdjust', 'social']);
      expect(defaultShownItemsFor('comprehensive'), [
        'fixed', 'bonus', 'night', 'overtime', 'hours', 'leave', 'social', 'tax',
      ]);
      expect(defaultShownItemsFor('performance'), [
        'fixed', 'bonus', 'night', 'overtime', 'leave', 'social', 'tax',
        'customAdd',
      ]);
      for (final id in kSalaryTemplateIds) {
        for (final emp in SalaryEmploymentType.values) {
          for (final item
              in defaultShownItemsFor(id, employment: emp)) {
            expect(kSalaryItemIds, contains(item),
                reason: '$id/$emp 出现了未知勾项 $item');
          }
        }
      }
      // 返回值是可增长副本，UI 就地 add / remove 不应抛 UnsupportedError。
      final growable = defaultShownItemsFor('timed');
      growable.add('hours');
      expect(growable, contains('hours'));
      final unknown = defaultShownItemsFor('nope');
      unknown.add('fixed');
      expect(unknown, ['fixed']);
    });

    test('未知模板 → 空表', () {
      expect(defaultShownItemsFor('nope'), isEmpty);
      expect(defaultShownItemsFor(''), isEmpty);
    });
  });
}
