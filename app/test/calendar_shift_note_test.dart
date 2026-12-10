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

    expect((await AppRepository(db).listDayNotes())[day], '跟张三换了班');
    expect(find.byKey(const Key('info-card-shift-note')), findsOneWidget);
    expect(find.textContaining('跟张三换了班'), findsWidgets);
    expect(_shiftLine(tester), before, reason: '只存备注不该动这一天的班次');

    await disposeCalendar(tester);
  });
}
