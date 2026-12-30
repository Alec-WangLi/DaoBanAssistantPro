// app/test/rest_override_leave_ui_test.dart
//
// 批次 B（2026-12-30）界面回归：
//   B1 整天请假替换日历格子胶囊 / 信息卡 / 桌面小组件 / 闹钟页未来 30 天；
//      部分请假、年假落休班日不替换；加班标记保留；多轨只替换请假轨。
//   B2 无休班方案弹层出现「休息」选项（写 -1 哨兵），有休班的方案不额外显示。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/day_leave_display.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/calendar/calendar_lane_view.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/features/calendar/shift_override_picker.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;
import 'package:shiftassistantpro/features/widget/widget_snapshot.dart';

import 'support/fixed_clock.dart';
import 'support/calendar_test_support.dart';

String _chipText(WidgetTester tester, int day) {
  final f = find.descendant(
      of: find.byKey(ValueKey('day-chip-$day')), matching: find.byType(Text));
  return tester.widget<Text>(f.first).data ?? '';
}

bool _cellHasLeaf(WidgetTester tester, int day, String leaf) {
  final card = find.byKey(ValueKey('day-card-$day'));
  for (final t in tester
      .widgetList<Text>(find.descendant(of: card, matching: find.byType(Text)))) {
    final ts = t.textSpan;
    if (ts == null) continue;
    var hit = false;
    ts.visitChildren((span) {
      if (span is TextSpan && span.text == leaf) hit = true;
      return true;
    });
    if (hit) return true;
  }
  return false;
}

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() {
    L10n.locale = 'zh';
    SharedPreferences.setMockInitialValues({});
  });

  // 2026-10-15 是白班（08:30–20:30，720 分钟）；16 夜班；17、18 休班。
  const int day = 15;

  testWidgets('B1 整天请假：格子胶囊换成「假」，原班次不再显示；信息卡显示请假',
      (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    await repo.setDayExtra(dayNumber(DateTime(2026, 10, day)), DayExtraKind.leave,
        720,
        scheduleId: sid, leaveKind: 'personal');
    await tester.pumpAndSettle();

    expect(_chipText(tester, day), L10n.leaveKindShort('personal'),
        reason: '整天请假胶囊显示假别首字');
    final line = tester
        .widget<Text>(find.byKey(const Key('info-card-shift-line')))
        .textSpan!
        .toPlainText();
    expect(line, contains(L10n.leaveKindLabel('personal')));
    expect(line, isNot(contains('白班')), reason: '整天请假替换原班次');

    await disposeCalendar(tester);
  });

  testWidgets('B1 部分请假不替换：胶囊仍是原班次', (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    await repo.setDayExtra(dayNumber(DateTime(2026, 10, day)), DayExtraKind.leave,
        240,
        scheduleId: sid);
    await tester.pumpAndSettle();

    expect(_chipText(tester, day), '白');

    await disposeCalendar(tester);
  });

  testWidgets('B1 年假落在休班日不替换：保留「休」胶囊 +「年」标记', (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    // 17 日（周六）是休班。
    await repo.setDayExtra(dayNumber(DateTime(2026, 10, 17)), DayExtraKind.leave,
        1440,
        scheduleId: sid, leaveKind: 'annual', days: 1);
    await tester.pumpAndSettle();

    expect(_chipText(tester, 17), '休');
    expect(_cellHasLeaf(tester, 17, '${L10n.leaveKindShort('annual')} '),
        isTrue);

    await disposeCalendar(tester);
  });

  testWidgets('B1 整天请假 + 当天加班：「加」标记保留', (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    await repo.setDayExtra(dayNumber(DateTime(2026, 10, day)), DayExtraKind.leave,
        720,
        scheduleId: sid);
    await repo.setDayExtra(dayNumber(DateTime(2026, 10, day)),
        DayExtraKind.overtime, 120,
        scheduleId: sid);
    await tester.pumpAndSettle();

    expect(_chipText(tester, day), '假');
    expect(_cellHasLeaf(tester, day, '${L10n.cellOvertimeTag} '), isTrue,
        reason: '同一天晚上加班的「加」标记要保留');

    await disposeCalendar(tester);
  });

  test('B1 多轨按轨替换：只替换有整天请假记录的那一轨', () {
    final main = ShiftSchedule(
      name: '主',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
            id: 1,
            name: '白班',
            abbr: '白',
            startMinute: 480,
            endMinute: 1200),
      ],
      cycle: const [0],
    );
    final extra = ShiftSchedule(
      name: '副',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
            id: 2,
            name: '夜班',
            abbr: '夜',
            startMinute: 1200,
            endMinute: 480),
      ],
      cycle: const [0],
    );
    final chain = ScheduleChain(
      fallback: main,
      fallbackId: 1,
      overlays: [
        ScheduleOverlay(
          id: 7,
          scheduleId: 2,
          label: '兼职',
          schedule: extra,
          startDate: DateTime.utc(2026, 1, 1),
          endDate: DateTime.utc(2026, 1, 31),
        ),
      ],
    );
    final d = DateTime(2026, 1, 2);
    final view = buildLaneDayView(
      chain: chain,
      date: d,
      filter: LaneViewFilter.all,
      extras: {
        dayNumber(d): {1: const DayExtra(leaveMinutes: 720)},
      },
      notes: const {},
    );
    expect(view.entries, hasLength(2));
    expect(displayShiftOf(view.entries[0].shift, view.entryExtras[0]).name,
        L10n.leave);
    expect(displayShiftOf(view.entries[0].shift, view.entryExtras[0]).color,
        kLeaveDisplayColor);
    expect(displayShiftOf(view.entries[1].shift, view.entryExtras[1]).name,
        '夜班', reason: '叠加轨没有请假记录，照常显示');
  });

  test('B1 桌面小组件快照：整天请假显示假别名、按休班、无时间', () {
    final d = DateTime(2026, 10, 15);
    final s = ShiftSchedule(
      name: '主',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
            id: 1,
            name: '白班',
            abbr: '白',
            startMinute: 480,
            endMinute: 1200,
            color: 0xFF4C8DFF),
      ],
      cycle: const [0],
    );
    final snap = buildWidgetSnapshot(
      chain: ScheduleChain(fallback: s, fallbackId: 1),
      now: d,
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
      dayExtras: {
        dayNumber(d): {1: const DayExtra(leaveMinutes: 720, leaveKind: 'annual')},
      },
    );
    final row = (snap['days']! as List).cast<Map>().firstWhere(
        (r) => r['day'] == dayNumber(d));
    expect(row['shiftName'], L10n.leaveKindLabel('annual'));
    expect(row['mainShiftName'], L10n.leaveKindLabel('annual'));
    expect(row['mainIsRest'], isTrue);
    expect(row['mainTimeRange'], isNull);
    expect(row['color'], kLeaveDisplayColor);
    expect(row['workStartMs'], isNull);
  });

  testWidgets('B2 无休班方案弹层出现「休息」，选中写 -1 哨兵、恢复轮转清掉',
      (tester) async {
    final db = await pumpCalendar(tester, 'two_shift_weekly');
    await tester.tap(find.byKey(const Key('info-card-shift-entry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shift-override-rest')), findsOneWidget);

    await tester.tap(find.byKey(const Key('shift-override-rest')));
    await tester.pumpAndSettle();
    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    final rows = await repo.getActiveSchedule();
    expect(rows!.dayOverrides[dayNumber(DateTime(2026, 10, day))],
        kRestOverrideClassId);
    expect(rows.shiftOn(DateTime(2026, 10, day))!.isRest, isTrue);
    expect(_chipText(tester, day), L10n.restShort);

    // 再开弹层：恢复轮转清掉 -1，回到轮转。
    await tester.tap(find.byKey(const Key('info-card-shift-entry')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(L10n.restoreRotation));
    await tester.pumpAndSettle();
    final after = await repo.getActiveSchedule();
    expect(after!.dayOverrides.containsKey(dayNumber(DateTime(2026, 10, day))),
        isFalse);
    expect(after.shiftOn(DateTime(2026, 10, day))!.isRest, isFalse);
    expect(sid, isNonZero);

    await disposeCalendar(tester);
  });

  testWidgets('B2 有休班班次的方案不额外显示「休息」选项', (tester) async {
    await pumpCalendar(tester, 'day_night_rest_rest');
    await tester.tap(find.byKey(const Key('info-card-shift-entry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shift-override-rest')), findsNothing);
    await disposeCalendar(tester);
  });

  testWidgets('B2 弹层返回 rest intent', (tester) async {
    ShiftOverrideChoice? result;
    final noRest = ShiftSchedule(
      name: '无休',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
            name: '白班',
            abbr: '白',
            startMinute: 480,
            endMinute: 1200),
      ],
      cycle: const [0],
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showShiftOverridePicker(
                context,
                schedule: noRest,
                from: DateTime(2026, 10, 15),
                to: DateTime(2026, 10, 15),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shift-override-rest')));
    await tester.pumpAndSettle();
    expect(result!.intent, ShiftOverrideIntent.rest);
  });

  // ── 多轨：主方案 + 叠加（2026-12-30 审查补） ──
  Future<(AppDatabase, AppRepository, int, int)> pumpOverlay(
      WidgetTester tester,
      {required List<ShiftClass> mainClasses,
      required List<int> mainCycle}) async {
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
    final raw = sqlite3.sqlite3.openInMemory();
    final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
    addTearDown(db.close);
    final repo = AppRepository(db);
    final mainId = await repo.saveSchedule(
      name: '主方案',
      anchorDate: dateOnly(kAnchor),
      classes: mainClasses,
      cycle: mainCycle,
      makeCurrent: true,
      teamCount: 1,
      teamNames: const ['我'],
      ourTeamIndex: 0,
      teamOffsets: const [0],
    );
    final overlaySid = await repo.saveSchedule(
      name: '副方案',
      anchorDate: dateOnly(kAnchor),
      classes: const [
        ShiftClass(
            name: '夜班',
            abbr: '夜',
            startMinute: 20 * 60,
            endMinute: 8 * 60,
            color: 0xFF7A5CFF),
      ],
      cycle: const [0],
      makeCurrent: false,
      teamCount: 1,
      teamNames: const ['我'],
      ourTeamIndex: 0,
      teamOffsets: const [0],
    );
    await repo.addScheduleOverlay(
      scheduleId: overlaySid,
      label: '兼职',
      startDate: DateTime(2026, 10, 1),
      endDate: DateTime(2026, 10, 31),
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: CalendarScreen()),
    ));
    await tester.pumpAndSettle();
    return (db, repo, mainId, overlaySid);
  }

  testWidgets('多轨：主轨休班 + 叠加轨整天请假 → 格子显示主轨「休」，不显示叠加轨「假」',
      (tester) async {
    final (_, repo, mainId, overlaySid) = await pumpOverlay(
      tester,
      mainClasses: const [
        ShiftClass(
            name: '白班',
            abbr: '白',
            startMinute: 8 * 60,
            endMinute: 20 * 60,
            color: 0xFF4C8DFF),
        ShiftClass(name: '休班', abbr: '休', isRest: true, color: 0xFF9AA0B4),
      ],
      mainCycle: const [0, 1],
    );
    final d = dateOnly(kAnchor);
    final n = dayNumber(d);
    // 主轨 15 日改成休班（白/休轮转，anchor 当天 cycle[0]=白，覆盖成休班下标 1）。
    final mainDomain = (await repo.getActiveSchedule())!;
    final restIdx = mainDomain.classes.indexWhere((c) => c.isRest);
    await repo.setDayOverrides([d], classId: mainDomain.classes[restIdx].id!);
    // 叠加轨整天请假（夜班 720 分钟）。
    await repo.setDayExtra(n, DayExtraKind.leave, 720,
        scheduleId: overlaySid, leaveKind: 'personal');
    await tester.pumpAndSettle();
    expect(mainId, isNonZero);

    final visibleChips = tester
        .widgetList<AnimatedContainer>(find.byWidgetPredicate(
            (w) => w is AnimatedContainer && w.key is ValueKey<String> &&
                (w.key as ValueKey<String>).value.startsWith('day-chip-15')))
        .map((w) => (w.key as ValueKey<String>).value)
        .toList();
    expect(visibleChips, contains('day-chip-15-0'),
        reason: '主轨休班显示；叠加轨整天请假被替换为休息类展示、不进 onDuty');
    expect(visibleChips, isNot(contains('day-chip-15-1')),
        reason: '整天请假的叠加轨被当成休息类，不进出勤轨');
    final chip = tester.widget<Text>(find.descendant(
        of: find.byKey(const ValueKey('day-chip-15-0')),
        matching: find.byType(Text)));
    expect(chip.data, '休');
    await disposeCalendar(tester);
  });

  testWidgets('多轨：一条部分请假不阻断另一条整天请假轨替换（信息卡按轨显示）',
      (tester) async {
    final (_, repo, _, overlaySid) = await pumpOverlay(
      tester,
      mainClasses: const [
        ShiftClass(
            name: '白班',
            abbr: '白',
            startMinute: 8 * 60,
            endMinute: 20 * 60,
            color: 0xFF4C8DFF),
      ],
      mainCycle: const [0],
    );
    final d = dateOnly(kAnchor);
    final n = dayNumber(d);
    final mainSid = await repo.currentScheduleId() ?? 0;
    await repo.setDayExtra(n, DayExtraKind.leave, 240, scheduleId: mainSid);
    await repo.setDayExtra(n, DayExtraKind.leave, 720,
        scheduleId: overlaySid, leaveKind: 'sick');
    await tester.pumpAndSettle();

    final mainLine = tester
        .widget<Text>(find.byKey(const Key('info-card-shift-line')))
        .textSpan!
        .toPlainText();
    final overlayLine = tester
        .widget<Text>(find.byKey(const Key('info-card-shift-line-1')))
        .textSpan!
        .toPlainText();
    expect(mainLine, contains('白班'), reason: '部分请假不替换');
    expect(overlayLine, contains(L10n.leaveKindLabel('sick')),
        reason: '整天请假轨替换成假别名');
    expect(overlayLine, isNot(contains('夜班')));
    await disposeCalendar(tester);
  });
}
