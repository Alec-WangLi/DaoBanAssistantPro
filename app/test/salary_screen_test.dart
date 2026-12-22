// app/test/salary_screen_test.dart
//
// 工资计算页：未配置引导、月薪明细与大数字、年视图、时薪补记、计件记一笔 /
// 改 / 删、日期性质覆盖、设置入口、320 宽不溢出、导出按钮状态。
//
// 夹具：2026-10-01 起「白班 12h、休」2 天循环，10/15 起 31 天里 16 天白班；
// 月薪基本工资 4350 元（时薪 25 元），不扣休息。
import 'dart:convert';

import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_segment.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/piece_work.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_model.dart'
    show SalaryResult, formatYuan;
import 'package:shiftassistantpro/domain/salary_reconcile.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/salary/salary_reconcile_cards.dart';
import 'package:shiftassistantpro/features/salary/salary_screen.dart';
import 'package:shiftassistantpro/features/stats/stats_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_settings_screen.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/fixed_clock.dart';
import 'support/plugin_channels.dart';

const _monthlyJson =
    '{"mode":"monthly","name":"张三","basicCents":435000}';

Future<AppDatabase> _seed(WidgetTester tester) async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await AppRepository(db).saveSchedule(
    name: '两班循环',
    anchorDate: DateTime.utc(2026, 10, 1),
    classes: const [
      ShiftClass(name: '白班', abbr: '白', startMinute: 8 * 60, endMinute: 20 * 60),
      ShiftClass(name: '休息', abbr: '休', isRest: true),
    ],
    cycle: const [0, 1],
    makeCurrent: true,
    teamCount: 1,
    teamNames: const ['我'],
    teamOffsets: const [0],
  );
  return db;
}

Future<void> _pump(WidgetTester tester, AppDatabase db,
    {Size size = const Size(420, 1800)}) async {
  stubPluginChannels();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ProviderScope(
    key: ValueKey(db),
    overrides: [databaseProvider.overrideWithValue(db)],
    child: const MaterialApp(home: SalaryScreen()),
  ));
  await tester.pumpAndSettle();
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 200,
      scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

String _grossText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('salary-gross'))).data!;

int _centsOfYuanText(String s) {
  final digits = s.replaceAll(RegExp(r'[^0-9.-]'), '');
  return (double.parse(digits) * 100).round();
}

String _yuanInput(int cents) => cents % 100 == 0
    ? (cents ~/ 100).toString()
    : (cents / 100).toStringAsFixed(2);

Future<void> _openReconcileSheet(WidgetTester tester) async {
  await _scrollTo(tester, find.byKey(const Key('salary-reconcile-row')));
  await tester.tap(find.byKey(const Key('salary-reconcile-row')));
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
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
    });
  });

  testWidgets('未配置：显示引导卡，点按钮进入设置页', (tester) async {
    final db = await _seed(tester);
    await _pump(tester, db);

    expect(find.text(L10n.salaryNoConfigTitle), findsOneWidget);
    expect(find.byKey(const Key('salary-gross')), findsNothing);
    expect(find.byKey(const Key('salary-open-settings')), findsOneWidget);

    await tester.tap(find.byKey(const Key('salary-open-settings')));
    await tester.pumpAndSettle();
    expect(find.byType(SalarySettingsScreen), findsOneWidget);
    expect(find.text(L10n.salarySettingsTitle), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('月薪：应发大数字、明细行、工时概览与口径卡折叠', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: _monthlyJson,
    });
    final db = await _seed(tester);
    await _pump(tester, db);

    // 10 月 16 个白班 × 12h，18 个休息日。10/1 是法定节假日：16 个班里有 10/1、10/3…（偶数日）
    // 10/1 是法定日（day 1 奇 → 白班），12h × 25 × 3 = 900 元另付。
    final gross = tester.widget<Text>(find.byKey(const Key('salary-gross')));
    expect(gross.data, isNotNull);
    expect(find.text(L10n.salaryLineBasic), findsOneWidget);
    expect(find.text(L10n.salaryBreakdown), findsOneWidget);
    expect(find.text(L10n.salaryHoursOverview), findsOneWidget);
    expect(find.byKey(const Key('salary-gross-row')), findsOneWidget);
    expect(find.byKey(const Key('salary-net-row')), findsNothing,
        reason: '没开社保个税时没有到手行');

    // 口径卡默认收起，点开后出现说明行。
    expect(find.text(L10n.salaryMethodDisclaimer), findsNothing);
    await _scrollTo(tester, find.byKey(const Key('salary-method-toggle')));
    await tester.tap(find.byKey(const Key('salary-method-toggle')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.salaryMethodDisclaimer), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('切年视图：12 个月相加，年视图里仍能回到月', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: _monthlyJson,
    });
    final db = await _seed(tester);
    await _pump(tester, db);
    final monthGross = tester.widget<Text>(find.byKey(const Key('salary-gross'))).data;

    await tester.tap(find.descendant(
        of: find.byType(GlassSegment), matching: find.text(L10n.statsYear)));
    await tester.pumpAndSettle();
    expect(find.text(L10n.statsYearLabel(2026)), findsWidgets);
    final yearGross = tester.widget<Text>(find.byKey(const Key('salary-gross'))).data;
    expect(yearGross, isNot(monthGross));

    await tester.tap(find.descendant(
        of: find.byType(GlassSegment), matching: find.text(L10n.statsMonth)));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        monthGross);

    await _dispose(tester);
  });

  testWidgets('时薪：没有排班也能记一笔时长，月视图即时更新', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
              mode: SalaryPayMode.hourly, hourlyRateCents: 3000)
          .toJson()),
    });
    final db = await _seed(tester);
    await _pump(tester, db);

    // 有排班时 10 月照排班工时算；找「计薪记录」卡并点添加。
    await _scrollTo(tester, find.byKey(const Key('salary-add-time')));
    await tester.tap(find.byKey(const Key('salary-add-time')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.salaryAddRecord), findsOneWidget);
    // 默认 8h → 点确定。
    await tester.tap(find.text(L10n.confirm));
    await tester.pumpAndSettle();

    final day = dayNumber(DateTime.utc(2026, 10, 15));
    final extras = await AppRepository(db).listDayExtras();
    expect(extras[day]?.values.first.overtimeMinutes, 480);

    await _dispose(tester);
  });

  testWidgets('计件：工序为空时提示；有工序后记一笔、改件数、删除', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
              mode: SalaryPayMode.piece)
          .toJson()),
    });
    final db = await _seed(tester);
    final repo = AppRepository(db);
    await _pump(tester, db);

    await _scrollTo(tester, find.byKey(const Key('salary-add-piece')));
    expect(find.text(L10n.salaryProcessEmpty), findsOneWidget);

    final pid = await repo.savePieceProcess(const PieceProcess(
        name: '车缝', unitPriceCents: 250, order: 0));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('salary-add-piece')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.salaryAddRecord), findsOneWidget);
    // 默认 1 件 → 加两次到 3 件。
    await tester.tap(find.byKey(const Key('salary-piece-plus')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('salary-piece-plus')));
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('salary-piece-count'))).data,
        '3');
    expect(tester.widget<Text>(find.byKey(const Key('salary-piece-amount'))).data,
        '¥7.50');
    await tester.tap(find.byKey(const Key('salary-piece-save')));
    await tester.pumpAndSettle();

    final rows = await repo.listPieceEntries();
    expect(rows.length, 1);
    expect(rows.single.count, 3);
    expect(rows.single.processId, pid);
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        '¥7.50');

    // 改件数：点这一行 → 减一件 → 确定。
    await tester.tap(find.byKey(Key('salary-piece-row-${rows.single.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('salary-piece-minus')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('salary-piece-save')));
    await tester.pumpAndSettle();
    final after = await repo.listPieceEntries();
    expect(after.single.count, 2);
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        '¥5');

    // 删除：点删除图标 → 确认。
    await tester.tap(find.byKey(Key('salary-piece-delete-${after.single.id}')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.salaryDeleteRecordTitle), findsOneWidget);
    await tester.tap(find.byKey(const Key('salary-piece-delete-confirm')));
    await tester.pumpAndSettle();
    expect(await repo.listPieceEntries(), isEmpty);
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        '¥0');

    await _dispose(tester);
  });

  testWidgets('逐日覆盖：加一条休息日 → 写入 prefs，清掉 → 移除', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: _monthlyJson,
    });
    final db = await _seed(tester);
    await _pump(tester, db);

    await _scrollTo(tester, find.byKey(const Key('salary-override-add')));
    await tester.tap(find.byKey(const Key('salary-override-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('salary-override-kind-restday')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('salary-override-save')));
    await tester.pumpAndSettle();

    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(kSalaryDayOverridesKey) ?? '';
    // 今天 10/15：排班是白班（day 15 奇），覆盖成休息日后当天 12h 按 200%。
    expect(raw, contains('"${dayNumber(DateTime.utc(2026, 10, 15))}":"restday"'));

    await tester.tap(find.byKey(
        Key('salary-override-clear-${dayNumber(DateTime.utc(2026, 10, 15))}')));
    await tester.pumpAndSettle();
    final after = sp.getString(kSalaryDayOverridesKey) ?? '';
    expect(after.contains('restday'), isFalse);

    await _dispose(tester);
  });

  testWidgets('AppBar：导出按钮已配置可用、设置按钮进设置页', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: _monthlyJson,
    });
    final db = await _seed(tester);
    await _pump(tester, db);

    final export = tester.widget<IconButton>(
        find.byKey(const Key('salary-export-button')));
    expect(export.onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('salary-settings-button')));
    await tester.pumpAndSettle();
    expect(find.byType(SalarySettingsScreen), findsOneWidget);
    // 设置表单带入了当前配置。
    expect(find.text('4350'), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('320 宽：各区块不溢出', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
              mode: SalaryPayMode.monthly,
              name: '张三',
              basicCents: 435000,
              fixedCents: 50000,
              socialEnabled: true,
              taxEnabled: true)
          .toJson()),
    });
    final db = await _seed(tester);
    await _pump(tester, db, size: const Size(320, 1800));
    await _scrollTo(tester, find.byKey(const Key('salary-method-toggle')));
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('日薪：有排班时按天出勤，法定日合计补到 300%', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(
          const SalaryConfig(mode: SalaryPayMode.daily, dailyRateCents: 20000)
              .toJson()),
    });
    final db = await _seed(tester);
    await _pump(tester, db);
    expect(find.text(L10n.salaryRecords), findsOneWidget);
    expect(find.byKey(const Key('salary-add-time')), findsOneWidget);
    // 16 个出勤日 × 200 = 3200；其中 10/1、10/3 是法定日，各补 200% → 800；
    // 其余 14 个工作日 12h 超 8h 各 4h × 25 元 × 1.5 = 150 → 2100；合计 6100。
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        '¥6,100');
    await _dispose(tester);
  });

  testWidgets('统计页入口卡：只在本月有配置时显示金额，点进工资页；未解锁不显示', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    salaryFeatureActive = false;
    final db = await _seed(tester);
    stubPluginChannels();
    tester.view.physicalSize = const Size(420, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      key: ValueKey(db),
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: StatsScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stats-salary-entry')), findsNothing,
        reason: '默认关：统计页没有工资入口');

    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: _monthlyJson,
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(appSettingsProvider.notifier);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpWidget(ProviderScope(
      key: ValueKey(db),
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: StatsScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stats-salary-entry')), findsOneWidget);
    expect(
        tester
            .widget<Text>(find.byKey(const Key('stats-salary-entry-amount')))
            .data,
        startsWith('¥'));
    final entry = find.byKey(const Key('stats-salary-entry'));
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(SalaryScreen), findsOneWidget);

    await _dispose(tester);
  });

  // ── v0.15.9：本月变动与对账 / 年度对账 ─────────────────────────────────────

  testWidgets('v0.15.9 本月变动与对账卡：覆盖 / 年终奖 / 未录入，编辑奖金覆盖并恢复默认',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
        mode: SalaryPayMode.monthly,
        name: '张三',
        basicCents: 435000,
        bonusCents: 100000,
        monthlyBonusOverrides: {202610: 80000},
        yearEndBonuses: {202610: 200000},
        taxEnabled: true,
      ).toJson()),
    });
    final db = await _seed(tester);
    await _pump(tester, db);

    expect(find.text(L10n.salaryMonthlyChangesTitle), findsOneWidget);
    expect(find.text(L10n.salaryBonusOverrideValue(formatYuan(80000))),
        findsOneWidget);
    expect(find.text(L10n.salaryBonusDefaultHint(formatYuan(100000))),
        findsOneWidget);
    // v0.15.10：开了个税且有年终奖时，提示只在警告卡里出现一次，行下不再重复。
    expect(find.byKey(const Key('salary-year-end-tax-hint')), findsNothing);
    expect(find.text(L10n.salaryWarnYearEndBonusTax), findsOneWidget);
    expect(find.text(L10n.salaryReconcileNotRecorded), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('salary-year-end-row')),
            matching: find.text(formatYuan(200000))),
        findsOneWidget);

    // 编辑本月奖金覆盖：800 → 900。
    await _scrollTo(tester, find.byKey(const Key('salary-month-bonus-row')));
    await tester.tap(find.byKey(const Key('salary-month-bonus-row')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextField>(
                find.byKey(const Key('salary-bonus-override-amount')))
            .controller!
            .text,
        '800');
    await tester.enterText(
        find.byKey(const Key('salary-bonus-override-amount')), '900');
    await tester.pump();
    await tester.tap(find.byKey(const Key('salary-bonus-override-save')));
    await tester.pumpAndSettle();
    var sp = await SharedPreferences.getInstance();
    var cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.monthlyBonusOverrides, {202610: 90000});
    expect(cfg.yearEndBonuses, {202610: 200000}, reason: '年终奖不被奖金编辑冲掉');
    expect(find.text(L10n.salaryBonusOverrideValue(formatYuan(90000))),
        findsOneWidget);

    // 再打开 → 恢复默认：覆盖删掉，回到默认 ¥1,000。
    await tester.tap(find.byKey(const Key('salary-month-bonus-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('salary-bonus-override-reset')));
    await tester.pumpAndSettle();
    sp = await SharedPreferences.getInstance();
    cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.monthlyBonusOverrides, isEmpty);
    expect(
        find.descendant(
            of: find.byKey(const Key('salary-month-bonus-row')),
            matching: find.text(formatYuan(100000))),
        findsOneWidget);
    expect(find.text(L10n.salaryBonusDefaultHint(formatYuan(100000))),
        findsNothing);

    // 年终奖改 1500，再清零。
    await tester.tap(find.byKey(const Key('salary-year-end-row')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('salary-year-end-amount')), '1500');
    await tester.pump();
    await tester.tap(find.byKey(const Key('salary-year-end-save')));
    await tester.pumpAndSettle();
    sp = await SharedPreferences.getInstance();
    cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.yearEndBonuses, {202610: 150000});
    expect(
        find.descendant(
            of: find.byKey(const Key('salary-year-end-row')),
            matching: find.text(formatYuan(150000))),
        findsOneWidget);

    await tester.tap(find.byKey(const Key('salary-year-end-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('salary-year-end-clear')));
    await tester.pumpAndSettle();
    sp = await SharedPreferences.getInstance();
    cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.yearEndBonuses, isEmpty);
    expect(
        find.descendant(
            of: find.byKey(const Key('salary-year-end-row')),
            matching: find.text(formatYuan(0))),
        findsOneWidget);
    expect(find.text(L10n.salaryWarnYearEndBonusTax), findsNothing);
    await _dispose(tester);
  });

  testWidgets('v0.15.10 月卡：年终奖为 0 时不显示年终奖个税提示', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
        mode: SalaryPayMode.monthly,
        name: '张三',
        basicCents: 435000,
        bonusCents: 100000,
        taxEnabled: true,
      ).toJson()),
    });
    final db = await _seed(tester);
    await _pump(tester, db);
    await _scrollTo(tester, find.byKey(const Key('salary-year-end-row')));
    expect(
        find.descendant(
            of: find.byKey(const Key('salary-year-end-row')),
            matching: find.text(formatYuan(0))),
        findsOneWidget);
    expect(find.byKey(const Key('salary-year-end-tax-hint')), findsNothing);
    expect(find.text(L10n.salaryWarnYearEndBonusTax), findsNothing);
    await _dispose(tester);
  });

  testWidgets('v0.15.9 对账：记入本月奖金写回实际收入与覆盖，卡片随即显示已对上',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
        mode: SalaryPayMode.monthly,
        name: '张三',
        basicCents: 435000,
        bonusCents: 100000,
      ).toJson()),
    });
    final db = await _seed(tester);
    await _pump(tester, db);
    final est = _centsOfYuanText(_grossText(tester));
    final actual = est + 20000;
    await _openReconcileSheet(tester);
    expect(find.text(L10n.salaryReconcileTitle), findsOneWidget);
    await tester.enterText(
        find.byKey(const Key('salary-reconcile-actual')), _yuanInput(actual));
    await tester.pump();
    expect(find.text(L10n.salaryReconcileDiffValue('+¥200')), findsOneWidget);
    await tester.tap(find.byKey(const Key('salary-reconcile-bonus')));
    await tester.pumpAndSettle();
    final sp = await SharedPreferences.getInstance();
    expect(salaryMonthlyActualsFromJson(sp.getString(kSalaryMonthlyActualsKey)),
        {202610: actual});
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.monthlyBonusOverrides[202610], 120000);
    expect(cfg.monthAdjustments, isEmpty);
    expect(find.text(L10n.salaryReconcileMatched), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('v0.15.9 对账：记入补发 / 补扣写回 monthAdjustments', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
        mode: SalaryPayMode.monthly,
        name: '张三',
        basicCents: 435000,
        bonusCents: 100000,
      ).toJson()),
    });
    final db = await _seed(tester);
    await _pump(tester, db);
    final est = _centsOfYuanText(_grossText(tester));
    final actual = est - 10000;
    await _openReconcileSheet(tester);
    await tester.enterText(
        find.byKey(const Key('salary-reconcile-actual')), _yuanInput(actual));
    await tester.pump();
    expect(find.text(L10n.salaryReconcileDiffValue('-¥100')), findsOneWidget);
    await tester.tap(find.byKey(const Key('salary-reconcile-adjust')));
    await tester.pumpAndSettle();
    final sp = await SharedPreferences.getInstance();
    expect(salaryMonthlyActualsFromJson(sp.getString(kSalaryMonthlyActualsKey)),
        {202610: actual});
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.monthAdjustments, {202610: -10000});
    expect(cfg.monthlyBonusOverrides, isEmpty);
    expect(find.text(L10n.salaryReconcileMatched), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('v0.15.9 对账：只记实际收入不改计算，差额保留在卡片上', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
        mode: SalaryPayMode.monthly,
        name: '张三',
        basicCents: 435000,
        bonusCents: 100000,
      ).toJson()),
    });
    final db = await _seed(tester);
    await _pump(tester, db);
    final est = _centsOfYuanText(_grossText(tester));
    final actual = est + 5000;
    await _openReconcileSheet(tester);
    await tester.enterText(
        find.byKey(const Key('salary-reconcile-actual')), _yuanInput(actual));
    await tester.pump();
    expect(find.text(L10n.salaryReconcileDiffValue('+¥50')), findsOneWidget);
    await tester.tap(find.byKey(const Key('salary-reconcile-keep')));
    await tester.pumpAndSettle();
    final sp = await SharedPreferences.getInstance();
    expect(salaryMonthlyActualsFromJson(sp.getString(kSalaryMonthlyActualsKey)),
        {202610: actual});
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.monthAdjustments, isEmpty);
    expect(cfg.monthlyBonusOverrides, isEmpty);
    expect(find.text(L10n.salaryReconcileDiffValue('+¥50')), findsOneWidget);
    expect(
        find.text(L10n.salaryReconcileActualDetail(
            formatYuan(actual), formatYuan(est))),
        findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('v0.15.9 对账：录入与估算相同 → 弹层与卡片都显示已对上', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
        mode: SalaryPayMode.monthly,
        name: '张三',
        basicCents: 435000,
        bonusCents: 100000,
      ).toJson()),
    });
    final db = await _seed(tester);
    await _pump(tester, db);
    final est = _centsOfYuanText(_grossText(tester));
    await _openReconcileSheet(tester);
    await tester.enterText(
        find.byKey(const Key('salary-reconcile-actual')), _yuanInput(est));
    await tester.pump();
    expect(find.text(L10n.salaryReconcileMatched), findsOneWidget);
    expect(find.byKey(const Key('salary-reconcile-bonus')), findsNothing);
    await tester.tap(find.byKey(const Key('salary-reconcile-keep')));
    await tester.pumpAndSettle();
    final sp = await SharedPreferences.getInstance();
    expect(salaryMonthlyActualsFromJson(sp.getString(kSalaryMonthlyActualsKey)),
        {202610: est});
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.monthAdjustments, isEmpty);
    expect(cfg.monthlyBonusOverrides, isEmpty);
    expect(find.text(L10n.salaryReconcileMatched), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('v0.15.9 年视图年度对账：已录 / 未录、全年收入录入与清除', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: _monthlyJson,
      kSalaryMonthlyActualsKey:
          salaryMonthlyActualsToJson(const {202601: 500000, 202602: 520000}),
      kSalaryAnnualActualsKey: salaryAnnualActualsToJson(const {2026: 6200000}),
    });
    final db = await _seed(tester);
    await _pump(tester, db);
    await tester.tap(find.descendant(
        of: find.byType(GlassSegment), matching: find.text(L10n.statsYear)));
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.byKey(const Key('salary-year-recorded')));
    expect(find.text(L10n.salaryYearReconcileTitle), findsOneWidget);
    expect(find.byKey(const Key('salary-year-estimated')), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('salary-year-recorded')),
            matching: find.text(L10n.salaryYearReconcileRecordedValue(
                2, formatYuan(1020000)))),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('salary-year-missing')),
            matching: find.text(L10n.salaryYearReconcileMissingValue(10))),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('salary-year-income-row')),
            matching: find.text(formatYuan(6200000))),
        findsOneWidget);
    expect(find.byKey(const Key('salary-year-annual-diff')), findsOneWidget);

    await tester.tap(find.byKey(const Key('salary-year-income-row')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextField>(
                find.byKey(const Key('salary-year-income-amount')))
            .controller!
            .text,
        '62000');
    await tester.enterText(
        find.byKey(const Key('salary-year-income-amount')), '61000');
    await tester.pump();
    await tester.tap(find.byKey(const Key('salary-year-income-save')));
    await tester.pumpAndSettle();
    var sp = await SharedPreferences.getInstance();
    expect(salaryAnnualActualsFromJson(sp.getString(kSalaryAnnualActualsKey)),
        {2026: 6100000});
    expect(
        find.descendant(
            of: find.byKey(const Key('salary-year-income-row')),
            matching: find.text(formatYuan(6100000))),
        findsOneWidget);

    await tester.tap(find.byKey(const Key('salary-year-income-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('salary-year-income-clear')));
    await tester.pumpAndSettle();
    sp = await SharedPreferences.getInstance();
    expect(salaryAnnualActualsFromJson(sp.getString(kSalaryAnnualActualsKey)),
        isEmpty);
    expect(
        find.descendant(
            of: find.byKey(const Key('salary-year-income-row')),
            matching: find.text(L10n.salaryReconcileNotRecorded)),
        findsOneWidget);
    expect(find.byKey(const Key('salary-year-annual-diff')), findsNothing);
    await _dispose(tester);
  });

  testWidgets('v0.15.9 年度对账卡：12 个月都录且差额为 0 → 全年对上提示', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSalaryMonthlyActualsKey: salaryMonthlyActualsToJson({
        for (var m = 1; m <= 12; m++) 2026 * 100 + m: 500000,
      }),
    });
    stubPluginChannels();
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final months = <SalaryResult>[
      for (var m = 1; m <= 12; m++)
        SalaryResult(
          fromDay: dayNumber(DateTime.utc(2026, m, 1)),
          toDay: dayNumber(DateTime.utc(2026, m, 1)),
          grossBeforeTaxCents: 500000,
        ),
    ];
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SalaryYearReconcileCard(year: 2026, months: months),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(L10n.salaryYearReconcileAllMatched), findsOneWidget);
    expect(find.text(L10n.salaryYearReconcileNotMatchedHint), findsNothing);
    expect(
        find.text(L10n.salaryYearReconcileRecordedValue(
            12, formatYuan(6000000))),
        findsOneWidget);
    expect(find.text(L10n.salaryYearReconcileMissingValue(0)), findsOneWidget);
    expect(find.text(formatYuan(0)), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('v0.15.9 时薪模式：本月变动与对账卡同样显示并能对账', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
        mode: SalaryPayMode.hourly,
        hourlyRateCents: 3000,
      ).toJson()),
    });
    final db = await _seed(tester);
    await _pump(tester, db);
    expect(find.text(L10n.salaryMonthlyChangesTitle), findsOneWidget);
    final est = _centsOfYuanText(_grossText(tester));
    final actual = est + 1000;
    await _openReconcileSheet(tester);
    await tester.enterText(
        find.byKey(const Key('salary-reconcile-actual')), _yuanInput(actual));
    await tester.pump();
    expect(find.text(L10n.salaryReconcileDiffValue('+¥10')), findsOneWidget);
    await tester.tap(find.byKey(const Key('salary-reconcile-keep')));
    await tester.pumpAndSettle();
    final sp = await SharedPreferences.getInstance();
    expect(salaryMonthlyActualsFromJson(sp.getString(kSalaryMonthlyActualsKey)),
        {202610: actual});
    expect(find.text(L10n.salaryReconcileDiffValue('+¥10')), findsOneWidget);
    await _dispose(tester);
  });
}
