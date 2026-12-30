// app/test/salary_template_actions_test.dart
//
// 工资通用模板交互补缺（2026-12-24，减少真机依赖 · 批次 2，缺口 2/3/4）：
//   · 向导第 2 步社保 / 个税开关（salary-wizard-social-tax）→ 第 3 步到手预览
//     （salary-wizard-preview-net，仅 result.hasDeductions 时渲染）显隐与保存落盘；
//   · 常见项快加 8 项逐项点开 → 名称预填 → 填金额 → 新增行 → 保存顺序；
//   · 模板布局下切计薪方式（月薪 ↔ 时薪）与加班基数三选（basic / plus / custom）。
// 金额与用例数据全部虚构。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_switch.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/features/salary/salary_settings_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_template_wizard.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/salary_test_support.dart';

void main() {
  salaryWidgetTestSetUp();

  // ── 缺口 2：向导社保 / 个税开关与到手预览 ────────────────────────────────

  testWidgets('向导：社保个税默认开 → 第 3 步显示到手预览，保存两项为 true',
      (tester) async {
    final db = await seededDb();
    await pumpSalary(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-template-start')));
    expect(find.byType(SalaryTemplateWizardScreen), findsOneWidget);
    await tapSalary(
        tester, find.byKey(const Key('salary-wizard-template-standard')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));

    final sw = tester.widget<GlassSwitch>(
        find.byKey(const Key('salary-wizard-social-tax')));
    expect(sw.value, isTrue, reason: '新向导默认开启社保与个税');
    await enterSalary(tester, const Key('salary-wizard-basic'), '5000');
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));

    expect(find.text(L10n.salaryWizardStep(3)), findsOneWidget);
    final gross = tester
        .widget<Text>(find.byKey(const Key('salary-wizard-preview-gross')))
        .data!;
    final net = tester
        .widget<Text>(find.byKey(const Key('salary-wizard-preview-net')))
        .data!;
    expect(gross, contains('¥'));
    expect(net, contains('¥'));
    expect(net, isNot(gross), reason: '有扣款时到手应小于应发');

    await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
    expect(find.byType(SalaryTemplateWizardScreen), findsNothing);
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.templateId, 'standard');
    expect(cfg.socialEnabled, isTrue);
    expect(cfg.taxEnabled, isTrue);
    expect(cfg.basicCents, 500000);
    await disposeSalary(tester);
  });

  testWidgets('向导：关掉社保个税开关 → 第 3 步无到手预览，保存两项为 false',
      (tester) async {
    final db = await seededDb();
    await pumpSalary(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-template-start')));
    await tapSalary(
        tester, find.byKey(const Key('salary-wizard-template-standard')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));

    await tapSalary(
        tester, find.byKey(const Key('salary-wizard-social-tax')));
    expect(
        tester
            .widget<GlassSwitch>(
                find.byKey(const Key('salary-wizard-social-tax')))
            .value,
        isFalse);
    await enterSalary(tester, const Key('salary-wizard-basic'), '5000');
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));

    expect(find.text(L10n.salaryWizardStep(3)), findsOneWidget);
    expect(find.byKey(const Key('salary-wizard-preview-gross')),
        findsOneWidget);
    expect(find.byKey(const Key('salary-wizard-preview-net')), findsNothing,
        reason: '关掉社保与个税后没有扣款，不渲染到手行');

    await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.templateId, 'standard');
    expect(cfg.socialEnabled, isFalse);
    expect(cfg.taxEnabled, isFalse);
    expect(cfg.basicCents, 500000);
    await disposeSalary(tester);
  });

  // ── 缺口 4：常见项快加 8 项表驱动 ───────────────────────────────────────

  testWidgets('模板设置：常见项快加 8 项逐个预填名称并新增行，保存顺序一致',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(templateConfig('performance').toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    expect(find.byKey(const Key('salary-custom-add-card')), findsOneWidget);

    final quick = <(String, String)>[
      ('salary-quick-position', L10n.salaryQuickPosition),
      ('salary-quick-seniority', L10n.salaryQuickSeniority),
      ('salary-quick-attendance', L10n.salaryQuickAttendance),
      ('salary-quick-meal', L10n.salaryQuickMeal),
      ('salary-quick-transport', L10n.salaryQuickTransport),
      ('salary-quick-heat', L10n.salaryQuickHeat),
      ('salary-quick-middle', L10n.salaryQuickMiddle),
      ('salary-quick-nurse', L10n.salaryQuickNurse),
    ];
    for (var i = 0; i < quick.length; i++) {
      final (key, label) = quick[i];
      await tapSalary(tester, find.byKey(Key(key)));
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('salary-custom-name')))
            .controller!
            .text,
        label,
        reason: '$key 弹窗名称应预填对应文案',
      );
      await enterSalary(tester, const Key('salary-custom-amount'), '${100 + i}');
      await tapSalary(tester, find.byKey(const Key('salary-custom-confirm')));
      expect(find.byKey(Key('salary-custom-add-row-c${i + 1}')), findsOneWidget,
          reason: '$key 填完金额后应新增第 ${i + 1} 行');
    }

    await tapSalary(tester, find.byKey(const Key('salary-save-button')));
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, 'performance');
    expect(saved.customAddItems.length, 8);
    expect(saved.customAddItems.map((e) => e.label).toList(),
        [for (final (_, label) in quick) label]);
    expect(saved.customAddItems.map((e) => e.id).toList(),
        [for (var i = 0; i < 8; i++) 'c${i + 1}']);
    expect(saved.customAddItems.map((e) => e.amountCents).toList(),
        [for (var i = 0; i < 8; i++) (100 + i) * 100]);
    await disposeSalary(tester);
  });

  // ── 缺口 3：模板布局下切计薪方式 / 加班基数 ─────────────────────────────

  testWidgets('模板布局：切时薪出现时薪率、月薪专属区消失，回切恢复，保存落盘时薪',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(templateConfig('standard').toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);

    expect(find.byKey(const Key('salary-field-basic')), findsOneWidget);
    expect(find.byKey(const Key('salary-ot-base-basic')), findsOneWidget);
    expect(find.byKey(const Key('salary-field-hourly')), findsNothing);

    await tapSalary(tester, find.byKey(const Key('salary-mode-hourly')));
    expect(find.byKey(const Key('salary-field-hourly')), findsOneWidget);
    expect(find.byKey(const Key('salary-reverse-open')), findsOneWidget);
    expect(find.byKey(const Key('salary-field-basic')), findsNothing);
    expect(find.byKey(const Key('salary-ot-base-basic')), findsNothing,
        reason: '加班基数 chips 只在月薪下展示');
    expect(find.byKey(const Key('salary-ot-base-plus')), findsNothing);

    await tapSalary(tester, find.byKey(const Key('salary-mode-monthly')));
    expect(find.byKey(const Key('salary-field-basic')), findsOneWidget);
    expect(find.byKey(const Key('salary-ot-base-basic')), findsOneWidget);
    expect(find.byKey(const Key('salary-field-hourly')), findsNothing);

    await tapSalary(tester, find.byKey(const Key('salary-mode-hourly')));
    await enterSalary(tester, const Key('salary-field-hourly'), '35');
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));
    expect(find.byType(SalarySettingsScreen), findsNothing);

    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, 'standard');
    expect(saved.mode, SalaryPayMode.hourly);
    expect(saved.hourlyRateCents, 3500);
    expect(saved.basicCents, 450000, reason: '切计薪方式不改原有各金额');
    await disposeSalary(tester);
  });

  testWidgets('模板布局：加班基数切「基本工资 + 固定补贴」保存落盘', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(templateConfig('standard').toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    expect(find.byKey(const Key('salary-field-otCustom')), findsNothing);

    await tapSalary(tester, find.byKey(const Key('salary-ot-base-plus')));
    expect(find.byKey(const Key('salary-field-otCustom')), findsNothing);
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));

    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, 'standard');
    expect(saved.overtimeBaseMode, OvertimeBaseMode.basicPlusFixed);
    await disposeSalary(tester);
  });

  testWidgets('模板布局：加班基数切自定义出现输入框，填值保存落盘', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(templateConfig('standard').toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    expect(find.byKey(const Key('salary-field-otCustom')), findsNothing);

    await tapSalary(tester, find.byKey(const Key('salary-ot-base-custom')));
    expect(find.byKey(const Key('salary-field-otCustom')), findsOneWidget);
    await enterSalary(tester, const Key('salary-field-otCustom'), '25');
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));

    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.overtimeBaseMode, OvertimeBaseMode.custom);
    expect(saved.overtimeBaseCustomCents, 2500);
    await disposeSalary(tester);
  });

  // ── 2026-12-30：模板布局 日薪加班基数 + 倍率 0 ──────────────────────────

  testWidgets('模板布局 日薪：核心区默认按日薪；选自定义填金额保存落盘，基本日薪不变',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(templateConfig('standard').toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);

    await tapSalary(tester, find.byKey(const Key('salary-mode-daily')));
    expect(find.byKey(const Key('salary-field-daily')), findsOneWidget);
    expect(find.byKey(const Key('salary-daily-ot-base-daily')),
        findsOneWidget);
    expect(find.byKey(const Key('salary-field-dailyOtBase')), findsNothing);
    await enterSalary(tester, const Key('salary-field-daily'), '300');
    await tapSalary(tester, find.byKey(const Key('salary-daily-ot-base-custom')));
    expect(find.byKey(const Key('salary-field-dailyOtBase')), findsOneWidget);
    await enterSalary(tester, const Key('salary-field-dailyOtBase'), '200');
    // 倍率填 0 保存后读回 0。
    await enterSalary(tester, const Key('salary-field-rateWd'), '0');
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));

    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.mode, SalaryPayMode.daily);
    expect(saved.dailyRateCents, 30000);
    expect(saved.dailyOvertimeBaseMode, DailyOvertimeBaseMode.custom);
    expect(saved.dailyOvertimeBaseCustomCents, 20000);
    expect(saved.overtimeWorkdayPercent, 0);
    await disposeSalary(tester);
  });

  testWidgets('模板布局：日薪自定义基数在月薪下隐藏，非法输入不拦保存并回退旧值',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(templateConfig('standard')
          .copyWith(
              dailyOvertimeBaseMode: DailyOvertimeBaseMode.custom,
              dailyOvertimeBaseCustomCents: 20000)
          .toJson()),
    });
    final db = await emptyDb();
    await pumpSettings(tester, db);
    await tapSalary(tester, find.byKey(const Key('salary-mode-daily')));
    await enterSalary(tester, const Key('salary-field-dailyOtBase'), 'abc');
    // 保持自定义模式（输入框可见）切到月薪 → 字段隐藏，保存时跳过校验。
    await tapSalary(tester, find.byKey(const Key('salary-mode-monthly')));
    await tapSalary(tester, find.byKey(const Key('salary-save-button')));
    expect(find.byType(SalarySettingsScreen), findsNothing,
        reason: '日薪隐藏字段不参与校验，保存应成功');
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.dailyOvertimeBaseCustomCents, 20000, reason: '隐藏字段回退旧值');
    expect(saved.mode, SalaryPayMode.monthly);
    await disposeSalary(tester);
  });
}
