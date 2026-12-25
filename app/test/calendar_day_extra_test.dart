// app/test/calendar_day_extra_test.dart
//
// 从日历走完整条请假链路：信息卡 → 调整班次 → 请假 → 确定 → 落库 + 当天卡片出现
// 「请假 N小时」→ 再打开可清除。这是「整天请假」那条边界在界面上的回归。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/clock.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';

import 'support/fixed_clock.dart';
import 'support/calendar_test_support.dart';

String _shiftLine(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const Key('info-card-shift-line')))
    .textSpan!
    .toPlainText();

Future<void> _openLeave(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('info-card-shift-entry')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('shift-override-leave')));
  await tester.pumpAndSettle();
}

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('请假整天：落库为当天班次时长，信息卡出现「请假 N小时」', (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final day = dayNumber(DateTime(2026, 10, 15));

    await _openLeave(tester);
    await tester.tap(find.text(L10n.confirm));
    await tester.pumpAndSettle();

    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    final extras = await repo.listDayExtras();
    expect(extras[day]![sid]!.leaveMinutes, 720,
        reason: 'anchor 那天是 08:30–20:30 的白班，整天请假 = 720 分钟');
    expect(_shiftLine(tester), contains(L10n.extraLeaveLine(720)));

    await disposeCalendar(tester);
  });

  testWidgets('已有请假记录时可以清除', (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final day = dayNumber(DateTime(2026, 10, 15));
    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    await repo.setDayExtra(day, DayExtraKind.leave, 240, scheduleId: sid);
    await tester.pumpAndSettle();

    await _openLeave(tester);
    await tester.tap(find.text(L10n.clear));
    await tester.pumpAndSettle();

    final extras = await repo.listDayExtras();
    expect(extras[day]?[sid], isNull);
    expect(_shiftLine(tester), isNot(contains(L10n.extraLeaveLine(240))));

    await disposeCalendar(tester);
  });

  testWidgets('选「年假」+ 填备注：落库为 1 天（1440 分钟 / days=1），信息卡显示「年假 1 天」',
      (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final day = dayNumber(DateTime(2026, 10, 15));

    await _openLeave(tester);
    await tester.tap(find.text(L10n.leaveKindLabel('annual')!));
    await tester.pumpAndSettle();
    // 选中年假后不再显示分钟控件，改为整天口径的说明。
    expect(find.text(L10n.annualLeaveHint), findsOneWidget);
    expect(find.text(L10n.durationText(480)), findsNothing);
    await tester.enterText(find.byType(TextField), '家里有事');
    await tester.pumpAndSettle();
    await tester.tap(find.text(L10n.confirm));
    await tester.pumpAndSettle();

    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    final extra = (await repo.listDayExtras())[day]![sid]!;
    expect(extra.leaveKind, 'annual');
    expect(extra.leaveNote, '家里有事');
    expect(extra.leaveMinutes, 1440, reason: '年假按天：1 天 = 24 小时');
    expect(extra.leaveDays, 1);
    expect(extra.effectiveLeaveDays, 1);

    // 班次行里显示的是「年假 1 天」，不再是「12 小时」。
    expect(_shiftLine(tester),
        contains(L10n.extraLeaveLine(1440, kind: 'annual', days: 1440 ~/ 1440)));
    // 备注自占一行（定高模型按逐日量的结果留了位置）。
    expect(find.byKey(const Key('info-card-extra-note')), findsOneWidget);
    expect(find.textContaining('家里有事'), findsWidgets);

    await disposeCalendar(tester);
  });

  testWidgets('多选一段含休班日的区间选年假：每天（含下夜休班日）都落库 1 天，每格都显「年」',
      (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final now = appNow();

    // 长按 8 日往下拖一格 → 圈住 8…15 共 8 天（含白班 / 夜班 / 休班日）。
    await longPressDragCell(tester, rangeFirstDay, 1);
    expect(find.textContaining('$rangeSpan 天'), findsOneWidget);
    await tester.tap(find.byKey(const Key('shift-override-leave')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(L10n.leaveKindLabel('annual')!));
    await tester.pumpAndSettle();
    expect(find.text(L10n.annualLeaveDaysText(rangeSpan)), findsOneWidget);
    await tester.tap(find.text(L10n.confirm));
    await tester.pumpAndSettle();

    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    final extras = await repo.listDayExtras();
    for (var d = rangeFirstDay; d <= rangeLastDay; d++) {
      final n = dayNumber(DateTime(now.year, now.month, d));
      final e = extras[n]?[sid];
      expect(e, isNotNull, reason: '$d 日（含休班日下夜）也要有年假记录');
      expect(e!.leaveKind, 'annual');
      expect(e.leaveMinutes, 1440);
      expect(e.leaveDays, 1);
    }

    // 每一格农历行都带「年」标记（休班日那一格同样显示）。
    // 用 contains 而不是 startsWith：调休上班日前面还会排「班 」。
    bool cellShowsAnnual(int day) {
      final mark = '${L10n.leaveKindShort(kAnnualLeaveKind)} ';
      final texts = tester.widgetList<Text>(find.descendant(
          of: find.byKey(ValueKey('day-card-$day')),
          matching: find.byType(Text)));
      return texts.any((t) {
        final s = t.textSpan?.toPlainText() ?? t.data ?? '';
        return s.contains(mark);
      });
    }

    for (var d = rangeFirstDay; d <= rangeLastDay; d++) {
      expect(cellShowsAnnual(d), isTrue, reason: '$d 日格子应显示「年」');
    }
    await disposeCalendar(tester);
  });
}
