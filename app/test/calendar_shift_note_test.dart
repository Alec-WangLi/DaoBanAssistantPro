// app/test/calendar_shift_note_test.dart
//
// 「只改备注、不动班次」的整条链路（issue #18）：信息卡 →「调整班次」→ 写备注
// →「保存备注」→ 落库、信息卡出现备注行，而班次不变。
//
// 这条链路在 v0.14.12 及之前不存在：备注只有「点某个班次」一条提交路径，改完
// 直接退出弹层就丢。用例钉的就是补上的那条独立出口。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';

import 'support/calendar_test_support.dart';
import 'support/fixed_clock.dart';

String _shiftLine(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const Key('info-card-shift-line')))
    .textSpan!
    .toPlainText();

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('只改备注：保存后落库并出现在信息卡，班次不变', (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final day = dayNumber(DateTime(2026, 10, 15));
    final before = _shiftLine(tester);

    await tester.tap(find.byKey(const Key('info-card-shift-entry')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('shift-override-note')), '跟张三换了班');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shift-override-save-note')));
    await tester.pumpAndSettle();

    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    expect((await repo.listDayNotes())[day]![sid], '跟张三换了班');
    expect(find.byKey(const Key('info-card-shift-note')), findsOneWidget);
    expect(find.textContaining('跟张三换了班'), findsWidgets);
    expect(_shiftLine(tester), before, reason: '只存备注不该动这一天的班次');

    await disposeCalendar(tester);
  });

  // ── 格子上的「有备注」标记（v0.14.14） ──
  //
  // 备注从前只在**选中那天**的信息卡里出现，格子上没有任何迹象：想知道哪天有
  // 备注只能逐天点。这两条钉住格子上那枚深蓝点（`day-note-N`）的存在与消失，
  // 以及它与「已调整」点的分工。
  testWidgets('有备注的那天格子上有深蓝点，清空后消失', (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final day = dateOnly(DateTime(2026, 10, 15));
    final repo = AppRepository(db);
    final dotKey = ValueKey('day-note-${day.day}');

    expect(find.byKey(dotKey), findsNothing, reason: '没备注就不该有标记');

    final sid = await repo.currentScheduleId() ?? 0;
    await repo.setDayNote(dayNumber(day), '跟张三换了班', scheduleId: sid);
    await tester.pumpAndSettle();

    final dot = find.byKey(dotKey);
    expect(dot, findsOneWidget, reason: '有备注的那天要能一眼看见');

    // spec §7.4：角标固定在 3–4dp、不跟格子高度缩放（与 `day-adjusted-N` 同一条）。
    final size = tester.getSize(dot);
    expect(size.width, inInclusiveRange(3, 4));
    expect(size.height, inInclusiveRange(3, 4));

    // 用户 2026-12-11 拍板：深蓝色，不要红色（太扎眼）。
    final box = tester.widget<Container>(dot).decoration! as BoxDecoration;
    expect(box.color, AppTokens.noteMark);

    await repo.setDayNote(dayNumber(day), null, scheduleId: sid);
    await tester.pumpAndSettle();
    expect(find.byKey(dotKey), findsNothing, reason: '备注删掉，标记要跟着消失');

    await disposeCalendar(tester);
  });

  testWidgets('那天没有班次、但有备注：格子上照样有标记', (tester) async {
    // 放格子左上角（而不是班次胶囊角上）就是为了这一条：空白表方案里
    // `shiftOn` 恒为 null，备注仍然属于这一天、信息卡也照常显示它。
    final db = await pumpCalendar(tester, 'day_night_rest_rest', blank: true);
    final day = dateOnly(DateTime(2026, 10, 15));
    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    await repo.setDayNote(dayNumber(day), '这天有说明', scheduleId: sid);
    await tester.pumpAndSettle();

    expect(find.byKey(ValueKey('day-chip-${day.day}')), findsNothing,
        reason: '前提：空白表那天本来就没有班次胶囊');
    expect(find.byKey(ValueKey('day-note-${day.day}')), findsOneWidget,
        reason: '没有胶囊也不能丢掉备注标记');

    await disposeCalendar(tester);
  });

  testWidgets('同一天既调过班又有备注：两个点各占一角，不重叠', (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final day = dateOnly(DateTime(2026, 10, 15));
    final repo = AppRepository(db);
    final classes = await db.select(db.shiftClassRows).get();

    await repo.setDayOverrides([day], classId: classes.first.id);
    final sid = await repo.currentScheduleId() ?? 0;
    await repo.setDayNote(dayNumber(day), '跟张三换了班', scheduleId: sid);
    await tester.pumpAndSettle();

    final adjusted = find.byKey(ValueKey('day-adjusted-${day.day}'));
    final note = find.byKey(ValueKey('day-note-${day.day}'));
    expect(adjusted, findsOneWidget);
    expect(note, findsOneWidget);

    final a = tester.getRect(adjusted);
    final n = tester.getRect(note);
    expect(a.overlaps(n), isFalse,
        reason: '「已调整」在胶囊右上角、备注点在格卡左上角，不该叠在一起');

    await disposeCalendar(tester);
  });

  // ── 「恢复轮转」只撤班次覆盖，不动当天的调班备注（v0.15.3） ──
  //
  // v0.13.20 最初实现时「恢复轮转」把备注连带删了；2026-12-21 用户指出不该清：
  // 恢复的是班次，备注是用户自己写的说明。下面两条钉住单日（信息卡入口）与
  // 多日（长按拖选入口）两条恢复路径。
  testWidgets('恢复轮转只撤班次覆盖，当天的调班备注保留', (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final day = DateTime(2026, 10, 15);
    final repo = AppRepository(db);
    final classes = await db.select(db.shiftClassRows).get();
    final sid = await repo.currentScheduleId() ?? 0;

    await repo.setDayOverrides([day], classId: classes.first.id);
    await repo.setDayNote(dayNumber(day), '渣油学习', scheduleId: sid);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('info-card-adjusted')), findsOneWidget);
    expect(find.byKey(const Key('info-card-shift-note')), findsOneWidget);

    await tester.tap(find.byKey(const Key('info-card-shift-entry')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.restoreRotation), findsOneWidget);
    await tester.tap(find.text(L10n.restoreRotation));
    await tester.pumpAndSettle();

    expect(await db.select(db.shiftDayOverrides).get(), isEmpty,
        reason: '班次覆盖要撤干净');
    expect((await repo.listDayNotes())[dayNumber(day)]?[sid], '渣油学习',
        reason: '恢复轮转不该把当天写的调班备注一起清掉');
    expect(find.byKey(const Key('info-card-adjusted')), findsNothing,
        reason: '覆盖没了，「已调班」标记跟着消失');
    expect(find.byKey(const Key('info-card-shift-note')), findsOneWidget,
        reason: '备注还在，信息卡那行备注就该照常显示');
    expect(find.textContaining('渣油学习'), findsWidgets);
    expect(find.byKey(ValueKey('day-note-${day.day}')), findsOneWidget,
        reason: '格子上的备注深蓝点也跟着保留');

    await disposeCalendar(tester);
  });

  testWidgets('多日区间恢复轮转：覆盖全清，每天的备注逐天保留', (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final repo = AppRepository(db);
    final classes = await db.select(db.shiftClassRows).get();
    final sid = await repo.currentScheduleId() ?? 0;
    final days = [
      for (var d = rangeFirstDay; d <= rangeLastDay; d++) DateTime(2026, 10, d),
    ];
    await repo.setDayOverrides(days, classId: classes.first.id);
    for (var i = 0; i < days.length; i++) {
      await repo.setDayNote(dayNumber(days[i]), '备注${i + 1}', scheduleId: sid);
    }
    await tester.pumpAndSettle();

    await longPressDragCell(tester, rangeFirstDay, 1);
    expect(find.text(L10n.restoreRotation), findsOneWidget,
        reason: '区间里有覆盖，弹层才给「恢复轮转」');
    await tester.tap(find.text(L10n.restoreRotation));
    await tester.pumpAndSettle();

    expect(await db.select(db.shiftDayOverrides).get(), isEmpty,
        reason: '圈住的 $rangeSpan 天覆盖要全部撤掉');
    final notes = await repo.listDayNotes();
    for (var i = 0; i < days.length; i++) {
      expect(notes[dayNumber(days[i])]?[sid], '备注${i + 1}',
          reason: '${days[i].day} 号的备注要保留');
    }

    await disposeCalendar(tester);
  });
}
