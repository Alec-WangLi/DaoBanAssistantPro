// app/test/calendar_cell_tag_l10n_test.dart
//
// 日历格子农历行前面的短标签（调休上班日 / 加班）按语言出：
// 中文仍是「班」「加」，英文是 "W" / "OT" —— 英文界面不许漏出中文。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';

import 'support/fixed_clock.dart';
import 'support/calendar_test_support.dart';

/// 某天格子里所有富文本片段（Text.rich 的叶子 span）。
List<String> _richLeafTexts(WidgetTester tester, int day) {
  final card = find.byKey(ValueKey('day-card-$day'));
  final out = <String>[];
  for (final t in tester
      .widgetList<Text>(find.descendant(of: card, matching: find.byType(Text)))) {
    final ts = t.textSpan;
    if (ts == null) continue;
    ts.visitChildren((span) {
      if (span is TextSpan && span.text != null) out.add(span.text!);
      return true;
    });
  }
  return out;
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

  testWidgets('英文界面：调休上班日标记 W、加班标记 OT，不出现中文短标签', (tester) async {
    final prevLocale = L10n.locale;
    addTearDown(() => L10n.locale = prevLocale);
    SharedPreferences.setMockInitialValues({'language': 'en'});
    pinNow(DateTime(2026, 10, 15));
    final db = await pumpCalendar(tester, 'four_crew_three_shift');
    expect(L10n.isEn, isTrue, reason: '语言应当已从设置里读成 en');

    // 2026-10-10 是内置表的调休上班日（周六）。
    final makeup = _richLeafTexts(tester, 10);
    expect(makeup, contains('W '), reason: '调休上班日的英文短标签应是 W');
    expect(makeup, isNot(contains('班 ')),
        reason: '英文界面不允许再出现中文「班」标记');

    // 10/15 记一笔加班，格子上应出现 "OT " 而不是「加 」。
    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    await repo.setDayExtra(dayNumber(DateTime(2026, 10, 15)),
        DayExtraKind.overtime, 60, scheduleId: sid);
    await tester.pumpAndSettle();
    final overtime = _richLeafTexts(tester, 15);
    expect(overtime, contains('OT '), reason: '加班的英文短标签应是 OT');
    expect(overtime, isNot(contains('加 ')),
        reason: '英文界面不允许再出现中文「加」标记');

    await disposeCalendar(tester);
  });

  testWidgets('中文界面：调休上班日仍是「班」、加班仍是「加」', (tester) async {
    pinNow(DateTime(2026, 10, 15));
    final db = await pumpCalendar(tester, 'four_crew_three_shift');
    expect(L10n.isEn, isFalse);

    expect(_richLeafTexts(tester, 10), contains('班 '));
    expect(_richLeafTexts(tester, 10), isNot(contains('W ')));

    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    await repo.setDayExtra(dayNumber(DateTime(2026, 10, 15)),
        DayExtraKind.overtime, 60, scheduleId: sid);
    await tester.pumpAndSettle();
    expect(_richLeafTexts(tester, 15), contains('加 '));
    expect(_richLeafTexts(tester, 15), isNot(contains('OT ')));

    await disposeCalendar(tester);
  });
}
