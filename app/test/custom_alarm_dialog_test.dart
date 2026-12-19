// app/test/custom_alarm_dialog_test.dart
//
// 自定义闹钟弹窗与列表的新能力（v0.14.22）：
//
//   - 标题字段（可选、落库、列表与摘要里都带着它）；
//   - 第四档「按班次」：选班次 chip、默认补当天班次、缺名提示、规则不完整时
//     弹窗里写明校验原因（不再是按下按钮没反应）；
//   - 每周一天都没选时拦下保存并提示；
//   - 删除前先确认（D17），取消不删；
//   - 窄窗 320 宽下四段重复条不溢出。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/clock.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_dialog.dart';
import 'package:shiftassistantpro/core/widgets/glass_delete_button.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/custom_alarm_rule.dart';
import 'package:shiftassistantpro/domain/shift_ref.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/alarm/alarm_screen.dart';
import 'package:shiftassistantpro/features/alarm/custom_alarm_dialog.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

import 'support/fixed_clock.dart';

Future<void> _settle(WidgetTester tester, {int frames = 20}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

void _stubPluginChannels() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final channel in const [
    'dexterous.com/flutter/local_notifications',
    'com.daoban.shiftassistantpro/settings',
  ]) {
    messenger.setMockMethodCallHandler(
        MethodChannel(channel), (call) async => null);
  }
}

Future<AppDatabase> _pumpAlarmScreen(
  WidgetTester tester, {
  Size size = const Size(420, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final raw = sqlite3.sqlite3.openInMemory();
  final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  addTearDown(db.close);

  await AppRepository(db).saveSchedule(
    name: '测试方案',
    anchorDate: dateOnly(kAnchor),
    classes: const [
      ShiftClass(
        name: '早班',
        abbr: '早',
        startMinute: 8 * 60,
        endMinute: 16 * 60,
        color: 0xFF7A5CFF,
      ),
    ],
    cycle: const [0],
    makeCurrent: true,
    teamCount: 1,
    teamNames: const ['我'],
    teamOffsets: const [0],
  );

  await tester.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: const MaterialApp(home: AlarmScreen()),
  ));
  await _settle(tester);
  return db;
}

/// 直接挂一个只有按钮的宿主页，点按钮就打开新建弹窗（用来测没有排班表 /
/// 指定可选班次的情形，不走 AlarmScreen 的固定一套早班方案）。
Future<AppDatabase> _pumpDialogHost(
  WidgetTester tester, {
  List<ShiftChoice> shiftChoices = const [],
  String? fallbackShiftName,
  Size size = const Size(420, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final raw = sqlite3.sqlite3.openInMemory();
  final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  addTearDown(db.close);

  await tester.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              key: const Key('open-dialog'),
              onPressed: () => showCustomAlarmDialog(
                context,
                shiftChoices: shiftChoices,
                fallbackShiftName: fallbackShiftName,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.byKey(const Key('open-dialog')));
  await _settle(tester);
  return db;
}

Finder _inDialog(Finder matching) =>
    find.descendant(of: find.byType(GlassDialog), matching: matching);

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() {
    L10n.locale = 'zh';
    SharedPreferences.setMockInitialValues({});
    _stubPluginChannels();
  });

  testWidgets('新建：可填标题并选「按班次」，默认预选当天班次，保存后落库', (tester) async {
    final db = await _pumpAlarmScreen(tester);

    await tester.tap(find.text(L10n.newAlarm));
    await _settle(tester);
    expect(find.byKey(const Key('alarm-title-field')), findsOneWidget);
    for (final label in [L10n.once, L10n.daily, L10n.weekly, L10n.repeatShift]) {
      expect(find.text(label), findsOneWidget);
    }

    await tester.enterText(
        find.byKey(const Key('alarm-title-field')), '  大休出门  ');
    await tester.tap(find.text(L10n.repeatShift));
    await _settle(tester);

    // 按班次一档：给出「方案 · 班次」chip，且默认已经选中一个（今天班次）。
    expect(find.text('测试方案 · 早班'), findsOneWidget);
    expect(find.text(L10n.shiftAnchorHint), findsOneWidget);

    await tester.tap(find.text(L10n.add));
    await _settle(tester);

    final alarms = await AppRepository(db).listCustomAlarms();
    expect(alarms, hasLength(1));
    final a = alarms.single;
    expect(a.title, '大休出门');
    expect(a.repeatType, customRepeatShift);
    final sid = await AppRepository(db).currentScheduleId() ?? 0;
    expect(decodeShiftNames(a.shiftNames), [shiftRefKey(sid, '早班')]);
    expect(a.hour * 60 + a.minute, appNow().hour * 60 + appNow().minute);

    // 列表行：时间 + 标题一行，下面是统一的规则文案。
    expect(find.textContaining('大休出门'), findsWidgets);
    expect(find.text(L10n.everyShift(['早班'])), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('按班次：没有可选班次时给提示，保存被拦下并显示原因', (tester) async {
    final db = await _pumpDialogHost(tester);

    await tester.tap(find.text(L10n.repeatShift));
    await _settle(tester);
    expect(_inDialog(find.text(L10n.shiftRuleNoSchedule)), findsOneWidget);

    await tester.tap(find.text(L10n.add));
    await _settle(tester);
    expect(_inDialog(find.text(L10n.ruleNeedsShift)), findsOneWidget,
        reason: '规则不完整时要在弹窗里写明原因，不能静默无反应');
    expect(await AppRepository(db).listCustomAlarms(), isEmpty);
    expect(find.byType(GlassDialog), findsOneWidget, reason: '保存被拦下时弹窗不应关闭');

    await tester.tap(find.text(L10n.daily));
    await _settle(tester);
    await tester.tap(find.text(L10n.add));
    await _settle(tester);
    final alarms = await AppRepository(db).listCustomAlarms();
    expect(alarms, hasLength(1));
    expect(alarms.single.repeatType, customRepeatDaily);
    expect(alarms.single.title, '');
    expect(alarms.single.shiftNames, isNull);

    await _dispose(tester);
  });

  testWidgets('每周：一天都没选时保存被拦下，选上一天后能存', (tester) async {
    final db = await _pumpAlarmScreen(tester);

    await tester.tap(find.text(L10n.newAlarm));
    await _settle(tester);
    await tester.tap(find.text(L10n.weekly));
    await _settle(tester);

    // 切到每周时默认补「今天」（锚点是周四）。
    final todayLabel = L10n.weekday(kAnchor.weekday - 1);
    expect(find.text(todayLabel), findsOneWidget);
    final picker = find.byType(GestureDetector).evaluate().where((e) {
      final w = e.widget as GestureDetector;
      return w.child is AnimatedContainer;
    }).toList();
    expect(picker, hasLength(7), reason: '星期多选应当是一排七格');

    // 点掉唯一选中的今天 → 掩码归零。
    await tester.tap(find.text(todayLabel));
    await _settle(tester);
    await tester.tap(find.text(L10n.add));
    await _settle(tester);
    expect(_inDialog(find.text(L10n.ruleNeedsWeekday)), findsOneWidget);
    expect(await AppRepository(db).listCustomAlarms(), isEmpty);

    // 选上周一，再存一次就过。
    await tester.tap(find.text(L10n.weekday(0)));
    await _settle(tester);
    await tester.tap(find.text(L10n.add));
    await _settle(tester);
    final alarms = await AppRepository(db).listCustomAlarms();
    expect(alarms, hasLength(1));
    expect(alarms.single.repeatType, customRepeatWeekly);
    expect(alarms.single.weekdays, 1 << 0);

    await _dispose(tester);
  });

  testWidgets('编辑按班次闹钟：标题、规则与已选班次都回填，保存后更新', (tester) async {
    final db = await _pumpAlarmScreen(tester);
    await AppRepository(db).addCustomAlarm(
      hour: 6,
      minute: 30,
      repeatType: customRepeatShift,
      title: '大休出门',
      shiftNames: const ['早班'],
    );
    await _settle(tester);

    await tester.tap(find.byKey(const Key('custom-alarm-tile-1')));
    await _settle(tester);
    expect(find.text(L10n.editAlarm), findsOneWidget);

    final field = tester.widget<TextField>(
        find.byKey(const Key('alarm-title-field')));
    expect(field.controller!.text, '大休出门');
    expect(find.text(L10n.shiftRuleLegacy('早班')), findsOneWidget);
    expect(find.text(L10n.save), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('alarm-title-field')), '起床');
    await tester.tap(find.text(L10n.save));
    await _settle(tester);

    final alarms = await AppRepository(db).listCustomAlarms();
    expect(alarms, hasLength(1));
    expect(alarms.single.title, '起床');
    expect(alarms.single.repeatType, customRepeatShift);
    expect(decodeShiftNames(alarms.single.shiftNames), ['早班']);
    expect(find.textContaining('起床'), findsWidgets);

    await _dispose(tester);
  });

  testWidgets('列表与弹窗：选过的班次不在当前排班表里时给出缺名提示', (tester) async {
    final db = await _pumpAlarmScreen(tester);
    await AppRepository(db).addCustomAlarm(
      hour: 7,
      minute: 0,
      repeatType: customRepeatShift,
      title: '大休出门',
      shiftNames: const ['中班'],
    );
    await _settle(tester);

    expect(find.text(L10n.shiftRuleMissing(['中班'])), findsOneWidget);

    await tester.tap(find.byKey(const Key('custom-alarm-tile-1')));
    await _settle(tester);
    expect(_inDialog(find.text(L10n.shiftRuleMissing(['中班']))), findsOneWidget);
    // 缺名 chip 也在弹窗里，用户看得到选的是哪一条。
    expect(_inDialog(find.text('中班')), findsOneWidget);

    await tester.tap(find.text(L10n.cancel));
    await _settle(tester);

    await _dispose(tester);
  });

  testWidgets('删除闹钟：先确认（点明名字与时间），取消不删，确认才删', (tester) async {
    final db = await _pumpAlarmScreen(tester);
    await AppRepository(db).addCustomAlarm(
      hour: 6,
      minute: 30,
      repeatType: customRepeatDaily,
      title: '起床',
    );
    await _settle(tester);

    final tile = find.byKey(const Key('custom-alarm-tile-1'));
    final deleteBtn =
        find.descendant(of: tile, matching: find.byType(GlassDeleteButton));
    expect(deleteBtn, findsOneWidget);

    await tester.tap(deleteBtn);
    await _settle(tester);
    expect(find.text(L10n.deleteCustomAlarmTitle), findsOneWidget);
    expect(find.text(L10n.deleteCustomAlarmContent('起床', '06:30')),
        findsOneWidget);

    await tester.tap(find.text(L10n.cancel));
    await _settle(tester);
    expect(await AppRepository(db).listCustomAlarms(), hasLength(1));
    expect(find.byKey(const Key('custom-alarm-tile-1')), findsOneWidget);

    await tester.tap(deleteBtn);
    await _settle(tester);
    await tester.tap(find.text(L10n.delete));
    await _settle(tester);
    expect(await AppRepository(db).listCustomAlarms(), isEmpty);
    expect(find.byKey(const Key('custom-alarm-tile-1')), findsNothing);

    await _dispose(tester);
  });

  testWidgets('窄窗 320 宽：四段重复条与按班次 chip 都不溢出', (tester) async {
    await _pumpDialogHost(
      tester,
      size: const Size(320, 640),
      shiftChoices: [
        ShiftChoice.fromClass(
            const ShiftClass(name: '早班', abbr: '早', color: 0xFF7A5CFF)),
        ShiftChoice.fromClass(
            const ShiftClass(name: '大休', abbr: '休', isRest: true, color: 0xFF44AA88)),
      ],
      fallbackShiftName: '早班',
    );

    expect(tester.takeException(), isNull);
    expect(find.text(L10n.repeatShift), findsOneWidget);

    await tester.tap(find.text(L10n.repeatShift));
    await _settle(tester);
    expect(find.text('早班'), findsOneWidget);
    expect(find.text('大休'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _dispose(tester);
  });
}
