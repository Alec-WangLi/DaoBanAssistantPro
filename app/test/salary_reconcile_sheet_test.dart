// app/test/salary_reconcile_sheet_test.dart
//
// 对账弹层与三个小额编辑弹层（v0.15.9）：
//   · showSalaryReconcileSheet：实时差额、三种快捷处理（奖金覆盖 / 补发补扣 /
//     只记实际收入）、奖金不够扣时禁用、已对上、非法输入拦下；
//   · showSalaryBonusOverrideSheet：编辑覆盖 / 恢复默认 / 非法拦下；
//   · showSalaryYearEndBonusSheet：录入 / 0 清零 / 清零按钮；
//   · showSalaryAnnualIncomeSheet：录入 / 清除。
// 全部数字为虚构示例，不含任何真实工资信息。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_action_button.dart';
import 'package:shiftassistantpro/core/widgets/glass_sheet_panel.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_model.dart' show formatYuan;
import 'package:shiftassistantpro/features/salary/salary_bonus_sheets.dart';
import 'package:shiftassistantpro/features/salary/salary_reconcile_sheet.dart';

import 'support/fixed_clock.dart';
import 'support/plugin_channels.dart';

Future<void> _open(WidgetTester tester,
    Future<void> Function(BuildContext) open) async {
  stubPluginChannels();
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            key: const Key('open-sheet'),
            onPressed: () => open(context),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.byKey(const Key('open-sheet')));
  await tester.pumpAndSettle();
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(Key(key)), text);
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
  });
  setUp(() {
    L10n.locale = 'zh';
  });

  testWidgets('实时差额 + 记入本月奖金：新覆盖 = 生效奖金 + 差额；把手只有一只',
      (tester) async {
    const cfg = SalaryConfig(
      basicCents: 500000,
      bonusCents: 100000,
      monthlyBonusOverrides: {202610: 80000},
      yearEndBonuses: {202612: 500000},
    );
    SalaryReconcileResult? result;
    await _open(tester, (context) async {
      result = await showSalaryReconcileSheet(
        context,
        year: 2026,
        month: 10,
        config: cfg,
        estimatedGrossCents: 500000,
      );
    });
    expect(find.byKey(kGlassSheetHandleKey), findsOneWidget);
    expect(find.text(L10n.salaryReconcileTitle), findsOneWidget);
    expect(find.text(formatYuan(500000)), findsOneWidget);

    await _enter(tester, 'salary-reconcile-actual', '5200');
    expect(find.text(L10n.salaryReconcileDiffValue('+¥200')), findsOneWidget);
    // 11 月不相关；10 月生效奖金 800 + 200 = 1000。
    expect(find.text(L10n.salaryReconcileBonusResult('¥1,000')), findsOneWidget);
    expect(find.text(L10n.salaryReconcileAdjustResult('+¥200')), findsOneWidget);

    await _tap(tester, 'salary-reconcile-bonus');
    expect(result, isNotNull);
    expect(result!.actualCents, 520000);
    expect(result!.action, SalaryReconcileAction.bonusOverride);
    expect(result!.monthAdjustments, isNull);
    final next = result!.updatedConfig!;
    expect(next.monthlyBonusOverrides[202610], 100000);
    expect(next.monthlyBonusOverrides.length, 1);
    expect(next.yearEndBonuses, {202612: 500000});
    expect(next.monthAdjustments, isEmpty);
    await _dispose(tester);
  });

  testWidgets('负差额：奖金扣成负数时禁用并提示；记入补发补扣 = 累计后写回',
      (tester) async {
    const cfg = SalaryConfig(
      basicCents: 500000,
      bonusCents: 100000,
      monthlyBonusOverrides: {202610: 80000},
      monthAdjustments: {202610: 50000},
    );
    SalaryReconcileResult? result;
    await _open(tester, (context) async {
      result = await showSalaryReconcileSheet(
        context,
        year: 2026,
        month: 10,
        config: cfg,
        estimatedGrossCents: 500000,
      );
    });
    // 实际 4100 − 估算 5000 = −900；生效奖金 800 − 900 < 0 → 禁用。
    await _enter(tester, 'salary-reconcile-actual', '4100');
    expect(find.text(L10n.salaryReconcileDiffValue('-¥900')), findsOneWidget);
    expect(find.text(L10n.salaryReconcileActionBonusDisabled), findsOneWidget);
    final bonusBtn = tester.widget<GlassActionButton>(
        find.byKey(const Key('salary-reconcile-bonus')));
    expect(bonusBtn.onPressed, isNull);
    // 补发补扣：500 − 900 = −400。
    expect(find.text(L10n.salaryReconcileAdjustResult('-¥400')), findsOneWidget);

    await _tap(tester, 'salary-reconcile-adjust');
    expect(result, isNotNull);
    expect(result!.actualCents, 410000);
    expect(result!.action, SalaryReconcileAction.monthAdjust);
    expect(result!.monthAdjustments, {202610: -40000});
    expect(result!.updatedConfig!.monthAdjustments, {202610: -40000});
    expect(result!.updatedConfig!.monthlyBonusOverrides, {202610: 80000});
    await _dispose(tester);
  });

  testWidgets('差额为 0：已对上，按钮变保存；只记实际收入不改计算', (tester) async {
    const cfg = SalaryConfig(basicCents: 500000, bonusCents: 100000);
    SalaryReconcileResult? result;
    await _open(tester, (context) async {
      result = await showSalaryReconcileSheet(
        context,
        year: 2026,
        month: 10,
        config: cfg,
        estimatedGrossCents: 500000,
      );
    });
    // 空输入 / 非法输入：按钮禁用、不出现差额。
    final keepBtn = find.byKey(const Key('salary-reconcile-keep'));
    expect(tester.widget<GlassActionButton>(keepBtn).onPressed, isNull);
    await _enter(tester, 'salary-reconcile-actual', 'abc');
    expect(find.text(L10n.salaryReconcileActualInvalid), findsOneWidget);
    expect(tester.widget<GlassActionButton>(keepBtn).onPressed, isNull);
    expect(find.byKey(const Key('salary-reconcile-bonus')), findsNothing);

    // 填相同的数：已对上。
    await _enter(tester, 'salary-reconcile-actual', '5000');
    expect(find.text(L10n.salaryReconcileMatched), findsOneWidget);
    expect(find.byKey(const Key('salary-reconcile-bonus')), findsNothing);
    expect(find.byKey(const Key('salary-reconcile-adjust')), findsNothing);
    expect(
        tester.widget<GlassActionButton>(keepBtn).label, L10n.save);
    await _tap(tester, 'salary-reconcile-keep');
    expect(result!.actualCents, 500000);
    expect(result!.action, SalaryReconcileAction.keepOnly);
    expect(result!.updatedConfig, isNull);
    await _dispose(tester);
  });

  testWidgets('差额不为 0 时选「只记实际收入，不改计算」', (tester) async {
    const cfg = SalaryConfig(bonusCents: 100000);
    SalaryReconcileResult? result;
    await _open(tester, (context) async {
      result = await showSalaryReconcileSheet(
        context,
        year: 2026,
        month: 10,
        config: cfg,
        estimatedGrossCents: 500000,
      );
    });
    await _enter(tester, 'salary-reconcile-actual', '5050');
    expect(find.text(L10n.salaryReconcileDiffValue('+¥50')), findsOneWidget);
    final keepBtn = tester.widget<GlassActionButton>(
        find.byKey(const Key('salary-reconcile-keep')));
    expect(keepBtn.label, L10n.salaryReconcileActionKeep);
    await _tap(tester, 'salary-reconcile-keep');
    expect(result!.actualCents, 505000);
    expect(result!.action, SalaryReconcileAction.keepOnly);
    expect(result!.updatedConfig, isNull);
    expect(result!.monthAdjustments, isNull);
    await _dispose(tester);
  });

  testWidgets('奖金覆盖弹层：编辑 / 恢复默认 / 非法输入拦下', (tester) async {
    const cfg = SalaryConfig(
      bonusCents: 100000,
      monthlyBonusOverrides: {202610: 80000},
      yearEndBonuses: {202612: 500000},
    );
    SalaryConfig? edited;
    await _open(tester, (context) async {
      edited = await showSalaryBonusOverrideSheet(
        context,
        year: 2026,
        month: 10,
        config: cfg,
      );
    });
    expect(find.text(L10n.salaryMonthlyBonusTitle), findsOneWidget);
    expect(find.text(L10n.salaryBonusDefaultSheetHint('¥1,000')), findsOneWidget);
    final field = find.byKey(const Key('salary-bonus-override-amount'));
    expect(tester.widget<TextField>(field).controller!.text, '800');
    expect(find.byKey(const Key('salary-bonus-override-reset')), findsOneWidget);

    // 非法输入不关弹层。
    await _enter(tester, 'salary-bonus-override-amount', 'abc');
    await _tap(tester, 'salary-bonus-override-save');
    expect(find.text(L10n.salaryBonusOverrideInvalid), findsOneWidget);
    expect(edited, isNull);

    await _enter(tester, 'salary-bonus-override-amount', '900');
    await _tap(tester, 'salary-bonus-override-save');
    expect(edited, isNotNull);
    expect(edited!.monthlyBonusOverrides, {202610: 90000});
    expect(edited!.yearEndBonuses, {202612: 500000});
    await _dispose(tester);
  });

  testWidgets('奖金覆盖弹层：恢复默认删掉该月覆盖；无覆盖时没有恢复默认按钮',
      (tester) async {
    const noOverride = SalaryConfig(bonusCents: 100000);
    ConfigBox box = ConfigBox();
    await _open(tester, (context) async {
      box.value = await showSalaryBonusOverrideSheet(
        context,
        year: 2026,
        month: 10,
        config: noOverride,
      );
    });
    expect(find.byKey(const Key('salary-bonus-override-reset')), findsNothing);
    expect(
        tester
            .widget<TextField>(
                find.byKey(const Key('salary-bonus-override-amount')))
            .controller!
            .text,
        '1000');
    await _dispose(tester);

    const withOverride = SalaryConfig(
      bonusCents: 100000,
      monthlyBonusOverrides: {202610: 80000, 202611: 60000},
    );
    await _open(tester, (context) async {
      box.value = await showSalaryBonusOverrideSheet(
        context,
        year: 2026,
        month: 10,
        config: withOverride,
      );
    });
    await _tap(tester, 'salary-bonus-override-reset');
    expect(box.value!.monthlyBonusOverrides, {202611: 60000});
    await _dispose(tester);
  });

  testWidgets('年终奖弹层：录入 / 填 0 清零 / 清零按钮 / 非法拦下', (tester) async {
    const cfg = SalaryConfig(yearEndBonuses: {202612: 500000});
    ConfigBox box = ConfigBox();
    await _open(tester, (context) async {
      box.value = await showSalaryYearEndBonusSheet(
        context,
        year: 2026,
        month: 10,
        config: cfg,
      );
    });
    expect(find.text(L10n.salaryYearEndBonusTitle), findsOneWidget);
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('salary-year-end-amount')))
            .controller!
            .text,
        '0');
    expect(find.byKey(const Key('salary-year-end-clear')), findsNothing);
    await _enter(tester, 'salary-year-end-amount', '-5');
    await _tap(tester, 'salary-year-end-save');
    expect(find.text(L10n.salaryYearEndInvalid), findsOneWidget);
    expect(box.value, isNull);
    await _enter(tester, 'salary-year-end-amount', '2000');
    await _tap(tester, 'salary-year-end-save');
    expect(box.value!.yearEndBonuses, {202610: 200000, 202612: 500000});
    await _dispose(tester);

    const withValue = SalaryConfig(bonusCents: 100000, yearEndBonuses: {202610: 200000});
    await _open(tester, (context) async {
      box.value = await showSalaryYearEndBonusSheet(
        context,
        year: 2026,
        month: 10,
        config: withValue,
      );
    });
    expect(find.byKey(const Key('salary-year-end-clear')), findsOneWidget);
    // 填 0 保存 = 清零。
    await _enter(tester, 'salary-year-end-amount', '0');
    await _tap(tester, 'salary-year-end-save');
    expect(box.value!.yearEndBonuses, isEmpty);
    expect(box.value!.bonusCents, 100000);
    await _dispose(tester);

    await _open(tester, (context) async {
      box.value = await showSalaryYearEndBonusSheet(
        context,
        year: 2026,
        month: 10,
        config: withValue,
      );
    });
    await _tap(tester, 'salary-year-end-clear');
    expect(box.value!.yearEndBonuses, isEmpty);
    await _dispose(tester);
  });

  testWidgets('年终奖弹层提示：并入 / 单独 / 未开个税按当前配置显示，单独计税不再说「未按单独计税」',
      (tester) async {
    // 并入综合所得（默认，开个税）：原提示保留。
    await _open(tester, (context) async {
      await showSalaryYearEndBonusSheet(context,
          year: 2026,
          month: 10,
          config: const SalaryConfig(taxEnabled: true));
    });
    expect(find.text(L10n.salaryYearEndSheetHint), findsOneWidget);
    expect(find.textContaining('未按单独计税'), findsOneWidget);
    await _dispose(tester);

    // 开个税 + 单独计税：说明已按单独计税，不再出现「未按单独计税」。
    await _open(tester, (context) async {
      await showSalaryYearEndBonusSheet(context,
          year: 2026,
          month: 10,
          config: const SalaryConfig(
              taxEnabled: true, yearEndTaxMode: YearEndBonusTaxMode.separate));
    });
    expect(find.text(L10n.salaryYearEndSheetHintSeparate), findsOneWidget);
    expect(find.text(L10n.salaryYearEndSheetHint), findsNothing);
    expect(find.textContaining('未按单独计税'), findsNothing);
    expect(find.textContaining('单独计税'), findsOneWidget);
    await _dispose(tester);

    // 单独计税但没开个税：单独计税不生效，提示如实说未开启个税估算。
    await _open(tester, (context) async {
      await showSalaryYearEndBonusSheet(context,
          year: 2026,
          month: 10,
          config: const SalaryConfig(
              taxEnabled: false, yearEndTaxMode: YearEndBonusTaxMode.separate));
    });
    expect(find.text(L10n.salaryYearEndSheetHintNoTax), findsOneWidget);
    expect(find.textContaining('单独计税'), findsNothing);
    await _dispose(tester);
  });

  testWidgets('年终奖弹层提示（英文）：并入 / 单独 / 未开个税各自准确',
      (tester) async {
    addTearDown(() => L10n.locale = 'zh');
    L10n.locale = 'en';
    await _open(tester, (context) async {
      await showSalaryYearEndBonusSheet(context,
          year: 2026,
          month: 10,
          config: const SalaryConfig(taxEnabled: true));
    });
    expect(find.text(L10n.salaryYearEndSheetHint), findsOneWidget);
    expect(find.textContaining('not taxed separately'), findsOneWidget);
    await _dispose(tester);

    await _open(tester, (context) async {
      await showSalaryYearEndBonusSheet(context,
          year: 2026,
          month: 10,
          config: const SalaryConfig(
              taxEnabled: true, yearEndTaxMode: YearEndBonusTaxMode.separate));
    });
    expect(find.text(L10n.salaryYearEndSheetHintSeparate), findsOneWidget);
    expect(find.textContaining('not taxed separately'), findsNothing);
    expect(find.textContaining('estimated separately'), findsOneWidget);
    await _dispose(tester);

    await _open(tester, (context) async {
      await showSalaryYearEndBonusSheet(context,
          year: 2026,
          month: 10,
          config: const SalaryConfig(
              taxEnabled: false, yearEndTaxMode: YearEndBonusTaxMode.separate));
    });
    expect(find.text(L10n.salaryYearEndSheetHintNoTax), findsOneWidget);
    expect(find.textContaining('separate'), findsNothing);
    await _dispose(tester);
  });

  testWidgets('全年收入弹层：录入 / 清除 / 非法拦下', (tester) async {
    AnnualBox box = AnnualBox();
    await _open(tester, (context) async {
      box.value = await showSalaryAnnualIncomeSheet(context, year: 2026);
    });
    expect(find.text(L10n.salaryYearIncomeTitle), findsOneWidget);
    expect(find.byKey(const Key('salary-year-income-clear')), findsNothing);
    await _enter(tester, 'salary-year-income-amount', 'abc');
    await _tap(tester, 'salary-year-income-save');
    expect(find.text(L10n.salaryYearIncomeInvalid), findsOneWidget);
    expect(box.value, isNull);
    await _enter(tester, 'salary-year-income-amount', '60000');
    await _tap(tester, 'salary-year-income-save');
    expect(box.value!.cleared, isFalse);
    expect(box.value!.cents, 6000000);
    await _dispose(tester);

    await _open(tester, (context) async {
      box.value = await showSalaryAnnualIncomeSheet(
          context, year: 2026, initialCents: 6200000);
    });
    expect(
        tester
            .widget<TextField>(
                find.byKey(const Key('salary-year-income-amount')))
            .controller!
            .text,
        '62000');
    await _enter(tester, 'salary-year-income-amount', '61000');
    await _tap(tester, 'salary-year-income-save');
    expect(box.value!.cents, 6100000);
    await _dispose(tester);

    await _open(tester, (context) async {
      box.value = await showSalaryAnnualIncomeSheet(
          context, year: 2026, initialCents: 6200000);
    });
    await _tap(tester, 'salary-year-income-clear');
    expect(box.value!.cleared, isTrue);
    expect(box.value!.cents, isNull);
    await _dispose(tester);
  });
}

class ConfigBox {
  SalaryConfig? value;
}

class AnnualBox {
  SalaryAnnualIncomeResult? value;
}
