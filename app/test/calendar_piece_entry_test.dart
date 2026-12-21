// app/test/calendar_piece_entry_test.dart
//
// 工资计算二期：日历「调整班次」面板里的计件「记一件」快捷入口。
// 计件模式 + 工资开关打开时出现，弹层默认日期是面板选中的那天，确定后落库
// 且工资页能看到同一条记录；开关关闭或非计件模式时入口不出现。
import 'dart:convert';

import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/piece_work.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/features/salary/salary_screen.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/fixed_clock.dart';
import 'support/calendar_test_support.dart';

String _pieceJson() => jsonEncode(
    const SalaryConfig(mode: SalaryPayMode.piece).toJson());

Future<void> _openPanel(WidgetTester tester, {int? day}) async {
  if (day != null) {
    await tester.tap(find.byKey(ValueKey('day-card-$day')));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const Key('info-card-shift-entry')));
  await tester.pumpAndSettle();
}

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() {
    L10n.locale = 'zh';
    salaryFeatureActive = false;
    supporterUnlockedMemory.value = false;
  });
  tearDown(() {
    salaryFeatureActive = false;
    supporterUnlockedMemory.value = false;
  });

  testWidgets('计件模式 + 开关打开：面板出现「记一件」，弹层默认所选那天，确定后落库并在工资页出现',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: _pieceJson(),
    });
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final repo = AppRepository(db);
    final pid = await repo.savePieceProcess(
        const PieceProcess(name: '车缝', unitPriceCents: 250, order: 0));
    await tester.pumpAndSettle();

    // 选中 10/20（不是「今天」10/15），从信息卡打开「调整班次」面板。
    await _openPanel(tester, day: 20);
    expect(find.byKey(const Key('shift-override-piece')), findsOneWidget);
    expect(find.text(L10n.salaryAddPiece), findsOneWidget);

    await tester.tap(find.byKey(const Key('shift-override-piece')));
    await tester.pumpAndSettle();

    // 计件录入弹层打开，日期默认就是面板选中的那一天。
    expect(find.text(L10n.salaryAddRecord), findsOneWidget);
    final chosen = DateTime(2026, 10, 20);
    expect(
      find.descendant(
        of: find.byKey(const Key('salary-piece-day')),
        matching: find.text(L10n.monthDayWeekday(chosen)),
      ),
      findsOneWidget,
      reason: '弹层默认日期要落在面板选中的那一天，而不是今天',
    );

    // 默认 1 件 → 加一次到 2 件 → 确定。
    await tester.tap(find.byKey(const Key('salary-piece-plus')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('salary-piece-save')));
    await tester.pumpAndSettle();

    final rows = await repo.listPieceEntries();
    expect(rows.length, 1);
    expect(rows.single.day, dayNumber(chosen));
    expect(rows.single.processId, pid);
    expect(rows.single.processName, '车缝');
    expect(rows.single.unitPriceCents, 250);
    expect(rows.single.count, 2);
    expect(find.text(L10n.salaryRecordSaved), findsOneWidget);

    // 工资页读同一张表：计件记录同步出现。
    await disposeCalendar(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: SalaryScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('salary-piece-row-${rows.single.id}')),
        findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        '¥5');

    await disposeCalendar(tester);
  });

  testWidgets('没有工序：点「记一件」只提示去设置里加，不弹录入层、不写库',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: _pieceJson(),
    });
    final db = await pumpCalendar(tester, 'day_night_rest_rest');

    await _openPanel(tester, day: 20);
    await tester.tap(find.byKey(const Key('shift-override-piece')));
    await tester.pumpAndSettle();

    expect(find.text(L10n.salaryProcessEmpty), findsOneWidget);
    expect(find.byKey(const Key('salary-piece-save')), findsNothing);
    expect(await AppRepository(db).listPieceEntries(), isEmpty);

    await disposeCalendar(tester);
  });

  testWidgets('工资功能开关关闭（计件配置还在）：面板不出现「记一件」，其余动作不变',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryConfigKey: _pieceJson(),
    });
    await pumpCalendar(tester, 'day_night_rest_rest');

    await _openPanel(tester, day: 20);
    expect(find.byKey(const Key('shift-override-piece')), findsNothing);
    expect(find.text(L10n.salaryAddPiece), findsNothing);
    // 原有动作保持原样。
    expect(find.byKey(const Key('shift-override-leave')), findsOneWidget);
    expect(find.byKey(const Key('shift-override-overtime')), findsOneWidget);

    await disposeCalendar(tester);
  });

  testWidgets('非计件模式（月薪）：即使工资功能打开也不出现「记一件」',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
              mode: SalaryPayMode.monthly, basicCents: 435000)
          .toJson()),
    });
    await pumpCalendar(tester, 'day_night_rest_rest');

    await _openPanel(tester, day: 20);
    expect(find.byKey(const Key('shift-override-piece')), findsNothing);
    expect(find.text(L10n.salaryAddPiece), findsNothing);
    expect(find.byKey(const Key('shift-override-leave')), findsOneWidget);
    expect(find.byKey(const Key('shift-override-overtime')), findsOneWidget);

    await disposeCalendar(tester);
  });
}
