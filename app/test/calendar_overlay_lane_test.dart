// 叠加二期 P0-1 / P1-4 / P1-5 的日历界面回归：
//   · 信息卡按轨显示各自请假 / 加班 / 调班备注；点哪一轨就只改那一套方案；
//   · 「只看某层」筛选只影响画面，不写库、不改叠加开关、不触发闹钟重排；
//   · 长按拖选时有叠加会先问目标层，写进 {scheduleId, day} 覆盖；
//     目标叠加在所选区间不生效 / 与主方案同套时拦下并提示。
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
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

import 'support/calendar_test_support.dart';
import 'support/fixed_clock.dart';

typedef _Fixture = ({
  AppDatabase db,
  AppRepository repo,
  int mainId,
  int overlayScheduleId,
  int overlayId,
});

Future<_Fixture> _pumpOverlayCalendar(
  WidgetTester tester, {
  DateTime? overlayStart,
  DateTime? overlayEnd,
  bool sameAsPrimary = false,
  Size size = const Size(420, 1600),
  double textScale = 1.0,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    kSupporterUnlockedKey: true,
    kOverlaySchedulesKey: true,
  });
  overlayFeatureActive = true;
  supporterUnlockedMemory.value = true;
  addTearDown(() {
    overlayFeatureActive = false;
    supporterUnlockedMemory.value = false;
  });

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final raw = sqlite3.sqlite3.openInMemory();
  final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  addTearDown(db.close);
  final repo = AppRepository(db);

  final mainId = await repo.saveSchedule(
    name: '主方案',
    anchorDate: dateOnly(appNow()),
    classes: const [
      ShiftClass(
        name: '白班',
        abbr: '白',
        startMinute: 8 * 60,
        endMinute: 20 * 60,
        color: 0xFF4C8DFF,
      ),
      ShiftClass(
        name: '休班',
        abbr: '休',
        isRest: true,
        color: 0xFF9AA0B4,
      ),
    ],
    cycle: const [0],
    makeCurrent: true,
    teamCount: 1,
    teamNames: const ['我'],
    ourTeamIndex: 0,
    teamOffsets: const [0],
  );
  final overlayScheduleId = sameAsPrimary
      ? mainId
      : await repo.saveSchedule(
          name: '副方案',
          anchorDate: dateOnly(appNow()),
          classes: const [
            ShiftClass(
              name: '夜班',
              abbr: '夜',
              startMinute: 20 * 60,
              endMinute: 8 * 60,
              color: 0xFF7A5CFF,
            ),
            ShiftClass(
              name: '副休',
              abbr: '副',
              isRest: true,
              color: 0xFF9AA0B4,
            ),
          ],
          cycle: const [0],
          makeCurrent: false,
          teamCount: 1,
          teamNames: const ['我'],
          ourTeamIndex: 0,
          teamOffsets: const [0],
        );
  final overlayId = await repo.addScheduleOverlay(
    scheduleId: overlayScheduleId,
    label: '兼职',
    color: 0xFF00AA00,
    startDate: overlayStart ?? DateTime(2026, 10, 1),
    endDate: overlayEnd ?? DateTime(2026, 10, 31),
  );

  await tester.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      builder: (BuildContext context, Widget? child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const CalendarScreen(),
    ),
  ));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('lane-filter-bar')), findsOneWidget,
      reason: '前置：叠加功能要真的装配进日历');
  return (
    db: db,
    repo: repo,
    mainId: mainId,
    overlayScheduleId: overlayScheduleId,
    overlayId: overlayId,
  );
}

String _shiftLine(WidgetTester tester, {int? slot}) => tester
    .widget<Text>(find.byKey(slot == null
        ? const Key('info-card-shift-line')
        : Key('info-card-shift-line-$slot')))
    .textSpan!
    .toPlainText();

void main() {
  useFixedNow();
  late Map<String, int> calls;

  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() {
    L10n.locale = 'zh';
    calls = <String, int>{};
    const settings = MethodChannel('com.daoban.shiftassistantpro/settings');
    const notifications =
        MethodChannel('dexterous.com/flutter/local_notifications');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(settings, (call) async {
      calls[call.method] = (calls[call.method] ?? 0) + 1;
      return null;
    });
    messenger.setMockMethodCallHandler(notifications, (call) async => null);
    addTearDown(() {
      messenger.setMockMethodCallHandler(settings, null);
      messenger.setMockMethodCallHandler(notifications, null);
    });
  });

  testWidgets('信息卡分轨显示各自请假与调班备注；点叠加行只改叠加方案', (tester) async {
    final f = await _pumpOverlayCalendar(tester);
    final day = dateOnly(kAnchor);
    final n = dayNumber(day);
    await f.repo.setDayExtra(n, DayExtraKind.leave, 360,
        scheduleId: f.mainId, leaveKind: 'annual', note: '主假备注');
    await f.repo.setDayExtra(n, DayExtraKind.leave, 240,
        scheduleId: f.overlayScheduleId, note: '副假备注');
    await f.repo.setDayNote(n, '主调班备注', scheduleId: f.mainId);
    await f.repo.setDayNote(n, '副调班备注', scheduleId: f.overlayScheduleId);
    await tester.pumpAndSettle();

    // 网格上两轨各一枚胶囊。
    expect(find.byKey(const ValueKey('day-chip-15-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-chip-15-1')), findsOneWidget);

    // 信息卡两行，各自带来源名与自己的请假读数。
    expect(find.byKey(const Key('info-card-shift-entry')), findsOneWidget);
    expect(find.byKey(const Key('info-card-shift-entry-1')), findsOneWidget);
    final mainLine = _shiftLine(tester);
    final overlayLine = _shiftLine(tester, slot: 1);
    expect(mainLine, contains('主方案 · 白班'));
    expect(mainLine, contains(L10n.extraLeaveLine(360, kind: 'annual')));
    expect(mainLine, isNot(contains(L10n.extraLeaveLine(240))));
    expect(overlayLine, contains('兼职 · 夜班'));
    expect(overlayLine, contains(L10n.extraLeaveLine(240)));
    expect(overlayLine, isNot(contains(L10n.extraLeaveLine(360))));

    // 备注逐轨各自成行，带来源前缀，互不串。
    expect(
      tester
          .widget<Text>(find.byKey(const Key('info-card-extra-note')))
          .data,
      contains('主方案 · 请假备注：主假备注'),
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('info-card-extra-note-1')))
          .data,
      contains('兼职 · 请假备注：副假备注'),
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('info-card-shift-note')))
          .data,
      contains('主方案 · 备注：主调班备注'),
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('info-card-shift-note-1')))
          .data,
      contains('兼职 · 备注：副调班备注'),
    );

    // 点叠加那一行 → 改班弹层列的是副方案的班次；选「副休」只写副方案覆盖。
    await tester.tap(find.byKey(const Key('info-card-shift-entry-1')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.adjustShift), findsOneWidget);
    expect(find.text('副休'), findsOneWidget);
    expect(find.text('休班'), findsNothing,
        reason: '列出的应该是叠加方案的班次定义，不是主方案的');
    await tester.tap(find.text('副休'));
    await tester.pumpAndSettle();

    expect(await f.repo.dayOverrideCountFor(f.overlayScheduleId), 1);
    expect(await f.repo.dayOverrideCountFor(f.mainId), 0);
    final chain = (await f.repo.getActiveSchedules())!.chain;
    final lanes = chain.shiftsOn(day);
    expect(lanes[0].shift.name, '白班');
    expect(lanes[1].shift.name, '副休');
    expect(lanes[1].adjusted, isTrue);
    expect(lanes[0].adjusted, isFalse);

    await disposeCalendar(tester);
  });

  testWidgets('叠加轨恢复轮转：只清叠加覆盖，两轨的调班备注都保留', (tester) async {
    final f = await _pumpOverlayCalendar(tester);
    final day = dateOnly(kAnchor);
    final n = dayNumber(day);
    final overlayClasses = await (f.db.select(f.db.shiftClassRows)
          ..where((t) => t.scheduleId.equals(f.overlayScheduleId)))
        .get();
    final mainClasses = await (f.db.select(f.db.shiftClassRows)
          ..where((t) => t.scheduleId.equals(f.mainId)))
        .get();
    await f.repo.setDayOverridesForSchedule(f.overlayScheduleId, [day],
        classId: overlayClasses.last.id);
    await f.repo.setDayOverridesForSchedule(f.mainId, [day],
        classId: mainClasses.last.id);
    await f.repo.setDayNote(n, '副调班备注', scheduleId: f.overlayScheduleId);
    await f.repo.setDayNote(n, '主调班备注', scheduleId: f.mainId);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('info-card-shift-entry-1')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.restoreRotation), findsOneWidget);
    await tester.tap(find.text(L10n.restoreRotation));
    await tester.pumpAndSettle();

    expect(await f.repo.dayOverrideCountFor(f.overlayScheduleId), 0,
        reason: '叠加轨的覆盖要撤掉');
    expect(await f.repo.dayOverrideCountFor(f.mainId), 1,
        reason: '恢复叠加轨不能动主方案的覆盖');
    final notes = await f.repo.listDayNotes();
    expect(notes[n]?[f.overlayScheduleId], '副调班备注',
        reason: '恢复轮转不该清掉叠加轨的调班备注');
    expect(notes[n]?[f.mainId], '主调班备注',
        reason: '另一轨的备注更不能动');

    await disposeCalendar(tester);
  });

  testWidgets('点叠加行请假：整天按叠加班次时长写入它自己的方案记录', (tester) async {
    final f = await _pumpOverlayCalendar(tester);
    final day = dateOnly(kAnchor);
    final n = dayNumber(day);

    await tester.tap(find.byKey(const Key('info-card-shift-entry-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shift-override-leave')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(L10n.confirm));
    await tester.pumpAndSettle();

    final extras = await f.repo.listDayExtras();
    expect(extras[n]?[f.overlayScheduleId]?.leaveMinutes, 720,
        reason: '叠加夜班 20:00–08:00 = 720 分钟');
    expect(extras[n]?[f.mainId], isNull,
        reason: '叠加请假不能写到主方案名下');
    expect(_shiftLine(tester, slot: 1),
        contains(L10n.extraLeaveLine(720)));
    expect(_shiftLine(tester), isNot(contains(L10n.extraLeaveLine(720))));

    await disposeCalendar(tester);
  });

  testWidgets('只看某层：筛选只改画面，不写库、不触发闹钟', (tester) async {
    final f = await _pumpOverlayCalendar(tester);
    final day = dateOnly(kAnchor);
    final n = dayNumber(day);
    await f.repo.setDayNote(n, '只属于主方案', scheduleId: f.mainId);
    await f.repo.setDayNote(n, '只属于叠加', scheduleId: f.overlayScheduleId);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('day-chip-15-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-chip-15-1')), findsOneWidget);
    expect(find.textContaining('只属于主方案'), findsOneWidget);
    expect(find.textContaining('只属于叠加'), findsOneWidget);

    calls.clear();
    await tester.tap(find.byKey(const Key('lane-filter-primary')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('day-chip-15-1')), findsNothing);
    expect(find.byKey(const ValueKey('day-chip-15')), findsOneWidget);
    expect(find.byKey(const Key('info-card-shift-entry-1')), findsNothing);
    expect(_shiftLine(tester), contains('白班'));
    expect(_shiftLine(tester), isNot(contains('夜班')));
    expect(find.textContaining('只属于主方案'), findsOneWidget);
    expect(find.textContaining('只属于叠加'), findsNothing);

    await tester.tap(find.byKey(Key('lane-filter-overlay-${f.overlayId}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('info-card-shift-entry-1')), findsNothing,
        reason: '只看叠加时这一轨本身就是第一行');
    expect(_shiftLine(tester), contains('兼职 · 夜班'));
    expect(_shiftLine(tester), isNot(contains('白班')));
    expect(find.textContaining('只属于叠加'), findsOneWidget);
    expect(find.textContaining('只属于主方案'), findsNothing);

    // 纯视图筛选：叠加仍旧启用、没写任何覆盖、没调用原生闹钟。
    final row = (await f.repo.listScheduleOverlays()).single;
    expect(row.enabled, isTrue);
    expect(await f.repo.dayOverrideCountFor(f.mainId), 0);
    expect(await f.repo.dayOverrideCountFor(f.overlayScheduleId), 0);
    expect(calls, isEmpty);

    await tester.tap(find.byKey(const Key('lane-filter-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-chip-15-1')), findsOneWidget);
    expect(find.textContaining('只属于主方案'), findsOneWidget);
    expect(find.textContaining('只属于叠加'), findsOneWidget);

    await disposeCalendar(tester);
  });

  testWidgets('长按拖选先选目标层：选叠加只写叠加方案的覆盖', (tester) async {
    final f = await _pumpOverlayCalendar(tester);
    await longPressDragCell(tester, rangeFirstDay, 1);

    expect(find.text(L10n.lanePickTitle), findsOneWidget);
    expect(find.widgetWithText(ListTile, L10n.lanePickPrimary), findsOneWidget);
    final overlayOption = find.widgetWithText(ListTile, '兼职');
    expect(overlayOption, findsOneWidget);
    await tester.tap(overlayOption);
    await tester.pumpAndSettle();

    expect(find.text(L10n.adjustShift), findsOneWidget);
    expect(find.text('副休'), findsOneWidget);
    await tester.tap(find.text('副休'));
    await tester.pumpAndSettle();

    expect(await f.repo.dayOverrideCountFor(f.overlayScheduleId), rangeSpan);
    expect(await f.repo.dayOverrideCountFor(f.mainId), 0);
    final overlayClass = (await f.db.select(f.db.shiftClassRows).get())
        .firstWhere((t) =>
            t.scheduleId == f.overlayScheduleId && t.name == '副休');
    final rows = await (f.db.select(f.db.shiftDayOverrides)
          ..where((t) => t.scheduleId.equals(f.overlayScheduleId)))
        .get();
    expect(rows, hasLength(rangeSpan));
    expect(rows.every((r) => r.classId == overlayClass.id), isTrue,
        reason: '应写副方案「副休」的班次 id');

    final chain = (await f.repo.getActiveSchedules())!.chain;
    final oct8 = DateTime(2026, 10, 8);
    final lanes = chain.shiftsOn(oct8);
    expect(lanes[1].shift.name, '副休');
    expect(lanes[1].adjusted, isTrue);
    expect(lanes[0].shift.name, '白班');
    expect(lanes[0].adjusted, isFalse);

    await disposeCalendar(tester);
  });

  testWidgets('目标叠加在拖选区间不生效：提示并拒绝写入', (tester) async {
    final f = await _pumpOverlayCalendar(
      tester,
      overlayStart: DateTime(2026, 10, 10),
      overlayEnd: DateTime(2026, 10, 31),
    );
    await longPressDragCell(tester, rangeFirstDay, 1);
    await tester.tap(find.widgetWithText(ListTile, '兼职'));
    await tester.pumpAndSettle();

    expect(find.text(L10n.overlayNotActiveRange), findsOneWidget);
    expect(find.text(L10n.adjustShift), findsNothing,
        reason: '校验失败不能进改班弹层');
    expect(await f.repo.dayOverrideCountFor(f.overlayScheduleId), 0);
    expect(await f.repo.dayOverrideCountFor(f.mainId), 0);

    await disposeCalendar(tester);
  });

  testWidgets('目标叠加与当天主方案同套：提示并拒绝写入', (tester) async {
    final f = await _pumpOverlayCalendar(tester, sameAsPrimary: true);
    await longPressDragCell(tester, rangeFirstDay, 1);
    await tester.tap(find.widgetWithText(ListTile, '兼职'));
    await tester.pumpAndSettle();

    expect(find.text(L10n.overlaySameAsPrimary), findsOneWidget);
    expect(find.text(L10n.adjustShift), findsNothing);
    expect(await f.repo.dayOverrideCountFor(f.mainId), 0);

    await disposeCalendar(tester);
  });

  testWidgets('360×780 窄屏：有叠加时筛选条出现且不溢出', (tester) async {
    final f = await _pumpOverlayCalendar(tester, size: const Size(360, 780));
    expect(find.byKey(const Key('lane-filter-bar')), findsOneWidget);
    expect(find.byKey(const Key('lane-filter-primary')), findsOneWidget);
    expect(find.byKey(Key('lane-filter-overlay-${f.overlayId}')), findsOneWidget);
    await tester.tap(find.byKey(Key('lane-filter-overlay-${f.overlayId}')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await disposeCalendar(tester);
  });

  testWidgets('多轨格日期与单轨格同基线（胶囊行占位固定为单轨自然高）', (tester) async {
    // 叠加只覆盖 15 日一天 → 15 日是两轨格（胶囊被 FittedBox 缩），14/16 日是单轨格。
    await _pumpOverlayCalendar(
      tester,
      overlayStart: DateTime(2026, 10, 15),
      overlayEnd: DateTime(2026, 10, 15),
    );
    expect(find.byKey(const ValueKey('day-chip-15-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-chip-15-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-chip-14')), findsOneWidget);

    Offset dateCenter(int day) => tester.getCenter(find.descendant(
        of: find.byKey(ValueKey('day-card-$day')),
        matching: find.text('$day')));

    final multi = dateCenter(15);
    final single = dateCenter(14);
    expect((multi.dy - single.dy).abs(), lessThanOrEqualTo(1.0),
        reason: '两轨格的日期不能因为胶囊行被缩而比单轨格下沉/上浮');

    await disposeCalendar(tester);
  });

  testWidgets('多轨格日期与单轨格同基线：系统 / App 字号放大（textScaler 1.5×）下同样对齐',
      (tester) async {
    // 复审①（2027-01-01）：多轨占位高必须乘根部 textScaler —— `Text` 内部会把
    // 字号再乘一次 textScaler，漏掉它的话大字号下单轨胶囊实际变高、占位不变，
    // 两格基线又错开（15 日两轨格 vs 14 日单轨格）。
    await _pumpOverlayCalendar(
      tester,
      overlayStart: DateTime(2026, 10, 15),
      overlayEnd: DateTime(2026, 10, 15),
      textScale: 1.5,
    );
    Offset dateCenter(int day) => tester.getCenter(find.descendant(
        of: find.byKey(ValueKey('day-card-$day')),
        matching: find.text('$day')));

    final multi = dateCenter(15);
    final single = dateCenter(14);
    expect((multi.dy - single.dy).abs(), lessThanOrEqualTo(1.0),
        reason: 'textScaler 1.5× 下两轨格日期也要与单轨格同基线');
    expect(tester.takeException(), isNull);

    await disposeCalendar(tester);
  });

  testWidgets('780×360 横屏：有叠加时筛选条出现且不溢出', (tester) async {
    final f = await _pumpOverlayCalendar(tester, size: const Size(780, 360));
    expect(find.byKey(const Key('lane-filter-bar')), findsOneWidget);
    expect(find.byKey(Key('lane-filter-overlay-${f.overlayId}')), findsOneWidget);
    await tester.tap(find.byKey(const Key('lane-filter-primary')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await disposeCalendar(tester);
  });
}
