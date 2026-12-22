// app/test/calendar_card_compact_test.dart
//
// 今日信息卡「网格优先」改造（v0.14.7）的三条行为：
//   ① 360×780（带系统栏 24/48）的**六行月份**，网格不再把最后一行裁在信息卡下面；
//   ② 卡片底部那行「本月统计」下架（统计页的环形图已有同名数据）；
//   ③ 「其他班组」永远一行 —— 班组再多也不折行占高。
//
// ①②③ 都是用户 2026-11-30 在 1080×2340@480（360×780）工作机上实测到的：
// 11 月是 6 行月，网格视口 319dp、6 行要 374dp，30 日那一行停在卡片下面。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/clock.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'support/fixed_clock.dart';
import 'support/calendar_test_support.dart';

/// 网格自己还剩多少可滚余量。
double _gridRoom(WidgetTester tester) {
  final ScrollableState s = tester.state<ScrollableState>(find
      .descendant(
        of: find.byKey(const Key('calendar-grid')),
        matching: find.byType(Scrollable),
      )
      .first);
  return s.position.maxScrollExtent;
}

/// 网格这一帧真实画了几行（按格子顶边去重，不按日历算式推）。
int _weekRows(WidgetTester tester) {
  final int days = DateTime(appNow().year, appNow().month + 1, 0).day;
  final Set<int> rows = <int>{};
  for (int d = 1; d <= days; d++) {
    final Finder f = find.byKey(ValueKey('day-card-$d'));
    if (f.evaluate().isEmpty) continue;
    rows.add(tester.getRect(f).top.round());
  }
  return rows.length;
}

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('360×780 六行月：网格不滚，30 日整格露在信息卡之上', (tester) async {
    // 2026-11：11 月 1 日是周日 → 月初偏移 6 → 6 行（与用户那台一致）。
    pinNow(DateTime(2026, 11, 30));
    // 系统栏按那台机器实测：状态栏 24dp、三键导航 48dp。
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.resetPadding);
    await pumpCalendar(tester, 'day_night_rest_rest',
        width: 360, height: 780);

    expect(_weekRows(tester), 6, reason: '这条要的是 6 行的月份');

    final rect = tester.getRect(find.byKey(const Key('info-card-box')));
    final last = tester.getRect(find.byKey(const ValueKey('day-card-30')));

    expect(_gridRoom(tester), 0,
        reason: '网格不该再出现「滑一下才看到最后一行」'
            '（六行月要完整落在信息卡上方）');
    expect(last.bottom, lessThanOrEqualTo(rect.top + 0.5),
        reason: '30 日那一格要完整露在信息卡上方，不能被卡片裁掉');

    await disposeCalendar(tester);
  });

  testWidgets('信息卡不再画「本月统计」', (tester) async {
    // 用有法定节假日的月份：改造前这种月份里普通日子有富余，那一行会画出来。
    await pumpCalendar(tester, 'six_crew_three_shift');
    final m = await seekHolidayMonth(tester);
    final days = DateTime(m.year, m.month + 1, 0).day;

    for (var d = 1; d <= days; d++) {
      await tester.tap(find.text('$d').first);
      await tester.pump();
      expect(find.byKey(const Key('info-card-month-tally')), findsNothing,
          reason: '$d 日：统计行已经从信息卡下架（统计页已有同名数据）');
    }

    await disposeCalendar(tester);
  });

  testWidgets('其他班组永远一行：六班组也不折行', (tester) async {
    await pumpCalendar(tester, 'six_crew_three_shift');

    final chips = tester
        .widgetList<Text>(find.byType(Text))
        .where((t) => chipPattern.hasMatch(t.data ?? ''))
        .toList();
    expect(chips, hasLength(5), reason: '6 个班组 → 5 个其他班组色块');

    final tops = <double>{};
    for (final chip in chips) {
      tops.add(tester.getRect(find.text(chip.data!)).top.roundToDouble());
    }
    expect(tops, hasLength(1),
        reason: '色块必须排在同一行（超出宽度横向滚动），折行会把卡片顶高');

    await disposeCalendar(tester);
  });

  testWidgets('360×780 六行月：整月三十天，卡片都不许在卡内滚动', (tester) async {
    // 只要有一天的内容高过定高，卡内就会静默滚动、最后一行被裁。
    // 量的是**卡内滚动余量**而不是「内容高 vs 某个常量」：正常档内边距 12、
    // 被网格预算压住时 8，两种节奏下「装得下」的判据都是「没有东西可滚」。
    pinNow(DateTime(2026, 11, 30));
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.resetPadding);
    await pumpCalendar(tester, 'day_night_rest_rest',
        width: 360, height: 780);

    final box = find.byKey(const Key('info-card-box'));
    double cardRoom() {
      double room = 0;
      for (final e
          in find.descendant(of: box, matching: find.byType(Scrollable)).evaluate()) {
        final s = (e as StatefulElement).state as ScrollableState;
        if (s.position.axis == Axis.vertical) room += s.position.maxScrollExtent;
      }
      return room;
    }

    final cardH = tester.getSize(box).height;

    final days = DateTime(appNow().year, appNow().month + 1, 0).day;
    for (var d = 1; d <= days; d++) {
      await tester.tap(find.text('$d').first);
      await tester.pump();
      expect(tester.getSize(box).height, closeTo(cardH, 0.01),
          reason: '$d 日：卡片高度不许随选中哪天变（动了网格就跟着抖）');
      expect(cardRoom(), lessThan(0.01),
          reason: '$d 日：卡片自己在滚 —— 内容被卡边裁掉了');
    }

    await disposeCalendar(tester);
  });

  // ── 单班组排班：富余均摊的除数必须是真实画出的段数（v0.15.12，issue #25）──
  //
  // 单班组的信息卡只有「日期→农历」「农历→班次」两段间距（measuredGaps = 2），
  // 旧算式 `showCrews ? measuredGaps : measuredGaps - 1` 把除数算成 1，富余被摊了
  // 两遍（每段都加满一整份 slack）。2026-12 最满的一天是 12/22（双行农历「冬至」），
  // 12/23 单行农历 + 调班备注「调休」有富余，内容于是高过定高约 17dp：备注被挤出
  // 卡片底边、日期行被顶出顶边，必须往卡里滑才看得到。
  testWidgets('360×780 单班组：整月逐天点选，卡片都不许在卡内滚动', (tester) async {
    pinNow(DateTime(2026, 12, 22));
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.resetPadding);
    await pumpCalendar(tester, 'standard_week',
        width: 360,
        height: 780,
        dayNotes: {dayNumber(DateTime(2026, 12, 23)): '调休'});

    final box = find.byKey(const Key('info-card-box'));
    double cardRoom() {
      double room = 0;
      for (final e in find
          .descendant(of: box, matching: find.byType(Scrollable))
          .evaluate()) {
        final s = (e as StatefulElement).state as ScrollableState;
        if (s.position.axis == Axis.vertical) room += s.position.maxScrollExtent;
      }
      return room;
    }

    final cardH = tester.getSize(box).height;
    final cardRect = tester.getRect(box);
    final days = DateTime(appNow().year, appNow().month + 1, 0).day;
    for (var d = 1; d <= days; d++) {
      await tester.tap(find.text('$d').first);
      await tester.pump();
      expect(tester.getSize(box).height, closeTo(cardH, 0.01),
          reason: '$d 日：卡片高度不许随选中哪天变');
      expect(cardRoom(), lessThan(0.01),
          reason: '$d 日：单班组富余被摊了两遍，内容顶出卡片定高');
      if (d == 23) {
        final note = find.byKey(const Key('info-card-shift-note'));
        expect(note, findsOneWidget, reason: '12/23 的调班备注要画出来');
        expect(tester.getRect(note).bottom,
            lessThanOrEqualTo(tester.getRect(box).bottom + 0.5),
            reason: '备注这一行必须完整落在卡片可视区内');
        final date = find.text(L10n.monthDayWeekday(DateTime(2026, 12, 23)));
        expect(tester.getRect(date).top,
            greaterThanOrEqualTo(tester.getRect(box).top - 0.5),
            reason: '日期行不能被顶出卡片顶边');
        expect(tester.getRect(date).bottom,
            lessThanOrEqualTo(tester.getRect(box).bottom + 0.5));
      }
    }
    expect(tester.getRect(box), cardRect,
        reason: '整月逐天点选后卡片矩形不变（定高、不抖）');

    await disposeCalendar(tester);
  });

  testWidgets('360×780 单班组（无备注）：整月逐天点选，卡片都不许在卡内滚动', (tester) async {
    pinNow(DateTime(2026, 12, 22));
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.resetPadding);
    await pumpCalendar(tester, 'standard_week', width: 360, height: 780);

    final box = find.byKey(const Key('info-card-box'));
    final cardH = tester.getSize(box).height;
    final days = DateTime(appNow().year, appNow().month + 1, 0).day;
    for (var d = 1; d <= days; d++) {
      await tester.tap(find.text('$d').first);
      await tester.pump();
      expect(tester.getSize(box).height, closeTo(cardH, 0.01));
      double room = 0;
      for (final e in find
          .descendant(of: box, matching: find.byType(Scrollable))
          .evaluate()) {
        final s = (e as StatefulElement).state as ScrollableState;
        if (s.position.axis == Axis.vertical) room += s.position.maxScrollExtent;
      }
      expect(room, lessThan(0.01),
          reason: '$d 日：单班组富余被摊了两遍，内容顶出卡片定高');
    }

    await disposeCalendar(tester);
  });

  testWidgets('360×780 六行月 + 特大字号：有备注的那天，备注不能被卡边裁掉', (tester) async {
    // 用户 2026-12-14 的反馈：信息卡只露得出三行时，第四行备注要往卡里滑才看得到。
    // 这一档是工装里已经确认会进入 tight 的组合：360×780 + 六行月 + 特大字号。
    pinNow(DateTime(2026, 11, 30));
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.resetPadding);
    tester.platformDispatcher.textScaleFactorTestValue = 1.2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final noteDay = DateTime(2026, 11, 7);
    await pumpCalendar(tester, 'six_crew_three_shift',
        width: 360,
        height: 780,
        dayNotes: {dayNumber(noteDay): '跟张三换了班，周三他上我的白班，我上他的中班'});
    await tester.tap(find.byKey(const ValueKey('day-card-7')));
    await tester.pump();

    final box = find.byKey(const Key('info-card-box'));
    double room = 0;
    for (final e
        in find.descendant(of: box, matching: find.byType(Scrollable)).evaluate()) {
      final s = (e as StatefulElement).state as ScrollableState;
      if (s.position.axis == Axis.vertical) room += s.position.maxScrollExtent;
    }
    expect(room, lessThan(0.01),
        reason: '卡内还有滚动余量 —— 备注被裁在卡边下面，用户要滑才看得见');
    final note = find.byKey(const Key('info-card-shift-note'));
    expect(note, findsOneWidget);
    expect(tester.getRect(note).bottom,
        lessThanOrEqualTo(tester.getRect(box).bottom + 0.5),
        reason: '备注这一行必须完整落在卡片可视区内');
    await disposeCalendar(tester);
  });

  testWidgets('其他班组超宽时可以横向滑出来（渐隐提示的那条带走得动）', (tester) async {
    await pumpCalendar(tester, 'six_crew_three_shift');

    final strip = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.right);
    expect(strip, findsOneWidget, reason: '色块带必须是横向可滚的');

    final state = tester.state<ScrollableState>(strip);
    expect(state.position.maxScrollExtent, greaterThan(0),
        reason: '前提：六班组在测试宽度下确实超宽，否则这条测不到滚动');

    await tester.drag(strip, const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(state.position.pixels, greaterThan(0),
        reason: '拖得动：第五、六组的色块要滑一下就能看到');

    await disposeCalendar(tester);
  });
}
