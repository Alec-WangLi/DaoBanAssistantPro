// app/test/christmas_pages_test.dart
//
// v0.14.31「圣诞限定 2.0」三页装饰的护栏：
//   1. 关档零节点：闹钟 / 待办 / 我的三页在圣诞外观关闭时一颗挂件都不插。
//   2. 开档落点：页顶雪檐（pageEave）、标题角簇（titleCluster）、闹钟「下一次
//      响铃」金铃（miniBell）、空态花环（wreath）、待办「重复待办」胶囊雪帽
//      （snowCap stretch）、待办新建按钮圣诞帽（santaHat）、「外观」卡环带
//      （cardTrim）。
//   3. 墨迹不变量：全部是 `IgnorePointer`；墨迹不压标题 / 摘要 / 胶囊文字 /
//      空态文字 / ＋ 图标；帽子不扩命中区（圆钮仍 56×56）；「外观」卡尺寸与
//      关档一致、环带墨迹只在 17dp 留白环里、不压卡内任何文字。
//   4. v0.14.32：闹钟页角簇挪到 right:20 / top:6（在 8dp 雪檐下方，不压雪檐）。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_pill.dart';
import 'package:shiftassistantpro/core/widgets/seasonal_ornament.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/alarm/alarm_screen.dart';
import 'package:shiftassistantpro/features/profile/permission_status.dart';
import 'package:shiftassistantpro/features/profile/profile_screen.dart';
import 'package:shiftassistantpro/features/schedule/schedule_screen.dart';

import 'support/fixed_clock.dart';
import 'support/plugin_channels.dart';

void _setView(WidgetTester tester, double width, double height) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 有界推进（闹钟页自带 1 分钟周期定时器，不能 `pumpAndSettle`）。
Future<void> _settle(WidgetTester tester, {int frames = 24}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

Finder _ornamentOfKind(SeasonalOrnamentKind kind) => find.byWidgetPredicate(
    (Widget w) => w is SeasonalOrnament && w.kind == kind);

List<Rect> _inkOf(WidgetTester tester, Finder finder) {
  final SeasonalOrnament o = tester.widget<SeasonalOrnament>(finder);
  final Rect box = tester.getRect(finder);
  final List<Rect> local = SeasonalOrnament.debugInkRects(
    o.kind,
    box.size,
    overhang: o.overhang,
    isDark: Theme.of(tester.element(finder)).brightness == Brightness.dark,
    look: AppTokens.christmasLook,
    contentInset: o.contentInset,
    barWidth: o.barWidth,
    cornerRadius: o.cornerRadius,
  );
  return local.map((Rect r) => r.shift(box.topLeft)).toList();
}

void _noOverlap(List<Rect> ink, Rect target, String what) {
  for (final Rect r in ink) {
    expect(r.overlaps(target), isFalse,
        reason: '$what：墨迹 $r 压到了 $target');
  }
}

void _expectIgnorePointer(WidgetTester tester, Finder orn) {
  expect(
    find.descendant(of: orn, matching: find.byType(IgnorePointer)),
    findsOneWidget,
    reason: '挂件必须 IgnorePointer（D15：不抢命中区）',
  );
}

Rect _textRect(Element e) {
  final RenderBox rb = e.renderObject! as RenderBox;
  return MatrixUtils.transformRect(
      rb.getTransformTo(null), Offset.zero & rb.size);
}

void _noTextOverlap(WidgetTester tester, List<Rect> ink, Finder scope,
    String what) {
  final Finder texts =
      find.descendant(of: scope, matching: find.byType(Text));
  for (final Element e in texts.evaluate()) {
    final Rect tr = _textRect(e);
    if (tr.width <= 0 || tr.height <= 0) continue;
    for (final Rect r in ink) {
      expect(r.overlaps(tr), isFalse,
          reason: '$what：墨迹 $r 压到文字「${(e.widget as Text).data}」$tr');
    }
  }
}

Future<void> _pumpAlarm(
  WidgetTester tester, {
  required bool christmas,
  bool withAlarm = true,
  Size size = const Size(420, 900),
}) async {
  SharedPreferences.setMockInitialValues(
      <String, Object>{'christmasTheme': christmas});
  AppTokens.christmasLook = christmas ? ChristmasLook.frost : ChristmasLook.off;
  _setView(tester, size.width, size.height);
  stubPluginChannels();
  final raw = sqlite3.sqlite3.openInMemory();
  final AppDatabase db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  addTearDown(db.close);
  await AppRepository(db).saveSchedule(
    name: '测试方案',
    anchorDate: dateOnly(kAnchor),
    classes: <ShiftClass>[
      ShiftClass(
        name: '白班',
        abbr: '白',
        startMinute: 8 * 60,
        endMinute: 20 * 60,
        color: 0xFF4C8DFF,
        alarmEnabled: true,
        alarms: withAlarm
            ? const <ShiftAlarm>[ShiftAlarm(minute: 7 * 60, label: '上班铃')]
            : const <ShiftAlarm>[],
      ),
    ],
    cycle: const <int>[0],
    makeCurrent: true,
    teamCount: 1,
    teamNames: const <String>['我'],
    teamOffsets: const <int>[0],
  );
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: size, disableAnimations: true),
        child: const AlarmScreen(),
      ),
    ),
  ));
  await _settle(tester);
}

Future<void> _pumpTodo(
  WidgetTester tester, {
  required bool christmas,
  Size size = const Size(420, 900),
}) async {
  SharedPreferences.setMockInitialValues(
      <String, Object>{'christmasTheme': christmas});
  AppTokens.christmasLook = christmas ? ChristmasLook.frost : ChristmasLook.off;
  _setView(tester, size.width, size.height);
  stubPluginChannels();
  final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await AppRepository(db).ensureSeeded();
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: size, disableAnimations: true),
        child: const ScheduleScreen(),
      ),
    ),
  ));
  await _settle(tester);
}

Future<void> _pumpProfile(
  WidgetTester tester, {
  required bool christmas,
  Size size = const Size(420, 900),
}) async {
  SharedPreferences.setMockInitialValues(
      <String, Object>{'christmasTheme': christmas});
  AppTokens.christmasLook = christmas ? ChristmasLook.frost : ChristmasLook.off;
  _setView(tester, size.width, size.height);
  stubPluginChannels();
  final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await AppRepository(db).ensureSeeded();
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      databaseProvider.overrideWithValue(db),
      permissionStatesProvider.overrideWith((ref) => Future.value(
            const PermissionStates(
              notifications: true,
              exactAlarms: true,
              overlay: true,
              fullScreenIntent: true,
              battery: true,
              miuiPage: false,
              samsungPage: false,
              colorOsPage: false,
            ),
          )),
    ],
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: size, disableAnimations: true),
        child: const ProfileScreen(),
      ),
    ),
  ));
  await _settle(tester);
}

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppTokens.christmasLook = ChristmasLook.off;
    L10n.locale = 'zh';
  });
  tearDown(() => AppTokens.christmasLook = ChristmasLook.off);

  testWidgets('闹钟页关档：零挂件；开档：雪檐 + 角簇 + 金铃 + 空态花环，墨迹不压字',
      (tester) async {
    await _pumpAlarm(tester, christmas: false);
    expect(find.byType(SeasonalOrnament), findsNothing,
        reason: '关档不插任何挂件节点');
    final Rect offTitle = tester.getRect(find.text(L10n.titleAlarm));
    final Rect offSummary =
        tester.getRect(find.byKey(const Key('alarm-next-summary')));
    await _dispose(tester);

    await _pumpAlarm(tester, christmas: true);
    final Finder eave = _ornamentOfKind(SeasonalOrnamentKind.pageEave);
    final Finder cluster = _ornamentOfKind(SeasonalOrnamentKind.titleCluster);
    final Finder bell = _ornamentOfKind(SeasonalOrnamentKind.miniBell);
    expect(eave, findsOneWidget);
    expect(cluster, findsOneWidget);
    expect(bell, findsOneWidget);
    for (final Finder f in <Finder>[eave, cluster, bell]) {
      _expectIgnorePointer(tester, f);
    }
    expect(tester.getRect(find.text(L10n.titleAlarm)), offTitle,
        reason: '标题位置与关档一致');
    expect(tester.getRect(find.byKey(const Key('alarm-next-summary')))
        .center.dy, offSummary.center.dy,
        reason: '下一次响铃摘要位置不变');

    // 雪檐只在页面顶端 8dp 带内，并且不压标题。
    final List<Rect> eaveInk = _inkOf(tester, eave);
    expect(eaveInk, isNotEmpty);
    final Rect eaveBox = tester.getRect(eave);
    for (final Rect r in eaveInk) {
      expect(r.top, greaterThanOrEqualTo(eaveBox.top - 0.01));
      expect(r.bottom, lessThanOrEqualTo(eaveBox.bottom + 0.01));
      expect(r.bottom, lessThanOrEqualTo(offTitle.top),
          reason: '雪檐墨迹 $r 下方就是标题 $offTitle');
    }
    _noOverlap(eaveInk, offTitle, '闹钟页雪檐');

    // 标题角簇不压标题、不压摘要。
    final List<Rect> clusterInk = _inkOf(tester, cluster);
    _noOverlap(clusterInk, offTitle, '闹钟页角簇');
    _noOverlap(clusterInk, offSummary, '闹钟页角簇');
    // v0.14.32：角簇挪到内容右沿（16 边距 + 4 → right: 20）、top 6，整棵小树在 8dp
    // 雪檐下方，墨迹不压雪檐。
    final Rect clusterBox = tester.getRect(cluster);
    expect(clusterBox.right, closeTo(420 - 20, 0.01));
    expect(clusterBox.top, closeTo(6, 0.01));
    for (final Rect r in clusterInk) {
      expect(r.top, greaterThanOrEqualTo(eaveBox.bottom - 0.01),
          reason: '角簇墨迹 $r 压进雪檐 $eaveBox');
    }
    // 金铃不压摘要文字（摘要是 16dp 高的一行，金铃与行首图标同尺寸）。
    final List<Rect> bellInk = _inkOf(tester, bell);
    expect(bellInk, isNotEmpty);
    final Finder summaryText = find.descendant(
        of: find.byKey(const Key('alarm-next-summary')),
        matching: find.byType(Text));
    expect(summaryText, findsOneWidget);
    _noOverlap(bellInk, tester.getRect(summaryText), '下一次响铃金铃');

    await _dispose(tester);
  });

  testWidgets('闹钟页空态（圣诞档）：只挂一枚花环，不压空态文字；开档下两处空态也只一枚',
      (tester) async {
    await _pumpAlarm(tester, christmas: false, withAlarm: false);
    expect(find.byType(SeasonalOrnament), findsNothing);
    await _dispose(tester);

    await _pumpAlarm(tester, christmas: true, withAlarm: false);
    final Finder wreath = _ornamentOfKind(SeasonalOrnamentKind.wreath);
    expect(wreath, findsOneWidget,
        reason: '两处空态同时为空时只在第一处挂一枚花环');
    _expectIgnorePointer(tester, wreath);
    final Finder emptyText = find.text(L10n.noUpcoming30);
    expect(emptyText, findsOneWidget);
    _noOverlap(_inkOf(tester, wreath), tester.getRect(emptyText), '空态花环');
    expect(find.byKey(const Key('alarm-shift-empty')), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('闹钟页极小窗 200×400：空态不挂花环，不溢出', (tester) async {
    await _pumpAlarm(tester,
        christmas: true, withAlarm: false, size: const Size(200, 400));
    expect(_ornamentOfKind(SeasonalOrnamentKind.wreath), findsNothing,
        reason: '极小窗连摘要都让位，空态花环不占高度');
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('待办页：关档零挂件；开档雪檐 + 胶囊雪帽 + 花环 + FAB 圣诞帽，墨迹不压字不扩命中区',
      (tester) async {
    await _pumpTodo(tester, christmas: false);
    expect(find.byType(SeasonalOrnament), findsNothing,
        reason: '关档不插任何挂件节点');
    final Rect offTitle = tester.getRect(find.text(L10n.titleTodo));
    final Rect offFab = tester.getRect(find.byKey(const Key('todo-fab')));
    final Rect offPill = tester.getRect(
        find.ancestor(of: find.text(L10n.recurring), matching: find.byType(GlassPill)));
    await _dispose(tester);

    await _pumpTodo(tester, christmas: true);
    final Finder eave = _ornamentOfKind(SeasonalOrnamentKind.pageEave);
    final Finder cap = _ornamentOfKind(SeasonalOrnamentKind.snowCap);
    final Finder wreath = _ornamentOfKind(SeasonalOrnamentKind.wreath);
    final Finder hat = _ornamentOfKind(SeasonalOrnamentKind.santaHat);
    expect(eave, findsOneWidget);
    expect(cap, findsOneWidget);
    expect(wreath, findsOneWidget);
    expect(hat, findsOneWidget);
    for (final Finder f in <Finder>[eave, cap, wreath, hat]) {
      _expectIgnorePointer(tester, f);
    }
    expect(tester.widget<SeasonalOrnament>(cap).stretch, isTrue,
        reason: '胶囊雪帽拉伸铺满宿主给的盒子');
    expect(tester.getRect(find.text(L10n.titleTodo)), offTitle,
        reason: '标题位置与关档一致');
    expect(tester.getRect(find.byKey(const Key('todo-fab'))), offFab,
        reason: '新建圆钮仍是原来的 56×56 位置（帽子只是叠层）');
    final Rect pill =
        tester.getRect(find.ancestor(of: find.text(L10n.recurring), matching: find.byType(GlassPill)));
    expect(pill, offPill);

    // 雪檐不压标题。
    final List<Rect> eaveInk = _inkOf(tester, eave);
    _noOverlap(eaveInk, offTitle, '待办页雪檐');
    // 胶囊雪帽在胶囊上沿，不压「重复待办」文字。
    final List<Rect> capInk = _inkOf(tester, cap);
    final Rect capBox = tester.getRect(cap);
    expect(capBox.bottom, lessThan(pill.top + 4),
        reason: '雪帽只压在胶囊上沿几个 dp');
    _noOverlap(capInk, tester.getRect(find.text(L10n.recurring)), '胶囊雪帽');
    // 花环不压空态文字。
    final Finder emptyText = find.text(L10n.noEvents);
    expect(emptyText, findsOneWidget);
    _noOverlap(_inkOf(tester, wreath), tester.getRect(emptyText), '待办花环');
    // 圣诞帽不压 ＋ 图标（圆钮仍只有 56×56 的命中区）。
    // 圆钮里的 ＋ 字是 24dp、居中画在 56dp 圆里 —— 用几何位置算图标矩形。
    final List<Rect> hatInk = _inkOf(tester, hat);
    final Rect plusGlyph = Rect.fromCenter(
        center: offFab.center,
        width: AppTokens.iconLg,
        height: AppTokens.iconLg);
    _noOverlap(hatInk, plusGlyph, 'FAB 圣诞帽');
    expect(tester.getSize(find.byKey(const Key('todo-fab'))),
        const Size(56, 56));
    for (final Rect r in hatInk) {
      expect(r.left, greaterThan(offFab.left - 16),
          reason: '帽子不应飘到圆钮左边太远');
    }
    await _dispose(tester);
  });

  testWidgets('待办页超窄窗 200×400：圣诞档装饰仍在、不溢出', (tester) async {
    await _pumpTodo(tester, christmas: true, size: const Size(200, 400));
    expect(tester.takeException(), isNull);
    expect(_ornamentOfKind(SeasonalOrnamentKind.pageEave), findsOneWidget);
    expect(_ornamentOfKind(SeasonalOrnamentKind.snowCap), findsOneWidget);
    expect(_ornamentOfKind(SeasonalOrnamentKind.wreath), findsOneWidget);
    expect(_ornamentOfKind(SeasonalOrnamentKind.santaHat), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('我的页：关档零挂件；开档雪檐 + 角簇 + 「外观」卡环带，卡尺寸不变、墨迹只在 17dp 环里',
      (tester) async {
    await _pumpProfile(tester, christmas: false);
    expect(find.byType(SeasonalOrnament), findsNothing,
        reason: '关档不插任何挂件节点');
    final Finder offCard = find.byKey(const Key('profile-appearance-card'));
    expect(offCard, findsOneWidget);
    final Rect offCardRect = tester.getRect(offCard);
    final Rect offTitle = tester.getRect(find.text(L10n.titleProfile));
    await _dispose(tester);

    await _pumpProfile(tester, christmas: true);
    final Finder eave = _ornamentOfKind(SeasonalOrnamentKind.pageEave);
    final Finder cluster = _ornamentOfKind(SeasonalOrnamentKind.titleCluster);
    final Finder card = _ornamentOfKind(SeasonalOrnamentKind.cardTrim);
    expect(eave, findsOneWidget);
    expect(cluster, findsOneWidget);
    expect(card, findsOneWidget);
    for (final Finder f in <Finder>[eave, cluster, card]) {
      _expectIgnorePointer(tester, f);
    }
    final SeasonalOrnament co = tester.widget<SeasonalOrnament>(card);
    expect(co.contentInset, const EdgeInsets.all(17),
        reason: '外观卡内缩 = 1dp 描边 + 16dp 内边距');
    expect(co.barWidth, 0, reason: '外观卡没有左侧色条');
    final Rect onTitle = tester.getRect(find.text(L10n.titleProfile));
    expect(onTitle.topLeft, offTitle.topLeft,
        reason: '标题位置与关档一致（包进 Stack 后仍左上对齐、字号不变）');
    expect(onTitle.height, offTitle.height);
    final Rect cardRect =
        tester.getRect(find.byKey(const Key('profile-appearance-card')));
    expect(cardRect, offCardRect, reason: '「外观」卡尺寸与位置和关档一致');
    expect(tester.getRect(card), cardRect, reason: '环带盒子 = 卡片整矩形');

    _noOverlap(_inkOf(tester, eave), onTitle, '我的页雪檐');
    // 角簇比的是开档后标题的实际字框（intrinsic 宽）；关档的标题字框是满宽 Row 约束下的。
    final List<Rect> profileClusterInk = _inkOf(tester, cluster);
    _noOverlap(profileClusterInk, onTitle, '我的页角簇');
    final Rect profileClusterBox = tester.getRect(cluster);
    expect(profileClusterBox.right, lessThanOrEqualTo(420),
        reason: '我的页角簇仍在屏内');
    expect(profileClusterBox.left, greaterThanOrEqualTo(0));

    final List<Rect> ink = _inkOf(tester, card);
    expect(ink, isNotEmpty);
    final Rect contentRect = cardRect.deflate(17);
    for (final Rect r in ink) {
      expect(r.overlaps(contentRect), isFalse,
          reason: '「外观」卡环带墨迹 $r 进了内容矩形 $contentRect');
      expect(r.left, greaterThanOrEqualTo(cardRect.left - 0.01));
      expect(r.top, greaterThanOrEqualTo(cardRect.top - 0.01));
      expect(r.right, lessThanOrEqualTo(cardRect.right + 0.01));
      expect(r.bottom, lessThanOrEqualTo(cardRect.bottom + 0.01));
    }
    _noTextOverlap(tester, ink, offCard, '外观卡环带');
    await _dispose(tester);
  });
}
