// app/test/christmas_ornament_test.dart
//
// 圣诞档挂件（v0.14.29 起；v0.14.30 改饱满档整圈框边；v0.14.32 底栏全宽雪檐下沉到滑块之下）的护栏：
//   1. 关档：宿主里一颗挂件都没有（widget 树与中性档一致，宿主不插节点）。
//   2. 开档：弹窗 / 底部弹层 / 底栏 / 单行日历各挂对应框边；全是 IgnorePointer、
//      不跑自己的动画；挂件不改变宿主尺寸。
//   3. **墨迹不变量**：用 `SeasonalOrnament.debugInkRects`（同一组绘制路径回报的
//      外接矩形）逐条与标题 / 关闭钮 / 正文 / 按钮 / 把手 / 图标文字求交，断言全空；
//      弹窗 / 弹层的墨迹只在面板内边距环里，底栏墨迹不出胶囊圆角矩形。
//   4. 底栏两档：雪檐全宽贴胶囊顶、帽簇在雪檐下沿，全部画在胶囊玻璃之上、滑块
//      （标准档高亮块 / 液态档透镜）之下；两档都不再套透镜挤压变换。标准档经
//      `nav-capsule` 内层 Stack 的最底 child 插入；液态档走 `LiquidTrack.underlay`。
//   5. 日历：单行档挂 monthTrim 且不压年月；两行档零挂件。
//   6. 角色色：圣诞红 / 松绿三档都有，不是金 / 主色换个说法。
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;
import 'package:shiftassistantpro/core/clock.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/glass/glass.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/seasonal_tokens.dart';
import 'package:shiftassistantpro/core/widgets/glass_action_button.dart';
import 'package:shiftassistantpro/core/widgets/glass_dialog.dart';
import 'package:shiftassistantpro/core/widgets/glass_pill.dart';
import 'package:shiftassistantpro/core/widgets/glass_sheet_header.dart';
import 'package:shiftassistantpro/core/widgets/glass_sheet_panel.dart';
import 'package:shiftassistantpro/core/glass/liquid_lens.dart';
import 'package:shiftassistantpro/core/widgets/liquid_track.dart';
import 'package:shiftassistantpro/core/widgets/seasonal_ornament.dart';
import 'package:shiftassistantpro/core/widgets/seasonal_ornament_art.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/domain/shift_templates.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/features/home/glass_nav_bar.dart';
import 'support/fixed_clock.dart';

const List<(IconData, String)> _navItems = <(IconData, String)>[
  (Icons.calendar_month_outlined, '日历'),
  (Icons.alarm_outlined, '闹钟'),
  (Icons.event_note_outlined, '待办'),
  (Icons.person_outlined, '我的'),
];

void _setView(WidgetTester tester, double width, double height) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 以真实入口 `showGlassDialog` 打开一只带关闭钮的弹窗。
Future<void> _openDialog(
  WidgetTester tester, {
  double width = 420,
  double height = 900,
  double textScale = 1,
  bool longBody = false,
}) async {
  _setView(tester, width, height);
  await tester.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
          size: Size(width, height), textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: Builder(
          builder: (BuildContext context) => Center(
            child: TextButton(
              onPressed: () => showGlassDialog<void>(
                context: context,
                builder: (_) => GlassDialog(
                  title: '圣诞外观',
                  showClose: true,
                  content: longBody
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: List<Widget>.generate(
                            24,
                            (int i) => Text('第 $i 行正文，用来把弹窗撑到最高。'),
                          ),
                        )
                      : const Text('这是一段用来量位置与误触的正文。'),
                  actions: <Widget>[
                    GlassActionButton(
                      onPressed: () {},
                      label: '取消',
                    ),
                  ],
                ),
              ),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('打开'));
  await tester.pumpAndSettle();
}

Future<void> _pumpSheet(
  WidgetTester tester, {
  double width = 420,
  double height = 900,
}) async {
  _setView(tester, width, height);
  await tester.pumpWidget(const MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: GlassSheetPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              GlassSheetHeader(title: '圣诞弹层'),
              SizedBox(key: Key('sheet-content'), height: 120),
            ],
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _pumpNav(
  WidgetTester tester, {
  double width = 420,
  double height = 900,
}) async {
  _setView(tester, width, height);
  final PageController controller = PageController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: GlassNavBar(controller: controller, items: _navItems),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// 按与真实绘制同一套路径回报的墨迹外接矩形（全局坐标）。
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

/// 深度优先先序遍历（= Stack 里的绘制顺序）下 [target] 相对 [scope] 的序号。
int _paintOrder(WidgetTester tester, Finder scope, Finder target) {
  final List<Element> order = <Element>[];
  void walk(Element e) {
    order.add(e);
    e.visitChildren(walk);
  }

  walk(tester.element(scope));
  return order.indexOf(tester.element(target));
}

void _expectNoOverlap(List<Rect> ink, Rect target, String what) {
  for (final Rect r in ink) {
    expect(r.overlaps(target), isFalse,
        reason: '$what：墨迹 $r 压到了 $target');
  }
}

void _expectRichInk(List<Rect> ink, String what) {
  expect(ink, isNotEmpty, reason: '$what 没画出任何墨迹');
  final Rect union = ink.reduce((Rect a, Rect b) => a.expandToInclude(b));
  expect(union.width, greaterThan(60),
      reason: '$what 的墨迹只有 ${union.width} 宽（看起来还是角落小挂件）');
}

Finder _ornamentOfKind(SeasonalOrnamentKind kind) => find.byWidgetPredicate(
    (Widget w) => w is SeasonalOrnament && w.kind == kind);

/// 单行日历（圣诞档）的轻量夹具：钉住随包名，关掉落雪 Ticker（`disableAnimations`）
/// 以便 `pumpAndSettle` 能停 —— 其余与真实日历页同一条入口。
Future<void> _pumpCalendarChristmas(
  WidgetTester tester, {
  required double width,
  required double height,
  double textScale = 1,
  bool christmas = true,
}) async {
  SharedPreferences.setMockInitialValues(
      <String, Object>{'christmasTheme': christmas});
  AppTokens.christmasLook = christmas ? ChristmasLook.frost : ChristmasLook.off;
  _setView(tester, width, height);
  final raw = sqlite3.sqlite3.openInMemory();
  final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  addTearDown(db.close);
  final template = shiftTemplates
      .firstWhere((ShiftTemplate t) => t.id == 'four_crew_three_shift');
  await AppRepository(db).saveSchedule(
    name: template.subtitle,
    anchorDate: dateOnly(appNow()),
    classes: template.classes,
    cycle: template.cycle,
    makeCurrent: true,
    teamCount: template.teamCount,
    teamNames: L10n.defaultTeamNames(template.teamCount),
    ourTeamIndex: 0,
    teamOffsets: template.teamOffsets,
  );
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, height),
          textScaler: TextScaler.linear(textScale),
          disableAnimations: true,
        ),
        child: const CalendarScreen(),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _disposeCalendar(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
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
    liquidGlassActive.value = false;
  });

  tearDown(() {
    AppTokens.christmasLook = ChristmasLook.off;
    liquidGlassActive.value = false;
  });

  testWidgets('关档：挂件直接返回空，三处宿主都没有挂件', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: SeasonalOrnament(kind: SeasonalOrnamentKind.navLeftCluster),
        ),
      ),
    ));
    expect(
      find.descendant(
        of: find.byType(SeasonalOrnament),
        matching: find.byType(CustomPaint),
      ),
      findsNothing,
      reason: '关档时挂件不该画任何东西',
    );

    await _openDialog(tester);
    expect(find.byType(SeasonalOrnament), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());

    await _pumpSheet(tester);
    expect(find.byType(SeasonalOrnament), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());

    await _pumpNav(tester);
    expect(find.byType(SeasonalOrnament), findsNothing,
        reason: '关档时底栏不插挂件节点（不套 Stack）');
  });

  test('圣诞红 / 松绿角色色：三档都有，且不是金 / 主色换个名字', () {
    for (final ChristmasLook look in <ChristmasLook>[
      ChristmasLook.frost,
      ChristmasLook.festive,
      ChristmasLook.playful,
    ]) {
      final ChristmasPalette p = christmasPaletteFor(look)!;
      expect(p.berryLight, isNot(p.berryDark), reason: '$look 的莓红亮暗要分开');
      expect(p.pineLight, isNot(p.pineDark), reason: '$look 的松绿亮暗要分开');
      // frost / festive 两档的边框金与主色都不是红的：角色色必须是新的一档。
      // （playful 本来就是“莓红”档，边框金与主色本身就是红，不重复断言。）
      if (look != ChristmasLook.playful) {
        expect(p.berryDark, isNot(p.rimDark), reason: '$look 的红不能只是金色');
        expect(p.berryDark, isNot(p.accentDark), reason: '$look 的红不能只是主色');
      }
      expect(p.pineDark, isNot(p.accentDark), reason: '$look 的松绿不能只是主色');
    }
  });

  test('六套框边在深浅两档都画出非空且够宽的墨迹', () {
    for (final bool isDark in <bool>[true, false]) {
      final String mode = isDark ? '深色' : '浅色';
      _expectRichInk(
        SeasonalOrnament.debugInkRects(
            SeasonalOrnamentKind.dialogTrim, const Size(372, 420),
            isDark: isDark),
        '$mode 弹窗框边',
      );
      _expectRichInk(
        SeasonalOrnament.debugInkRects(
            SeasonalOrnamentKind.sheetTrim, const Size(396, 320),
            isDark: isDark),
        '$mode 弹层框边',
      );
      _expectRichInk(
        SeasonalOrnament.debugInkRects(
            SeasonalOrnamentKind.monthTrim, const Size(132, 52),
            overhang: 12, isDark: isDark),
        '$mode 月胶囊',
      );
      _expectRichInk(
        SeasonalOrnament.debugInkRects(
            SeasonalOrnamentKind.snowCap, const Size(208, 10),
            isDark: isDark),
        '$mode 雪帽',
      );
      for (final SeasonalOrnamentKind k in <SeasonalOrnamentKind>[
        SeasonalOrnamentKind.navLeftCluster,
        SeasonalOrnamentKind.navRightCluster,
      ]) {
        final List<Rect> ink = SeasonalOrnament.debugInkRects(
            k, const Size(26, 34),
            isDark: isDark);
        expect(ink, hasLength(greaterThan(8)),
            reason: '$mode $k 画件太少（不像饱满档）');
      }
    }
  });

  testWidgets('弹窗开档：整圈 dialogTrim，尺寸不变；墨迹只在内边距环里；按到不误关',
      (tester) async {
    await _openDialog(tester);
    final Size offSize =
        tester.getSize(find.byKey(const Key('glass-dialog-panel')));
    await tester.pumpWidget(const SizedBox.shrink());

    AppTokens.christmasLook = ChristmasLook.frost;
    await _openDialog(tester);

    expect(find.byType(SeasonalOrnament), findsOneWidget);
    final SeasonalOrnament o =
        tester.widget<SeasonalOrnament>(find.byType(SeasonalOrnament));
    expect(o.kind, SeasonalOrnamentKind.dialogTrim);
    expect(
      find.descendant(
        of: find.byType(SeasonalOrnament),
        matching: find.byType(IgnorePointer),
      ),
      findsOneWidget,
      reason: '挂件必须 IgnorePointer，不能抢命中区（D15）',
    );
    final Rect panelRect =
        tester.getRect(find.byKey(const Key('glass-dialog-panel')));
    expect(tester.getSize(find.byKey(const Key('glass-dialog-panel'))), offSize,
        reason: '挂件不参与布局，弹窗尺寸一个字都不能变');
    final Rect box = tester.getRect(find.byType(SeasonalOrnament));
    expect(box, panelRect.deflate(1),
        reason: '挂件盒子 = 面板整矩形内缩 1px 描边（坐标系就是面板坐标）');
    expect(tester.binding.transientCallbackCount, 0,
        reason: '挂件是静态的，不跑自己的动画');

    final List<Rect> ink = _inkOf(tester, find.byType(SeasonalOrnament));
    _expectRichInk(ink, '弹窗');
    // 内容矩形（挂件盒子坐标）：Container 的 padding 是 20/20/20/16。
    final Rect contentRect =
        Rect.fromLTRB(20, 20, box.width - 20, box.height - 16)
            .shift(box.topLeft);
    for (final Rect r in ink) {
      expect(r.overlaps(contentRect), isFalse,
          reason: '墨迹 $r 进了内容矩形 $contentRect');
      expect(r.left, greaterThanOrEqualTo(box.left - 0.01));
      expect(r.top, greaterThanOrEqualTo(box.top - 0.01));
      expect(r.right, lessThanOrEqualTo(box.right + 0.01));
      expect(r.bottom, lessThanOrEqualTo(box.bottom + 0.01));
    }
    _expectNoOverlap(ink, tester.getRect(find.text('圣诞外观')), '弹窗标题');
    _expectNoOverlap(
        ink, tester.getRect(find.byIcon(Icons.close_outlined)), '关闭钮');
    _expectNoOverlap(ink, tester.getRect(find.text('取消')), '动作按钮');
    _expectNoOverlap(
        ink, tester.getRect(find.text('这是一段用来量位置与误触的正文。')), '正文');

    // 点几处墨迹中心：如果没被面板吃掉命中，会落到遮罩上把弹窗关掉。
    final Size sz = box.size;
    final List<Offset> probes = <Offset>[
      box.topLeft + Offset(sz.width / 2, 5), // 顶雪檐 / 星
      box.topLeft + Offset(sz.width - 11, 26), // 右条大铃
      box.topLeft + Offset(12, sz.height - 8), // 左下礼盒
    ];
    for (final Offset p in probes) {
      await tester.tapAt(p);
      await tester.pumpAndSettle();
      expect(find.byType(GlassDialog), findsOneWidget,
          reason: '点到挂件 $p 不该把弹窗关了');
    }
  });

  testWidgets('320 宽 + 特大字号：弹窗挂件不压标题、不压关闭钮', (tester) async {
    AppTokens.christmasLook = ChristmasLook.frost;
    await _openDialog(tester, width: 320, height: 640, textScale: 1.4);

    final Finder orn = find.byType(SeasonalOrnament);
    final List<Rect> ink = _inkOf(tester, orn);
    _expectNoOverlap(ink, tester.getRect(find.text('圣诞外观')), '标题');
    _expectNoOverlap(ink, tester.getRect(find.byIcon(Icons.close_outlined)), '关闭钮');
    _expectNoOverlap(ink, tester.getRect(find.text('取消')), '动作按钮');
  });

  testWidgets('200×400 小窗与 900×420 横屏长正文：墨迹仍全在内边距环里',
      (tester) async {
    AppTokens.christmasLook = ChristmasLook.frost;
    for (final (double w, double h, bool longBody) in <(double, double, bool)>[
      (200, 400, false),
      (900, 420, true),
    ]) {
      await _openDialog(tester, width: w, height: h, longBody: longBody);
      final Finder orn = find.byType(SeasonalOrnament);
      expect(orn, findsOneWidget, reason: '$w×$h');
      final Rect box = tester.getRect(orn);
      final List<Rect> ink = _inkOf(tester, orn);
      expect(ink, isNotEmpty);
      final Rect contentRect =
          Rect.fromLTRB(20, 20, box.width - 20, box.height - 16)
              .shift(box.topLeft);
      for (final Rect r in ink) {
        expect(r.overlaps(contentRect), isFalse,
            reason: '$w×$h：墨迹 $r 进了内容矩形 $contentRect');
      }
      _expectNoOverlap(ink, tester.getRect(find.text('圣诞外观')), '$w×$h 标题');
      _expectNoOverlap(
          ink, tester.getRect(find.byIcon(Icons.close_outlined)), '$w×$h 关闭钮');
      _expectNoOverlap(ink, tester.getRect(find.text('取消')), '$w×$h 按钮');
      if (longBody) {
        _expectNoOverlap(
          ink,
          tester.getRect(find.descendant(
              of: find.byType(GlassDialog),
              matching: find.byType(SingleChildScrollView))),
          '$w×$h 滚动正文区',
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('底部弹层：整圈 sheetTrim，外壳尺寸不变，墨迹不压把手 / 标题 / 内容',
      (tester) async {
    await _pumpSheet(tester);
    final Size offSize = tester.getSize(find.byType(GlassSheetPanel));
    await tester.pumpWidget(const SizedBox.shrink());

    AppTokens.christmasLook = ChristmasLook.frost;
    await _pumpSheet(tester);

    expect(find.byType(SeasonalOrnament), findsOneWidget);
    final SeasonalOrnament o =
        tester.widget<SeasonalOrnament>(find.byType(SeasonalOrnament));
    expect(o.kind, SeasonalOrnamentKind.sheetTrim);
    expect(tester.getSize(find.byType(GlassSheetPanel)), offSize,
        reason: '挂件不参与布局，弹层外壳尺寸不变');

    final Rect box = tester.getRect(find.byType(SeasonalOrnament));
    final List<Rect> ink = _inkOf(tester, find.byType(SeasonalOrnament));
    _expectRichInk(ink, '弹层');
    final Rect handle = tester.getRect(find.byKey(kGlassSheetHandleKey));
    expect(handle.center.dx, closeTo(box.center.dx, 0.6),
        reason: '盒子 = 面板整矩形（把手居中）');
    final Rect contentRect = box.deflate(20);
    for (final Rect r in ink) {
      expect(r.overlaps(contentRect), isFalse,
          reason: '墨迹 $r 进了弹层内容矩形 $contentRect');
      expect(r.left, greaterThanOrEqualTo(box.left - 0.01));
      expect(r.top, greaterThanOrEqualTo(box.top - 0.01));
      expect(r.right, lessThanOrEqualTo(box.right + 0.01));
      expect(r.bottom, lessThanOrEqualTo(box.bottom + 0.01));
    }
    _expectNoOverlap(ink, handle, '把手');
    _expectNoOverlap(ink, tester.getRect(find.text('圣诞弹层')), '标题');
    _expectNoOverlap(
        ink, tester.getRect(find.byKey(const Key('sheet-content'))), '内容');

    // 窄窗一档也守同一条不变量。
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpSheet(tester, width: 320, height: 640);
    final Finder orn = find.byType(SeasonalOrnament);
    expect(orn, findsOneWidget);
    final List<Rect> narrowInk = _inkOf(tester, orn);
    final Rect narrowBox = tester.getRect(orn);
    _expectNoOverlap(narrowInk, tester.getRect(find.byKey(kGlassSheetHandleKey)), '窄窗把手');
    _expectNoOverlap(narrowInk, tester.getRect(find.text('圣诞弹层')), '窄窗标题');
    for (final Rect r in narrowInk) {
      expect(r.overlaps(narrowBox.deflate(20)), isFalse,
          reason: '窄窗：墨迹 $r 进了内容矩形');
    }
  });

  testWidgets('底栏（标准档 420）：三簇饱满挂件，胶囊尺寸不变，墨迹不压图标 / 文字',
      (tester) async {
    await _pumpNav(tester);
    final Size offCapsule =
        tester.getSize(find.byKey(const Key('nav-capsule')));
    await tester.pumpWidget(const SizedBox.shrink());

    AppTokens.christmasLook = ChristmasLook.frost;
    await _pumpNav(tester);

    final List<SeasonalOrnament> all =
        tester.widgetList<SeasonalOrnament>(find.byType(SeasonalOrnament))
            .toList();
    expect(all.length, 3, reason: '底栏是雪帽 + 左右两端帽簇');
    expect(
      all.map((SeasonalOrnament o) => o.kind).toSet(),
      <SeasonalOrnamentKind>{
        SeasonalOrnamentKind.snowCap,
        SeasonalOrnamentKind.navLeftCluster,
        SeasonalOrnamentKind.navRightCluster,
      },
    );
    expect(tester.getSize(find.byKey(const Key('nav-capsule'))), offCapsule,
        reason: '挂件是叠上去的，胶囊布局不变');

    final Rect capsule = tester.getRect(find.byKey(const Key('nav-capsule')));
    final Finder snow = _ornamentOfKind(SeasonalOrnamentKind.snowCap);
    expect(tester.getSize(snow), Size(capsule.width, 10),
        reason: 'v0.14.32：雪檐铺满胶囊全宽（不再只盖中间一段）');
    expect(
      find.descendant(
          of: find.byKey(const Key('nav-capsule')), matching: snow),
      findsOneWidget,
      reason: '雪檐插在胶囊自己的 child 里（玻璃之上）',
    );
    expect(
      _paintOrder(tester, find.byKey(const Key('nav-capsule')), snow) <
          _paintOrder(tester, find.byKey(const Key('nav-capsule')),
              find.byKey(const Key('nav-highlight'))),
      isTrue,
      reason: '雪檐与帽簇画在滑块之下（先画雪、后画高亮块）',
    );
    for (final (IconData icon, String label) in _navItems) {
      final Rect iconRect = tester.getRect(find.byIcon(icon));
      final Rect labelRect = tester.getRect(find.text(label));
      for (final SeasonalOrnament o in all) {
        final Finder f = _ornamentOfKind(o.kind);
        final List<Rect> ink = _inkOf(tester, f);
        expect(
          find.descendant(of: f, matching: find.byType(IgnorePointer)),
          findsOneWidget,
        );
        expect(find.descendant(of: f, matching: find.byType(Transform)),
            findsNothing);
        for (final Rect r in ink) {
          expect(r.overlaps(iconRect), isFalse,
              reason: '${o.kind} 墨迹 $r 压到图标 $icon');
          expect(r.overlaps(labelRect), isFalse,
              reason: '${o.kind} 墨迹 $r 压到文字「$label」');
          expect(r.left, greaterThanOrEqualTo(capsule.left - 0.01));
          expect(r.top, greaterThanOrEqualTo(capsule.top - 0.01));
          expect(r.right, lessThanOrEqualTo(capsule.right + 0.01));
          expect(r.bottom, lessThanOrEqualTo(capsule.bottom + 0.01),
              reason: '${o.kind} 墨迹 $r 越出胶囊 $capsule');
        }
      }
    }
  });

  testWidgets('底栏窄屏 320：帽簇让位，只留一条雪帽', (tester) async {
    AppTokens.christmasLook = ChristmasLook.frost;
    await _pumpNav(tester, width: 320, height: 900);
    final List<SeasonalOrnament> all =
        tester.widgetList<SeasonalOrnament>(find.byType(SeasonalOrnament))
            .toList();
    expect(all.length, 1);
    expect(all.single.kind, SeasonalOrnamentKind.snowCap);
    final Rect capsule = tester.getRect(find.byKey(const Key('nav-capsule')));
    for (final Rect r in _inkOf(tester, find.byType(SeasonalOrnament))) {
      expect(capsule.inflate(0.01).contains(r.topLeft), isTrue);
      expect(r.right, lessThanOrEqualTo(capsule.right + 0.01));
    }
    for (final (IconData icon, String label) in _navItems) {
      _expectNoOverlap(
          _inkOf(tester, find.byType(SeasonalOrnament)),
          tester.getRect(find.byIcon(icon)),
          '窄屏图标');
      _expectNoOverlap(_inkOf(tester, find.byType(SeasonalOrnament)),
          tester.getRect(find.text(label)), '窄屏文字');
    }
  });

  testWidgets('底栏矮屏（900×420，52 高胶囊）：三簇按 0.8 缩，仍不压图标 / 文字',
      (tester) async {
    AppTokens.christmasLook = ChristmasLook.frost;
    await _pumpNav(tester, width: 900, height: 420);
    final Rect capsule = tester.getRect(find.byKey(const Key('nav-capsule')));
    expect(capsule.height, closeTo(52, 0.01));
    expect(find.byType(SeasonalOrnament), findsNWidgets(3));
    final Size snowSize =
        tester.getSize(_ornamentOfKind(SeasonalOrnamentKind.snowCap));
    expect(snowSize.height, closeTo(8, 0.01),
        reason: '矮屏雪帽高 8');
    expect(snowSize.width, closeTo(capsule.width, 0.01),
        reason: '矮屏雪檐同样铺满全宽');
    final Size clusterSize =
        tester.getSize(_ornamentOfKind(SeasonalOrnamentKind.navLeftCluster));
    expect(clusterSize, const Size(26 * 0.8, 34 * 0.8));
    for (final (IconData icon, String label) in _navItems) {
      for (final SeasonalOrnament o
          in tester.widgetList<SeasonalOrnament>(find.byType(SeasonalOrnament))) {
        final List<Rect> ink = _inkOf(tester, _ornamentOfKind(o.kind));
        _expectNoOverlap(ink, tester.getRect(find.byIcon(icon)), '矮屏图标');
        _expectNoOverlap(ink, tester.getRect(find.text(label)), '矮屏文字');
      }
    }
  });

  testWidgets('底栏液态档：雪檐全宽在透镜之下、帽簇在雪下，不再随透镜挤压变形',
      (tester) async {
    liquidGlassActive.value = true;
    AppTokens.christmasLook = ChristmasLook.frost;
    await _pumpNav(tester);

    final Finder track = find.byKey(const Key('nav-capsule'));
    final Finder snow = _ornamentOfKind(SeasonalOrnamentKind.snowCap);
    expect(find.byType(SeasonalOrnament), findsNWidgets(3));
    final LiquidTrack t = tester.widget<LiquidTrack>(track);
    expect(t.underlay, isNotNull,
        reason: '液态档挂件走 LiquidTrack.underlay（边光之后、透镜之前）');
    final Rect capsule = tester.getRect(track);
    expect(tester.getSize(snow), Size(capsule.width, 10),
        reason: '雪檐铺满胶囊全宽');
    expect(find.descendant(of: track, matching: snow), findsOneWidget);
    expect(
      find
          .ancestor(of: snow, matching: find.byType(ClipRRect))
          .evaluate()
          .any((Element e) =>
              (e.widget as ClipRRect).borderRadius ==
              BorderRadius.circular(capsule.height / 2)),
      isTrue,
      reason: '雪檐裁在胶囊圆角内',
    );
    expect(
      _paintOrder(tester, track, snow) <
          _paintOrder(tester, track,
              find.descendant(of: track, matching: find.byType(LiquidLens))),
      isTrue,
      reason: '雪檐画在透镜之下（先画雪、后画透镜）',
    );
    for (final SeasonalOrnament o
        in tester.widgetList<SeasonalOrnament>(find.byType(SeasonalOrnament))) {
      expect(
          find.descendant(
              of: _ornamentOfKind(o.kind),
              matching: find.byType(Transform)),
          findsNothing);
    }

    // 拖动中透镜滑过雪檐：挂件不套任何变换（v0.14.32 移除了挤压 / 色散联动）。
    final TestGesture g = await tester.startGesture(
        Offset(capsule.left + capsule.width * 0.2, capsule.center.dy));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
        find.descendant(
            of: find.byType(SeasonalOrnament),
            matching: find.byType(Transform)),
        findsNothing,
        reason: '拖动中挂件也不变形');
    expect(
      _paintOrder(tester, track, snow) <
          _paintOrder(tester, track,
              find.descendant(of: track, matching: find.byType(LiquidLens))),
      isTrue,
      reason: '拖动中层级不变',
    );
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('底栏液态档窄屏 320：只有一条全宽雪帽走 underlay', (tester) async {
    liquidGlassActive.value = true;
    AppTokens.christmasLook = ChristmasLook.frost;
    await _pumpNav(tester, width: 320, height: 900);
    final Finder track = find.byKey(const Key('nav-capsule'));
    expect(find.byType(SeasonalOrnament), findsOneWidget);
    expect(tester.widget<LiquidTrack>(track).underlay, isNotNull);
    expect(tester.getSize(find.byType(SeasonalOrnament)).width,
        tester.getRect(track).width);
    expect(
      _paintOrder(tester, track, find.byType(SeasonalOrnament)) <
          _paintOrder(tester, track,
              find.descendant(of: track, matching: find.byType(LiquidLens))),
      isTrue,
    );
  });

  testWidgets('底栏标准档：拖动中挂件不变形、始终在滑块之下', (tester) async {
    AppTokens.christmasLook = ChristmasLook.frost;
    await _pumpNav(tester);
    final Finder track = find.byKey(const Key('nav-capsule'));
    final Rect capsule = tester.getRect(track);
    final TestGesture g = await tester.startGesture(
        Offset(capsule.left + capsule.width * 0.2, capsule.center.dy));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
        find.descendant(
            of: find.byType(SeasonalOrnament),
            matching: find.byType(Transform)),
        findsNothing);
    expect(
      _paintOrder(tester, track,
              _ornamentOfKind(SeasonalOrnamentKind.snowCap)) <
          _paintOrder(tester, track, find.byKey(const Key('nav-highlight'))),
      isTrue,
      reason: '拖动中雪檐仍在滑块之下',
    );
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('日历单行档：年月胶囊挂 monthTrim，不压年月文字，墨迹在允许带内',
      (tester) async {
    await _pumpCalendarChristmas(tester, width: 420, height: 1600);

    expect(find.byKey(const Key('header-single-row')), findsOneWidget);
    expect(find.byType(SeasonalOrnament), findsNWidgets(2),
        reason: '两行档以外：年月胶囊 monthTrim + 信息卡 cardTrim 各一枚');
    expect(_ornamentOfKind(SeasonalOrnamentKind.cardTrim), findsOneWidget,
        reason: '信息卡在圣诞档挂 cardTrim（v0.14.31）');
    final SeasonalOrnament o = tester
        .widget<SeasonalOrnament>(_ornamentOfKind(SeasonalOrnamentKind.monthTrim));
    expect(o.kind, SeasonalOrnamentKind.monthTrim);
    expect(o.overhang, 12, reason: '普通档：胶囊上沿之上留 12（= 顶栏上留白）');

    final Finder orn = _ornamentOfKind(SeasonalOrnamentKind.monthTrim);
    final Rect box = tester.getRect(orn);
    final String ym = L10n.yearMonth(appNow());
    final Finder monthText = find.text(ym);
    final Finder pill =
        find.ancestor(of: monthText, matching: find.byType(GlassPill));
    expect(pill, findsOneWidget);
    final Rect pillRect = tester.getRect(pill.first);
    final Rect textRect = tester.getRect(monthText);

    // 盒子 = 胶囊向左右各扩 6、向上一共多出 overhang。
    expect(box.left, closeTo(pillRect.left - 6, 0.01));
    expect(box.right, closeTo(pillRect.right + 6, 0.01));
    expect(box.top, closeTo(pillRect.top - 12, 0.01));
    expect(box.bottom, closeTo(pillRect.bottom, 0.01));
    final double pillTop = pillRect.top;

    final List<Rect> ink = _inkOf(tester, orn);
    _expectRichInk(ink, '月胶囊');
    _expectNoOverlap(ink, textRect, '年月文字');
    _expectNoOverlap(ink, tester.getRect(monthText), '年月文字');
    for (final Rect r in ink) {
      expect(r.top, greaterThanOrEqualTo(box.top - 0.01),
          reason: '墨迹 $r 越过盒子上沿（顶栏留白之外）');
      expect(r.bottom, lessThanOrEqualTo(pillTop + 8.01),
          reason: '墨迹 $r 往胶囊里压得太深（超过上沿下 8dp）');
      expect(r.left, greaterThanOrEqualTo(box.left - 0.01));
      expect(r.right, lessThanOrEqualTo(box.right + 0.01));
    }
    await _disposeCalendar(tester);
  });

  test('雪檐（v0.14.32）：cornerRadius > 0 时墨迹铺满 0..w 且不出盒', () {
    for (final bool isDark in <bool>[true, false]) {
      for (final Size s in const <Size>[Size(372, 10), Size(320, 8)]) {
        final List<Rect> full = SeasonalOrnament.debugInkRects(
            SeasonalOrnamentKind.snowCap, s,
            isDark: isDark, cornerRadius: 16);
        final Rect union = full.reduce((Rect a, Rect b) => a.expandToInclude(b));
        expect(union.left, closeTo(0, 0.01));
        expect(union.right, closeTo(s.width, 0.01),
            reason: '全宽雪檐墨迹应贴满 0..w');
        expect(union.top, greaterThanOrEqualTo(-0.01));
        expect(union.bottom, lessThanOrEqualTo(s.height + 0.01));
      }
    }
  });

  testWidgets('月胶囊（v0.14.32）：光栅化后墨迹全在「胶囊 ∪ 上移雪唇」里，不越出胶囊轮廓',
      (tester) async {
    const int wi = 192;
    const int hi = 52;
    const Size size = Size(192, 52);
    const double overhang = 12;
    const double r = 20;
    final RRect pill =
        RRect.fromLTRBR(6, overhang, 186, 52, const Radius.circular(r));
    final RRect lip = RRect.fromLTRBR(
        6, overhang - 2.6, 186, 52, const Radius.circular(r));
    for (final bool isDark in <bool>[true, false]) {
      await tester.runAsync(() async {
        final ui.PictureRecorder rec = ui.PictureRecorder();
        final Canvas canvas = Canvas(rec, Offset.zero & size);
        paintOrnament(
          canvas,
          SeasonalOrnamentKind.monthTrim,
          size,
          OrnamentColors(christmasPaletteFor(ChristmasLook.frost)!,
              isDark: isDark),
          overhang: overhang,
        );
        final ui.Image img = await rec.endRecording().toImage(wi, hi);
        final ByteData data =
            (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        img.dispose();
        var painted = 0;
        for (var y = 0; y < hi; y++) {
          for (var x = 0; x < wi; x++) {
            final int alpha = data.getUint8((y * wi + x) * 4 + 3);
            if (alpha <= 4) continue;
            painted++;
            final Offset center = Offset(x + 0.5, y + 0.5);
            final bool inside = pill.inflate(1.2).contains(center) ||
                lip.inflate(1.2).contains(center);
            expect(inside, isTrue,
                reason: '${isDark ? '深' : '浅'}色：($x,$y) α=$alpha 落在胶囊轮廓之外');
          }
        }
        expect(painted, greaterThan(300), reason: '月胶囊几乎没画出东西');
      });
    }
  });

  testWidgets('日历两行档（320×640）：不挂任何挂件', (tester) async {
    await _pumpCalendarChristmas(tester,
        width: 320, height: 640, textScale: 1.2);
    expect(find.byKey(const Key('header-two-row')), findsOneWidget,
        reason: '320 宽 + 放大字号应走两行档');
    expect(_ornamentOfKind(SeasonalOrnamentKind.monthTrim), findsNothing,
        reason: '两行档年月胶囊已塞满整行，不挂月胶囊挂件');
    await _disposeCalendar(tester);
  });

  test('v0.14.31 新挂件：浅深两档都有墨迹且全在自身盒内', () {
    for (final bool isDark in <bool>[true, false]) {
      final String mode = isDark ? '深色' : '浅色';
      final Map<SeasonalOrnamentKind, Size> boxes = <SeasonalOrnamentKind, Size>{
        SeasonalOrnamentKind.titleCluster: const Size(48, 48),
        SeasonalOrnamentKind.pageEave: const Size(420, 8),
        SeasonalOrnamentKind.wreath: const Size(88, 88),
        SeasonalOrnamentKind.santaHat: const Size(44, 36),
        SeasonalOrnamentKind.miniBell: const Size(16, 16),
      };
      boxes.forEach((SeasonalOrnamentKind kind, Size size) {
        final List<Rect> ink = SeasonalOrnament.debugInkRects(kind, size,
            isDark: isDark);
        expect(ink, isNotEmpty, reason: '$mode $kind 没画出任何墨迹');
        final int minParts = switch (kind) {
          SeasonalOrnamentKind.titleCluster => 10,
          SeasonalOrnamentKind.pageEave => 3,
          SeasonalOrnamentKind.wreath => 10,
          SeasonalOrnamentKind.santaHat => 1,
          SeasonalOrnamentKind.miniBell => 1,
          _ => 1,
        };
        expect(ink.length, greaterThanOrEqualTo(minParts),
            reason: '$mode $kind 画件太少（只有 ${ink.length} 段）');
        for (final Rect r in ink) {
          expect(r.left, greaterThanOrEqualTo(-0.01),
              reason: '$mode $kind 墨迹 $r 越过盒子左沿');
          expect(r.top, greaterThanOrEqualTo(-0.01),
              reason: '$mode $kind 墨迹 $r 越过盒子上沿');
          expect(r.right, lessThanOrEqualTo(size.width + 0.01),
              reason: '$mode $kind 墨迹 $r 越过盒子右沿');
          expect(r.bottom, lessThanOrEqualTo(size.height + 0.01),
              reason: '$mode $kind 墨迹 $r 越过盒子下沿');
        }
      });
      final Rect wreathUnion = SeasonalOrnament.debugInkRects(
              SeasonalOrnamentKind.wreath, const Size(88, 88),
              isDark: isDark)
          .reduce((Rect a, Rect b) => a.expandToInclude(b));
      expect(wreathUnion.width, greaterThan(60),
          reason: '$mode 花环只有 ${wreathUnion.width} 宽（不够饱满）');
      final Rect clusterUnion = SeasonalOrnament.debugInkRects(
              SeasonalOrnamentKind.titleCluster, const Size(48, 48),
              isDark: isDark)
          .reduce((Rect a, Rect b) => a.expandToInclude(b));
      expect(clusterUnion.width, greaterThan(30),
          reason: '$mode 标题角簇只有 ${clusterUnion.width} 宽');
    }
  });

  testWidgets('日历信息卡（圣诞档）：cardTrim 只画在留白环里，定高与内容一字不动',
      (tester) async {
    for (final (double w, double h, double scale) in <(double, double, double)>[
      (420, 1600, 1),
      (320, 640, 1.6),
    ]) {
      await _pumpCalendarChristmas(tester,
          width: w, height: h, textScale: scale, christmas: false);
      final Rect offBox =
          tester.getRect(find.byKey(const Key('info-card-box')));
      final Rect offContent =
          tester.getRect(find.byKey(const Key('info-card-content')));
      final Rect offPanel =
          tester.getRect(find.byKey(const Key('info-card-panel')));
      await _disposeCalendar(tester);

      await _pumpCalendarChristmas(tester,
          width: w, height: h, textScale: scale);
      final Finder orn = _ornamentOfKind(SeasonalOrnamentKind.cardTrim);
      expect(orn, findsOneWidget, reason: '$w×$h：信息卡应挂 cardTrim');
      final SeasonalOrnament o = tester.widget<SeasonalOrnament>(orn);
      expect(o.barWidth, 6, reason: '底栏完整卡左侧有 6dp 装饰色条');
      expect(
        find.descendant(of: orn, matching: find.byType(IgnorePointer)),
        findsOneWidget,
        reason: '挂件必须 IgnorePointer，不抢命中区',
      );
      expect(tester.getRect(find.byKey(const Key('info-card-box'))), offBox,
          reason: '$w×$h：盒子尺寸与关档一致');
      expect(tester.getRect(find.byKey(const Key('info-card-content'))),
          offContent,
          reason: '$w×$h：内容矩形与关档一致');
      final Rect panelRect =
          tester.getRect(find.byKey(const Key('info-card-panel')));
      expect(panelRect, offPanel, reason: '$w×$h：面板与关档一致（没被压扁）');
      final Rect box = tester.getRect(orn);
      expect(box, panelRect, reason: '$w×$h：挂件盒子 = 面板整矩形');

      final List<Rect> ink = _inkOf(tester, orn);
      _expectRichInk(ink, '$w×$h 信息卡');
      final Rect contentRect = Rect.fromLTRB(
          box.left + o.contentInset.left,
          box.top + o.contentInset.top,
          box.right - o.contentInset.right,
          box.bottom - o.contentInset.bottom);
      final Rect barRect =
          tester.getRect(find.byKey(const Key('info-card-accent-bar')));
      for (final Rect r in ink) {
        expect(r.overlaps(contentRect), isFalse,
            reason: '$w×$h：墨迹 $r 进了内容矩形 $contentRect');
        expect(r.overlaps(barRect), isFalse,
            reason: '$w×$h：墨迹 $r 压到了左侧色条 $barRect');
        expect(r.left, greaterThanOrEqualTo(box.left - 0.01));
        expect(r.top, greaterThanOrEqualTo(box.top - 0.01));
        expect(r.right, lessThanOrEqualTo(box.right + 0.01));
        expect(r.bottom, lessThanOrEqualTo(box.bottom + 0.01));
      }
      // 卡片内容里的每段文字都不与墨迹相交（不论选中了哪一天）。
      final Finder texts = find.descendant(
          of: find.byKey(const Key('info-card-content')),
          matching: find.byType(Text));
      expect(texts, findsWidgets);
      for (final Element e in texts.evaluate()) {
        final RenderBox rb = e.renderObject! as RenderBox;
        final Rect tr = MatrixUtils.transformRect(
            rb.getTransformTo(null), Offset.zero & rb.size);
        for (final Rect r in ink) {
          expect(r.overlaps(tr), isFalse,
              reason: '$w×$h：墨迹 $r 压到文字「${(e.widget as Text).data}」$tr');
        }
      }
      await _disposeCalendar(tester);
    }
  });

  testWidgets('日历信息卡小窗紧凑档（200×400）：cardTrim 同样只在留白环里', (tester) async {
    await _pumpCalendarChristmas(tester, width: 200, height: 400);
    final Finder orn = _ornamentOfKind(SeasonalOrnamentKind.cardTrim);
    expect(orn, findsOneWidget, reason: '紧凑卡（小窗）也要挂 cardTrim');
    final SeasonalOrnament o = tester.widget<SeasonalOrnament>(orn);
    expect(o.barWidth, 0, reason: '紧凑卡没有左侧色条');
    final Rect box = tester.getRect(orn);
    final List<Rect> ink = _inkOf(tester, orn);
    final Rect contentRect = Rect.fromLTRB(
        box.left + o.contentInset.left,
        box.top + o.contentInset.top,
        box.right - o.contentInset.right,
        box.bottom - o.contentInset.bottom);
    for (final Rect r in ink) {
      expect(r.overlaps(contentRect), isFalse,
          reason: '紧凑卡墨迹 $r 进了内容矩形 $contentRect');
      expect(r.left, greaterThanOrEqualTo(box.left - 0.01));
      expect(r.top, greaterThanOrEqualTo(box.top - 0.01));
      expect(r.right, lessThanOrEqualTo(box.right + 0.01));
      expect(r.bottom, lessThanOrEqualTo(box.bottom + 0.01));
    }
    final Rect panelBox =
        tester.getRect(find.byKey(const Key('info-card-compact-panel')));
    expect(box, panelBox, reason: '紧凑卡：挂件盒子 = 面板整矩形');
    // 紧凑卡里至少有一段文字，且不与墨迹相交。
    final Finder texts = find.descendant(
        of: find.byKey(const Key('info-card-compact-panel')),
        matching: find.byType(Text));
    expect(texts, findsWidgets, reason: '紧凑卡里应能找到文字');
    for (final Element e in texts.evaluate()) {
      final RenderBox rb = e.renderObject! as RenderBox;
      final Rect tr = MatrixUtils.transformRect(
          rb.getTransformTo(null), Offset.zero & rb.size);
      if (tr.width <= 0 || tr.height <= 0) continue;
      for (final Rect r in ink) {
        expect(r.overlaps(tr), isFalse,
            reason: '紧凑卡墨迹 $r 压到文字「${(e.widget as Text).data}」$tr');
      }
    }
    await _disposeCalendar(tester);
  });
}
