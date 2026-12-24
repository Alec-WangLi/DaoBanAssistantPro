// app/test/salary_template_ui_test.dart
//
// 工资通用模板 UI 层（批次 2）：模板向导 3 步（4 模板 + 工厂计时三用工性质 /
// 取消不改配置 / 综合工时须获批 / 预览与空态入口）、模板布局设置页（勾项显隐
// 与保值、高级折叠、自定义加减项增删、新字段保存、AI 应用保留新字段）、旧配置
// 布局不变与入口卡。全部数字虚构。
import 'dart:convert';

import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_items.dart';
import 'package:shiftassistantpro/domain/salary_model.dart';
import 'package:shiftassistantpro/domain/salary_templates.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/features/salary/salary_cards.dart';
import 'package:shiftassistantpro/features/salary/salary_entry_card.dart';
import 'package:shiftassistantpro/features/salary/salary_settings_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_template_wizard.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/fixed_clock.dart';
import 'support/salary_test_support.dart';
import 'support/plugin_channels.dart';

void main() {
  useFixedNow();

  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() {
    L10n.locale = 'zh';
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
    });
  });

  // ── 向导 3 步：4 模板 + 工厂计时三用工性质 ────────────────────────────────

  testWidgets('向导：标准月薪 → 填基本工资 → 预览 → 保存写 prefs', (tester) async {
    final db = await seededDb();
    await pumpSalary(tester, db);
    expect(find.byKey(const Key('salary-template-start')), findsOneWidget);
    await tapSalary(tester, find.byKey(const Key('salary-template-start')));
    expect(find.byType(SalaryTemplateWizardScreen), findsOneWidget);
    expect(find.text(L10n.salaryWizardStep(1)), findsOneWidget);

    await tapSalary(tester, find.byKey(const Key('salary-wizard-template-standard')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    expect(find.text(L10n.salaryWizardStep(2)), findsOneWidget);
    expect(find.text(L10n.salaryWizardStep2Hint), findsOneWidget);

    await enterSalary(tester, const Key('salary-wizard-basic'), '5000');
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    expect(find.text(L10n.salaryWizardStep(3)), findsOneWidget);
    expect(find.byKey(const Key('salary-wizard-preview-gross')), findsOneWidget);
    final grossText =
        tester.widget<Text>(find.byKey(const Key('salary-wizard-preview-gross'))).data!;
    expect(grossText, isNot('—'));
    expect(grossText, contains('¥'));

    await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
    expect(find.byType(SalaryTemplateWizardScreen), findsNothing);
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.templateId, 'standard');
    expect(cfg.mode, SalaryPayMode.monthly);
    expect(cfg.basicCents, 500000);
    expect(cfg.comprehensive, isFalse);
    expect(cfg.socialEnabled, isTrue);
    expect(cfg.taxEnabled, isTrue);
    expect(cfg.taxMode, SalaryIncomeTaxMode.wage);
    expect(cfg.yearEndTaxMode, YearEndBonusTaxMode.combined);
    expect(cfg.shownItems, defaultShownItemsFor('standard'));
    await disposeSalary(tester);
  });

  testWidgets('向导：工厂计时 × 三用工性质（社保与个税口径随用工性质切换）',
      (tester) async {
    final cases = <SalaryEmploymentType>[
      SalaryEmploymentType.partTime,
      SalaryEmploymentType.dispatch,
      SalaryEmploymentType.gig,
    ];
    for (final emp in cases) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        kSupporterUnlockedKey: true,
        kSalaryEnabledKey: true,
      });
      final db = await blankDb();
      await pumpSalary(tester, db);
      await tapSalary(tester, find.byKey(const Key('salary-template-start')));
      await tapSalary(tester, find.byKey(const Key('salary-wizard-template-timed')));
      await tapSalary(
          tester, find.byKey(Key('salary-wizard-employment-${emp.name}')));
      await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
      expect(find.byKey(const Key('salary-wizard-hourly')), findsOneWidget);
      await enterSalary(tester, const Key('salary-wizard-hourly'), '30');
      await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
      // 没有排班 → 如实提示。
      expect(find.text(L10n.salaryWizardNoSchedule), findsOneWidget);
      await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
      final sp = await SharedPreferences.getInstance();
      final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
      expect(cfg.templateId, 'timed');
      expect(cfg.employmentType, emp);
      expect(cfg.mode, SalaryPayMode.hourly);
      expect(cfg.hourlyRateCents, 3000);
      expect(cfg.socialEnabled, emp == SalaryEmploymentType.dispatch);
      expect(cfg.taxMode,
          emp == SalaryEmploymentType.gig
              ? SalaryIncomeTaxMode.labor
              : SalaryIncomeTaxMode.wage);
      expect(cfg.shownItems.toSet(),
          defaultShownItemsFor('timed', employment: emp).toSet());
      await disposeSalary(tester);
    }
  });

  testWidgets('向导：综合工时须勾「单位已获批」才能下一步', (tester) async {
    final db = await emptyDb();
    await pumpSalary(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-template-start')));
    await tapSalary(
        tester, find.byKey(const Key('salary-wizard-template-comprehensive')));
    expect(find.text(L10n.salaryWizardStep(1)), findsOneWidget);
    await tester.tap(find.byKey(const Key('salary-wizard-next')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.salaryWizardStep(1)), findsOneWidget,
        reason: '未获批时下一步禁用，停在选模板');

    await tapSalary(tester, find.byKey(const Key('salary-wizard-approved')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    expect(find.text(L10n.salaryWizardStep(2)), findsOneWidget);
    await enterSalary(tester, const Key('salary-wizard-basic'), '4500');
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.templateId, 'comprehensive');
    expect(cfg.comprehensive, isTrue);
    expect(cfg.monthlyStandardMode, MonthlyStandardMode.statutoryWorkdays);
    expect(cfg.basicCents, 450000);
    expect(cfg.shownItems, defaultShownItemsFor('comprehensive'));
    await disposeSalary(tester);
  });

  testWidgets('向导：绩效+津贴 → 基本工资 + 绩效保存', (tester) async {
    final db = await emptyDb();
    await pumpSalary(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-template-start')));
    await tapSalary(
        tester, find.byKey(const Key('salary-wizard-template-performance')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await enterSalary(tester, const Key('salary-wizard-basic'), '4000');
    await enterSalary(tester, const Key('salary-wizard-bonus'), '800');
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.templateId, 'performance');
    expect(cfg.basicCents, 400000);
    expect(cfg.bonusCents, 80000);
    expect(cfg.shownItems, defaultShownItemsFor('performance'));
    await disposeSalary(tester);
  });

  testWidgets('向导：最少填 1 项才让下一步；取消 / 返回不改配置', (tester) async {
    final db = await emptyDb();
    await pumpSalary(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-template-start')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-template-standard')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    // 金额全空 → 留在第 2 步并提示。
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    expect(find.text(L10n.salaryWizardStep(2)), findsOneWidget);
    expect(find.text(L10n.salaryWizardFillOne), findsOneWidget);
    // 返回第 1 步再取消：prefs 不变。
    await tapSalary(tester, find.byKey(const Key('salary-wizard-back')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-cancel')));
    expect(find.byType(SalaryTemplateWizardScreen), findsNothing);
    var sp = await SharedPreferences.getInstance();
    expect(sp.getString(kSalaryConfigKey), isNull);

    // 再进一次：走到第 3 步后用返回键退出，同样不写 prefs。
    await tapSalary(tester, find.byKey(const Key('salary-template-start')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-template-standard')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await enterSalary(tester, const Key('salary-wizard-basic'), '5000');
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    expect(find.byKey(const Key('salary-wizard-save')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    sp = await SharedPreferences.getInstance();
    expect(sp.getString(kSalaryConfigKey), isNull);
    await disposeSalary(tester);
  });

  // ── 设置页：旧配置布局不变 + 入口卡 ──────────────────────────────────────

  testWidgets('旧配置：老字段与布局原样，只多一张模板入口卡', (tester) async {
    final cfg = const SalaryConfig(basicCents: 500000, fixedCents: 30000);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    expect(find.byKey(const Key('salary-template-entry')), findsOneWidget);
    expect(find.byKey(const Key('salary-settings-template-start')),
        findsOneWidget);
    expect(find.byKey(const Key('salary-items-card')), findsNothing);
    expect(find.byKey(const Key('salary-advanced-card')), findsNothing);
    expect(find.byKey(const Key('salary-field-basic')), findsOneWidget);
    expect(find.byKey(const Key('salary-field-fixed')), findsOneWidget);
    expect(find.byKey(const Key('salary-field-otherAllowance')),
        findsOneWidget);
    expect(find.byKey(const Key('salary-field-otherAdd')), findsOneWidget);
    await disposeSalary(tester);
  });

  testWidgets('旧配置点入口卡 → 选模板完成后关闭设置页并保存模板', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey:
          jsonEncode(const SalaryConfig(basicCents: 500000).toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(
        tester, find.byKey(const Key('salary-settings-template-start')));
    expect(find.byType(SalaryTemplateWizardScreen), findsOneWidget);
    await tapSalary(tester, find.byKey(const Key('salary-wizard-template-standard')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
    expect(find.byType(SalarySettingsScreen), findsNothing);
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.templateId, 'standard');
    expect(cfg.basicCents, 500000, reason: '模板向导保留已填金额');
    await disposeSalary(tester);
  });

  // ── 设置页：模板布局 ─────────────────────────────────────────────────────

  testWidgets('模板布局：核心字段常显、勾项卡与高级折叠默认收起', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey:
          jsonEncode(templateConfig('standard').toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    expect(find.byKey(const Key('salary-template-card')), findsOneWidget);
    expect(find.text(L10n.salaryTemplateName('standard')), findsOneWidget);
    expect(find.byKey(const Key('salary-items-card')), findsOneWidget);
    expect(find.byKey(const Key('salary-field-basic')), findsOneWidget);
    expect(find.byKey(const Key('salary-ot-base-basic')), findsOneWidget);
    // 高级字段默认收起。
    expect(find.byKey(const Key('salary-field-monthDays')), findsNothing);
    await tapSalary(tester, find.byKey(const Key('salary-advanced-toggle')));
    expect(find.byKey(const Key('salary-field-monthDays')), findsOneWidget);
    expect(find.byKey(const Key('salary-field-leavePersonal')),
        findsOneWidget);
    expect(find.byKey(const Key('salary-field-otherAdd')), findsOneWidget);
    await tapSalary(tester, find.byKey(const Key('salary-advanced-toggle')));
    expect(find.byKey(const Key('salary-field-monthDays')), findsNothing);
    await disposeSalary(tester);
  });

  testWidgets('勾项显隐：取消勾选的分区不渲染，但金额保值且保存写回 shownItems',
      (tester) async {
    final cfg = templateConfig('standard');
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    expect(find.byKey(const Key('salary-field-fixed')), findsOneWidget);
    expect(find.byKey(const Key('salary-field-night')), findsOneWidget);

    // 取消「固定补贴」：分区消失，金额仍在配置里。
    await tapSalary(tester, find.byKey(const Key('salary-item-fixed')));
    expect(find.byKey(const Key('salary-field-fixed')), findsNothing);
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.fixedCents, 30000, reason: '隐藏不删值');
    expect(saved.shownItems.contains('fixed'), isFalse);
    expect(saved.shownItems.contains('night'), isTrue);
    await disposeSalary(tester);
  });

  testWidgets('勾项：至少保留一项', (tester) async {
    final cfg = templateConfig('standard').copyWith(shownItems: ['fixed']);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-item-fixed')));
    expect(find.text(L10n.salaryItemsKeepOne), findsOneWidget);
    expect(find.byKey(const Key('salary-field-fixed')), findsOneWidget);
    await disposeSalary(tester);
  });

  // ── 工资页按勾项显示明细（v0.15.18 修复真机缺陷 1）──────────────────────

  testWidgets('工资页勾项：未勾的明细行 / 工时分区不渲染，应发到手不变且金额保值',
      (tester) async {
    // 勾了：奖金、夜班、加班、请假、社保、个税；没勾：固定补贴、月度补贴、工时、
    // 自定义加 / 减项、按月补发补扣。
    final hiddenShown = ['bonus', 'night', 'overtime', 'leave', 'social', 'tax'];
    final hiddenCfg = salaryPageConfig(hiddenShown);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(hiddenCfg.toJson()),
    });
    var db = await seededDb();
    await pumpSalary(tester, db, size: const Size(420, 3400));

    // 未勾项对应的明细行不出现。
    expect(inSalaryLines(L10n.salaryLineFixed), findsNothing);
    expect(inSalaryLines(L10n.salaryLineOtherAllowance), findsNothing);
    expect(inSalaryLines('岗位工资'), findsNothing);
    expect(inSalaryLines('住宿费'), findsNothing);
    expect(inSalaryLines(L10n.salaryLineBackPay), findsNothing);
    // 工时概览分区随 hours 勾项隐藏。
    expect(find.text(L10n.salaryHoursOverview), findsNothing);
    // 已勾项与不受勾项控制的行照常显示。
    expect(inSalaryLines(L10n.salaryLineBasic), findsOneWidget);
    expect(inSalaryLines(L10n.salaryLineBonus), findsOneWidget);
    expect(inSalaryLines(L10n.salaryLineSocial), findsOneWidget);
    expect(inSalaryLines(L10n.salaryLineTax), findsOneWidget);
    expect(inSalaryLines(L10n.salaryLineYearEndBonus), findsOneWidget);
    expect(inSalaryLines(L10n.salaryLineOtherAdd), findsOneWidget);
    expect(inSalaryLines(L10n.salaryLineOtherDeduct), findsOneWidget);
    final hiddenGross =
        tester.widget<Text>(find.byKey(const Key('salary-gross'))).data!;
    final hiddenNet =
        tester.widget<Text>(find.byKey(const Key('salary-net'))).data!;
    expect(hiddenGross, isNotEmpty);
    expect(hiddenNet, isNotEmpty);
    // 隐藏只影响显示：配置里的金额没被清掉。
    var sp = await SharedPreferences.getInstance();
    final afterView = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(afterView.fixedCents, 30000);
    expect(afterView.otherAllowanceCents, 10000);
    expect(afterView.customAddItems.single.amountCents, 60000);
    expect(afterView.customDeductItems.single.amountCents, 15000);
    expect(afterView.monthAdjustments, {202610: 20000});
    await disposeSalary(tester);

    // 旧配置（shownItems 空 = 全部显示）：同样的金额全部行都出现，应发 / 到手一致。
    final allCfg = salaryPageConfig(const []);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(allCfg.toJson()),
    });
    db = await seededDb();
    await pumpSalary(tester, db, size: const Size(420, 3400));
    expect(inSalaryLines(L10n.salaryLineFixed), findsOneWidget);
    expect(inSalaryLines(L10n.salaryLineOtherAllowance), findsOneWidget);
    expect(inSalaryLines('岗位工资'), findsOneWidget);
    expect(inSalaryLines('住宿费'), findsOneWidget);
    expect(inSalaryLines(L10n.salaryLineBackPay), findsOneWidget);
    expect(find.text(L10n.salaryHoursOverview), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        hiddenGross, reason: '隐藏不改变应发');
    expect(tester.widget<Text>(find.byKey(const Key('salary-net'))).data,
        hiddenNet, reason: '隐藏不改变到手');
    await disposeSalary(tester);

    // 重勾「固定补贴」后恢复显示；其余未勾项仍隐藏，金额不变。
    final reShownCfg = salaryPageConfig([...hiddenShown, 'fixed']);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(reShownCfg.toJson()),
    });
    db = await seededDb();
    await pumpSalary(tester, db, size: const Size(420, 3400));
    expect(inSalaryLines(L10n.salaryLineFixed), findsOneWidget);
    expect(inSalaryLines('岗位工资'), findsNothing);
    expect(find.text(L10n.salaryHoursOverview), findsNothing);
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        hiddenGross);
    sp = await SharedPreferences.getInstance();
    expect(parseSalaryConfig(sp.getString(kSalaryConfigKey)).fixedCents, 30000);
    await disposeSalary(tester);
  });

  testWidgets('工资页勾项：过滤后零行时明细卡显示空态文案，合计行仍在',
      (tester) async {
    // 计件模式：只有一条奖金行（itemId bonus），没有计件记录；勾项里没勾 bonus
    // → 过滤后没有任何明细行，应显示空态文案而不是「标题下零行」。
    final cfg = const SalaryConfig(
      mode: SalaryPayMode.piece,
      name: '张三',
      bonusCents: 50000,
      templateId: 'standard',
      shownItems: ['tax'],
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSalary(tester, db, size: const Size(420, 3400));
    expect(find.byType(SalaryLinesCard), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(SalaryLinesCard),
            matching: find.text(L10n.salaryEmptyPeriod)),
        findsOneWidget);
    expect(find.text(L10n.salaryLineBonus), findsNothing);
    expect(find.byKey(const Key('salary-gross-row')), findsOneWidget);
    // 过滤只影响显示：应发合计仍是奖金 500 元。
    expect(
        find.descendant(
            of: find.byType(SalaryLinesCard),
            matching: find.text(formatYuan(50000))),
        findsWidgets);
    await disposeSalary(tester);
  });

  testWidgets('工资页勾项：只勾 hours 以外的项时工时卡隐藏，勾回 hours 恢复',
      (tester) async {
    final withoutHours = salaryPageConfig(['social', 'tax', 'overtime']);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(withoutHours.toJson()),
    });
    var db = await seededDb();
    await pumpSalary(tester, db, size: const Size(420, 3400));
    expect(find.text(L10n.salaryHoursOverview), findsNothing);
    expect(inSalaryLines(L10n.salaryLineSocial), findsOneWidget);
    await disposeSalary(tester);

    final withHours = salaryPageConfig(['social', 'tax', 'overtime', 'hours']);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(withHours.toJson()),
    });
    db = await seededDb();
    await pumpSalary(tester, db, size: const Size(420, 3400));
    expect(find.text(L10n.salaryHoursOverview), findsOneWidget);
    await disposeSalary(tester);
  });

  testWidgets('常见项快加 + 自定义加 / 减项增删，保存写回自定义列表', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey:
          jsonEncode(templateConfig('performance').toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    // performance 默认包含 customAdd、不含 customDeduct。
    expect(find.byKey(const Key('salary-custom-add-card')), findsOneWidget);
    expect(find.byKey(const Key('salary-custom-deduct-card')), findsNothing);

    // 快加「岗位工资」→ 弹窗名称已预填，填金额 600。
    await tapSalary(tester, find.byKey(const Key('salary-quick-position')));
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('salary-custom-name')))
          .controller!
          .text,
      L10n.salaryQuickPosition,
    );
    await enterSalary(tester, const Key('salary-custom-amount'), '600');
    await tapSalary(tester, find.byKey(const Key('salary-custom-confirm')));
    expect(find.byKey(const Key('salary-custom-add-row-c1')), findsOneWidget);
    expect(find.text(formatYuan(60000)), findsOneWidget);

    // 勾出「自定义减项」并添加一条 150 元。
    await tapSalary(tester, find.byKey(const Key('salary-item-customDeduct')));
    expect(find.byKey(const Key('salary-custom-deduct-card')), findsOneWidget);
    await tapSalary(tester, find.byKey(const Key('salary-custom-deduct-add')));
    await enterSalary(tester, const Key('salary-custom-name'), '住宿费');
    await enterSalary(tester, const Key('salary-custom-amount'), '150');
    await tapSalary(tester, find.byKey(const Key('salary-custom-confirm')));
    expect(find.byKey(const Key('salary-custom-deduct-row-c1')), findsOneWidget);

    // 再加一条减项并删掉它。
    await tapSalary(tester, find.byKey(const Key('salary-custom-deduct-add')));
    await enterSalary(tester, const Key('salary-custom-name'), '水电费');
    await enterSalary(tester, const Key('salary-custom-amount'), '50');
    await tapSalary(tester, find.byKey(const Key('salary-custom-confirm')));
    expect(find.byKey(const Key('salary-custom-deduct-row-c2')), findsOneWidget);
    await tapSalary(tester, find.byKey(const Key('salary-custom-deduct-del-c2')));
    expect(find.byKey(const Key('salary-custom-deduct-row-c2')), findsNothing);

    await tapSalary(tester, find.byKey(const Key('salary-save-button')));
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.customAddItems.length, 1);
    expect(saved.customAddItems.single.label, L10n.salaryQuickPosition);
    expect(saved.customAddItems.single.amountCents, 60000);
    expect(saved.customDeductItems.length, 1);
    expect(saved.customDeductItems.single.label, '住宿费');
    expect(saved.customDeductItems.single.amountCents, 15000);
    expect(saved.templateId, 'performance');
    await disposeSalary(tester);
  });

  testWidgets('自定义项弹窗：空名 / 0 金额被拦下', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey:
          jsonEncode(templateConfig('performance').toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-custom-add-add')));
    await enterSalary(tester, const Key('salary-custom-amount'), '100');
    await tapSalary(tester, find.byKey(const Key('salary-custom-confirm')));
    expect(find.text(L10n.salaryCustomNameRequired), findsOneWidget);
    await enterSalary(tester, const Key('salary-custom-name'), '全勤奖');
    await enterSalary(tester, const Key('salary-custom-amount'), '0');
    await tapSalary(tester, find.byKey(const Key('salary-custom-confirm')));
    expect(find.text(L10n.salaryCustomAmountInvalid), findsOneWidget);
    await tapSalary(tester, find.text(L10n.cancel));
    expect(find.byKey(const Key('salary-custom-add-card')), findsOneWidget);
    await disposeSalary(tester);
  });

  testWidgets('模板新字段：公积金基数 / 上下限、个税口径、年终奖计税保存',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey:
          jsonEncode(templateConfig('standard').toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await enterSalary(tester, const Key('salary-field-housingManual'), '3000');
    await tapSalary(tester, find.byKey(const Key('salary-tax-mode-labor')));
    expect(find.text(L10n.salaryTaxModeLaborHint), findsOneWidget);
    await tapSalary(tester, find.byKey(const Key('salary-year-end-tax-separate')));
    await tapSalary(tester, find.byKey(const Key('salary-advanced-toggle')));
    await enterSalary(tester, const Key('salary-field-housingMin'), '1000');
    await enterSalary(tester, const Key('salary-field-housingMax'), '5000');
    await enterSalary(tester, const Key('salary-field-socialMin'), '2000');
    await enterSalary(tester, const Key('salary-field-socialMax'), '20000');
    await enterSalary(tester, const Key('salary-field-payday'), '15');
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));

    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, 'standard');
    expect(saved.housingBaseManualCents, 300000);
    expect(saved.housingBaseMinCents, 100000);
    expect(saved.housingBaseMaxCents, 500000);
    expect(saved.socialBaseMinCents, 200000);
    expect(saved.socialBaseMaxCents, 2000000);
    expect(saved.taxMode, SalaryIncomeTaxMode.labor);
    expect(saved.yearEndTaxMode, YearEndBonusTaxMode.separate);
    expect(saved.payday, 15);
    await disposeSalary(tester);
  });

  testWidgets('AI 应用后保存：模板字段 / 勾项 / 自定义列表 / 新字段都保留',
      (tester) async {
    const add = SalaryCustomItem(id: 'c1', label: '岗位工资', amountCents: 60000);
    const deduct = SalaryCustomItem(id: 'c1', label: '住宿费', amountCents: 15000);
    final cfg = templateConfig('standard').copyWith(
      customAddItems: [add],
      customDeductItems: [deduct],
      shownItems: [...defaultShownItemsFor('standard'), 'customAdd'],
      housingBaseManualCents: 300000,
      housingBaseMinCents: 100000,
      yearEndTaxMode: YearEndBonusTaxMode.separate,
      taxMode: SalaryIncomeTaxMode.wage,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-ai-open')));
    await tester.enterText(
        find.byKey(const Key('salary-ai-paste-field')), 'fixed=800\n');
    await tester.pump();
    await tapSalary(tester, find.byKey(const Key('salary-ai-parse')));
    await tapSalary(tester, find.byKey(const Key('salary-ai-apply')));
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));

    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, 'standard');
    expect(saved.fixedCents, 80000);
    expect(saved.shownItems, contains('customAdd'));
    expect(saved.customAddItems.single.label, '岗位工资');
    expect(saved.customDeductItems.single.label, '住宿费');
    expect(saved.housingBaseManualCents, 300000);
    expect(saved.housingBaseMinCents, 100000);
    expect(saved.yearEndTaxMode, YearEndBonusTaxMode.separate);
    await disposeSalary(tester);
  });

  testWidgets('模板配置恢复默认：回到默认配置（模板与自定义项清空），表单同步复位',
      (tester) async {
    const add = SalaryCustomItem(id: 'c1', label: '岗位工资', amountCents: 60000);
    final cfg = templateConfig('standard').copyWith(
      customAddItems: [add],
      housingBaseManualCents: 300000,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-reset-button')));
    await tapSalary(tester, find.byKey(const Key('salary-reset-confirm')));
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, '');
    expect(saved.customAddItems, isEmpty);
    expect(saved.housingBaseManualCents, 0);
    expect(saved.isConfigured, isFalse);
    // 复位后回到旧布局：出现模板入口卡，不再是模板卡。
    expect(find.byKey(const Key('salary-template-entry')), findsOneWidget);
    expect(find.byKey(const Key('salary-template-card')), findsNothing);
    await disposeSalary(tester);
  });

  testWidgets('模板布局：更换模板走向导，取消保持原模板与金额', (tester) async {
    final cfg = templateConfig('standard');
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-template-change')));
    expect(find.byType(SalaryTemplateWizardScreen), findsOneWidget);
    await tapSalary(tester, find.byKey(const Key('salary-wizard-cancel')));
    expect(find.byType(SalarySettingsScreen), findsOneWidget);
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, 'standard');
    expect(saved.basicCents, 450000);
    await disposeSalary(tester);
  });

  testWidgets('向导：绩效模板只填绩效不能下一步，必须填基本工资', (tester) async {
    final db = await emptyDb();
    await pumpSalary(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-template-start')));
    await tapSalary(
        tester, find.byKey(const Key('salary-wizard-template-performance')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await enterSalary(tester, const Key('salary-wizard-bonus'), '800');
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    expect(find.text(L10n.salaryWizardStep(2)), findsOneWidget,
        reason: '绩效有值但基本工资为空 → 与 isConfigured 对齐，不许下一步');
    expect(find.text(L10n.salaryWizardFillOne), findsOneWidget);
    expect(find.byKey(const Key('salary-wizard-save')), findsNothing);
    // 补上基本工资后可以继续。
    await enterSalary(tester, const Key('salary-wizard-basic'), '4000');
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    expect(find.text(L10n.salaryWizardStep(3)), findsOneWidget);
    await disposeSalary(tester);
  });

  testWidgets('向导：重选同一模板保留用户勾项（shownItems 不被模板默认重置）',
      (tester) async {
    final customShown = [
      for (final id in defaultShownItemsFor('standard'))
        if (id != 'night') id,
      'customAdd',
    ]..sort((a, b) {
        const order = [
          'fixed', 'bonus', 'allowance', 'night', 'overtime', 'hours',
          'leave', 'social', 'tax', 'customAdd', 'customDeduct', 'monthAdjust',
        ];
        return order.indexOf(a).compareTo(order.indexOf(b));
      });
    final cfg = templateConfig('standard').copyWith(shownItems: customShown);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-template-change')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, 'standard');
    expect(saved.shownItems, customShown);
    expect(saved.basicCents, 450000);
    await disposeSalary(tester);
  });

  testWidgets('向导：换到别的模板时采用新模板默认勾项', (tester) async {
    final cfg = templateConfig('standard')
        .copyWith(shownItems: const ['fixed', 'bonus']);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-template-change')));
    await tapSalary(
        tester, find.byKey(const Key('salary-wizard-template-performance')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, 'performance');
    expect(saved.shownItems.toSet(),
        defaultShownItemsFor('performance').toSet());
    await disposeSalary(tester);
  });

  testWidgets('向导：非标准模板不覆盖旧的手动缴费基数金额', (tester) async {
    final cfg = templateConfig('performance').copyWith(
      socialBaseManualCents: 500000,
      socialBaseMode: SocialBaseMode.gross,
      basicCents: 450000,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-template-change')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, 'performance');
    expect(saved.socialBaseManualCents, 500000,
        reason: '绩效模板没有缴费基数输入框，不该把旧的手动基数清成 0');
    expect(saved.basicCents, 450000);
    await disposeSalary(tester);
  });

  testWidgets('设置页：隐藏字段里的非法输入不拦保存，回退旧值', (tester) async {
    final cfg = templateConfig('standard');
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await enterSalary(tester, const Key('salary-field-night'), 'abc');
    await tapSalary(tester, find.byKey(const Key('salary-item-night')));
    expect(find.byKey(const Key('salary-field-night')), findsNothing);
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));
    expect(find.byType(SalarySettingsScreen), findsNothing,
        reason: '隐藏字段不参与校验，保存应成功');
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.nightAllowanceCents, 2000, reason: '隐藏字段回退旧值');
    expect(saved.shownItems.contains('night'), isFalse);
    await disposeSalary(tester);
  });

  testWidgets('高级设置：开关关掉不渲染对应字段，可见字段非法输入照常拦下',
      (tester) async {
    final cfg = applySalaryTemplate(const SalaryConfig(), 'timed',
            employment: SalaryEmploymentType.partTime)
        .copyWith(
      name: '张三',
      hourlyRateCents: 3000,
      socialEnabled: false,
      taxEnabled: true,
    );
    final initialJson = jsonEncode(cfg.toJson());
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: initialJson,
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-advanced-toggle')));
    // 社保开关关着：基数上下限 / 年金不渲染；个税开着：专项附加可见。
    expect(find.byKey(const Key('salary-field-socialMin')), findsNothing);
    expect(find.byKey(const Key('salary-field-annuity')), findsNothing);
    expect(find.byKey(const Key('salary-field-taxSpecial')), findsOneWidget);
    await enterSalary(tester, const Key('salary-field-taxSpecial'), 'abc');
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));
    expect(find.byType(SalarySettingsScreen), findsOneWidget,
        reason: '可见字段非法输入应拦下保存');
    expect(find.text(L10n.salaryInvalidNumber(L10n.salaryTaxSpecialLabel)),
        findsOneWidget);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getString(kSalaryConfigKey), initialJson);
    await disposeSalary(tester);
  });

  testWidgets('向导：timed 与 comprehensive 模板保留旧的手动缴费基数金额 / 口径',
      (tester) async {
    final timedCfg = applySalaryTemplate(const SalaryConfig(), 'timed',
            employment: SalaryEmploymentType.dispatch)
        .copyWith(
      hourlyRateCents: 3000,
      socialBaseManualCents: 500000,
      socialBaseMode: SocialBaseMode.gross,
    );
    final comprehensiveCfg =
        applySalaryTemplate(const SalaryConfig(), 'comprehensive').copyWith(
      basicCents: 450000,
      socialBaseManualCents: 500000,
      socialBaseMode: SocialBaseMode.gross,
    );
    for (final (cfg, needsApproval) in [
      (timedCfg, false),
      (comprehensiveCfg, true),
    ]) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        kSupporterUnlockedKey: true,
        kSalaryEnabledKey: true,
        kSalaryConfigKey: jsonEncode(cfg.toJson()),
      });
      final db = await emptyDb();
      await pumpSettings(tester, db);
      await tapSalary(tester, find.byKey(const Key('salary-template-change')));
      if (needsApproval) {
        await tapSalary(tester, find.byKey(const Key('salary-wizard-approved')));
      }
      await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
      await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
      await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
      final sp = await SharedPreferences.getInstance();
      final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
      expect(saved.templateId, cfg.templateId);
      expect(saved.socialBaseManualCents, 500000,
          reason: '${cfg.templateId} 模板不覆盖旧的手动基数金额');
      expect(saved.socialBaseMode, SocialBaseMode.manual,
          reason: '模板结构性默认仍是手动基数');
      await disposeSalary(tester);
    }
  });

  testWidgets('向导：标准月薪的缴费基数输入框非空时按新值保存', (tester) async {
    final cfg = templateConfig('standard').copyWith(
      socialBaseManualCents: 500000,
      socialBaseMode: SocialBaseMode.manual,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-template-change')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    expect(
      tester
          .widget<TextField>(
              find.byKey(const Key('salary-wizard-social-base')))
          .controller!
          .text,
      '5000',
      reason: '旧配置的手动基数要带进向导',
    );
    await enterSalary(tester, const Key('salary-wizard-social-base'), '6000');
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, 'standard');
    expect(saved.socialBaseManualCents, 600000);
    expect(saved.socialBaseMode, SocialBaseMode.manual);
    await disposeSalary(tester);
  });

  testWidgets('自定义项：编辑已有项保存（原 id 不变，名称与金额更新）',
      (tester) async {
    const existing = SalaryCustomItem(
        id: 'c1', label: '岗位工资', amountCents: 60000);
    final cfg = templateConfig('performance')
        .copyWith(customAddItems: const [existing]);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-custom-add-edit-c1')));
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('salary-custom-name')))
          .controller!
          .text,
      '岗位工资',
    );
    await enterSalary(tester, const Key('salary-custom-name'), '岗位津贴');
    await enterSalary(tester, const Key('salary-custom-amount'), '750');
    await tapSalary(tester, find.byKey(const Key('salary-custom-confirm')));
    expect(find.byKey(const Key('salary-custom-add-row-c1')), findsOneWidget);
    expect(find.text('岗位津贴'), findsOneWidget);
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.customAddItems.length, 1);
    expect(saved.customAddItems.single.id, 'c1');
    expect(saved.customAddItems.single.label, '岗位津贴');
    expect(saved.customAddItems.single.amountCents, 75000);
    await disposeSalary(tester);
  });

  testWidgets('自定义项：30 条上限拦下第 31 条并提示（添加按钮与快加）',
      (tester) async {
    final items = [
      for (var i = 1; i <= kMaxSalaryCustomItems; i++)
        SalaryCustomItem(id: 'c$i', label: '项目$i', amountCents: 10000),
    ];
    final cfg = templateConfig('performance')
        .copyWith(customAddItems: items);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(cfg.toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-custom-add-add')));
    expect(find.text(L10n.salaryCustomMaxItems(kMaxSalaryCustomItems)),
        findsOneWidget);
    expect(find.byKey(const Key('salary-custom-name')), findsNothing);
    // 快加按钮在自定义列表上方，先往回滚。
    await tester.scrollUntilVisible(
        find.byKey(const Key('salary-quick-position')), -300,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('salary-quick-position')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('salary-custom-name')), findsNothing,
        reason: '快加同样受 30 条上限限制');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.customAddItems.length, kMaxSalaryCustomItems);
    await disposeSalary(tester);
  });

  // ── 统计页入口卡空态文案 ────────────────────────────────────────────────

  testWidgets('统计页工资入口卡：未配置时多一行模板入口提示', (tester) async {
    stubPluginChannels();
    final db = await emptyDb();
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(
        home: Scaffold(body: SalaryEntryCard()),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(L10n.salaryNoConfigBody), findsOneWidget);
    expect(find.text(L10n.salaryTemplateEntryHint), findsOneWidget);
    await disposeSalary(tester);
  });
}
