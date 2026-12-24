// app/test/salary_view_insets_test.dart
//
// 软键盘弹起时工资域底栏弹层整体顶到键盘线之上（2026-12-24，减少真机依赖 ·
// 批次 2，缺口 5）。用 TestFlutterView 注入 `viewInsets.bottom = 300`（DPR 固定
// 1.0，300 物理像素 = 300dp），验证 `MediaQuery.viewInsetsOf(context).bottom`
// 垫底真正把面板抬高：
//   · 补记工时底栏（备注框 + 确定，salary_sheets.dart）；
//   · 计件记一笔底栏（备注框 + 保存，salary_sheets.dart）；
//   · 本月奖金底栏（金额框 + 保存，salary_bonus_sheets.dart）；
//   · 发薪后对账底栏（实际收入框 + 保存，salary_reconcile_sheet.dart）。
// 断言的是全局几何 rect 底边在键盘线上方，而不只是「不溢出」。
// 边界：这是静态注入，覆盖不了真实 IME 动画 / 候选词 / 厂商输入法差异。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_action_button.dart';
import 'package:shiftassistantpro/core/widgets/glass_sheet_panel.dart';
import 'package:shiftassistantpro/domain/piece_work.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/salary_test_support.dart';

const Size _screen = Size(420, 1000);
const double _keyboardHeight = 300;
const double _keyboardTop = 1000 - _keyboardHeight;

Finder _sheetField() => find.descendant(
    of: find.byType(GlassSheetPanel), matching: find.byType(TextField));

Finder _sheetButton(String label) => find.descendant(
    of: find.byType(GlassSheetPanel),
    matching: find.widgetWithText(GlassActionButton, label));

/// 键盘未弹时底栏内容贴在屏幕底部（在 700 线以下）。
void _expectNearBottom(WidgetTester tester, Finder target) {
  expect(target, findsWidgets);
  expect(tester.getRect(target.first).bottom, greaterThan(_keyboardTop),
      reason: '基线：无键盘时底栏内容应位于屏幕下部');
}

/// 键盘 300dp 弹起后底栏内容的真实底边必须在键盘线上方。
void _expectAboveKeyboard(WidgetTester tester, Finder target) {
  expect(target, findsWidgets);
  expect(tester.getRect(target.first).bottom, lessThanOrEqualTo(_keyboardTop),
      reason: '键盘弹起时底栏内容应整体顶到键盘线上方');
}

void main() {
  salaryWidgetTestSetUp();

  testWidgets('软键盘：补记工时底栏的备注框与确定按钮顶到键盘线上方',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
              mode: SalaryPayMode.hourly, hourlyRateCents: 3000)
          .toJson()),
    });
    final db = await seededDb();

    // 基线：无键盘。
    await pumpSalary(tester, db, size: _screen);
    await tapSalary(tester, find.byKey(const Key('salary-add-time')));
    _expectNearBottom(tester, _sheetField());
    _expectNearBottom(tester, _sheetButton(L10n.confirm));
    await disposeSalary(tester);

    // 键盘 300dp。
    await pumpSalary(tester, db, size: _screen, viewInsetsBottom: 300);
    await tapSalary(tester, find.byKey(const Key('salary-add-time')));
    _expectAboveKeyboard(tester, _sheetField());
    _expectAboveKeyboard(tester, _sheetButton(L10n.confirm));
    expect(tester.takeException(), isNull);
    await disposeSalary(tester);
  });

  testWidgets('软键盘：计件记一笔底栏的备注框与保存按钮顶到键盘线上方',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(
          const SalaryConfig(mode: SalaryPayMode.piece).toJson()),
    });
    final db = await seededDb();
    await AppRepository(db).savePieceProcess(
        const PieceProcess(name: '车缝', unitPriceCents: 250, order: 0));

    await pumpSalary(tester, db, size: _screen);
    await tapSalary(tester, find.byKey(const Key('salary-add-piece')));
    _expectNearBottom(tester, _sheetField());
    _expectNearBottom(tester, find.byKey(const Key('salary-piece-save')));
    await disposeSalary(tester);

    await pumpSalary(tester, db, size: _screen, viewInsetsBottom: _keyboardHeight);
    await tapSalary(tester, find.byKey(const Key('salary-add-piece')));
    _expectAboveKeyboard(tester, _sheetField());
    _expectAboveKeyboard(tester, find.byKey(const Key('salary-piece-save')));
    expect(tester.takeException(), isNull);
    await disposeSalary(tester);
  });

  testWidgets('软键盘：本月奖金底栏的金额框与保存按钮顶到键盘线上方',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(templateConfig('standard').toJson()),
    });
    final db = await seededDb();

    await pumpSalary(tester, db, size: _screen);
    await tapSalary(tester, find.byKey(const Key('salary-month-bonus-row')));
    _expectNearBottom(
        tester, find.byKey(const Key('salary-bonus-override-amount')));
    _expectNearBottom(
        tester, find.byKey(const Key('salary-bonus-override-save')));
    await disposeSalary(tester);

    await pumpSalary(tester, db, size: _screen, viewInsetsBottom: _keyboardHeight);
    await tapSalary(tester, find.byKey(const Key('salary-month-bonus-row')));
    _expectAboveKeyboard(
        tester, find.byKey(const Key('salary-bonus-override-amount')));
    _expectAboveKeyboard(
        tester, find.byKey(const Key('salary-bonus-override-save')));
    expect(tester.takeException(), isNull);
    await disposeSalary(tester);
  });

  testWidgets('软键盘：发薪后对账底栏的实际收入框与操作按钮顶到键盘线上方',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(templateConfig('standard').toJson()),
    });
    final db = await seededDb();

    await pumpSalary(tester, db, size: _screen);
    await tapSalary(tester, find.byKey(const Key('salary-reconcile-row')));
    _expectNearBottom(tester, find.byKey(const Key('salary-reconcile-actual')));
    _expectNearBottom(tester, find.byKey(const Key('salary-reconcile-keep')));
    await disposeSalary(tester);

    await pumpSalary(tester, db, size: _screen, viewInsetsBottom: _keyboardHeight);
    await tapSalary(tester, find.byKey(const Key('salary-reconcile-row')));
    _expectAboveKeyboard(
        tester, find.byKey(const Key('salary-reconcile-actual')));
    _expectAboveKeyboard(
        tester, find.byKey(const Key('salary-reconcile-keep')));
    expect(tester.takeException(), isNull);
    await disposeSalary(tester);
  });
}
