// app/test/christmas_ornament_test.dart
//
// 圣诞档小挂件（v0.14.29）的护栏：
//   1. 关档：宿主里一颗挂件都没有（widget 树与中性档一致，宿主不插节点）。
//   2. 开档：GlassDialog 恰一颗冬青霜果；GlassSheetPanel 恰一颗金铃；
//      底栏胶囊一颗松枝金铃 + 一条雪帽；挂件是 IgnorePointer、不跑自己的动画。
//   3. 挂件不改变宿主尺寸（不参与布局）；不压弹窗标题、不压关闭钮（320 宽 +
//      特大字号下同判）；点到挂件不会把弹窗误关。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/widgets/glass_action_button.dart';
import 'package:shiftassistantpro/core/widgets/glass_dialog.dart';
import 'package:shiftassistantpro/core/widgets/glass_sheet_header.dart';
import 'package:shiftassistantpro/core/widgets/glass_sheet_panel.dart';
import 'package:shiftassistantpro/core/widgets/seasonal_ornament.dart';
import 'package:shiftassistantpro/features/home/glass_nav_bar.dart';

const List<(IconData, String)> _navItems = <(IconData, String)>[
  (Icons.calendar_month_outlined, '日历'),
  (Icons.alarm_outlined, '闹钟'),
  (Icons.event_note_outlined, '待办'),
  (Icons.person_outlined, '我的'),
];

/// 以真实入口 `showGlassDialog` 打开一只带关闭钮的弹窗。
Future<void> _openDialog(
  WidgetTester tester, {
  double width = 420,
  double height = 900,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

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
                  content: const Text('这是一段用来量位置与误触的正文。'),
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

Future<void> _pumpSheet(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: GlassSheetPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              GlassSheetHeader(title: '圣诞弹层'),
              SizedBox(height: 120),
            ],
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _pumpNav(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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

void main() {
  setUp(() {
    AppTokens.christmasLook = ChristmasLook.off;
  });

  tearDown(() {
    AppTokens.christmasLook = ChristmasLook.off;
  });

  testWidgets('关档：挂件件直接返回空，三处宿主都没有挂件', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: SeasonalOrnament(kind: SeasonalOrnamentKind.hollyBerry),
        ),
      ),
    ));
    expect(
      find.descendant(
        of: find.byType(SeasonalOrnament),
        matching: find.byType(CustomPaint),
      ),
      findsNothing,
      reason: '关档时 SeasonalOrnament 不该画任何东西',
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

  testWidgets('开档：弹窗恰一颗冬青霜果，尺寸不变；挂件不可点、按到不误关', (tester) async {
    await _openDialog(tester);
    final Size offSize =
        tester.getSize(find.byKey(const Key('glass-dialog-panel')));
    await tester.pumpWidget(const SizedBox.shrink());

    AppTokens.christmasLook = ChristmasLook.frost;
    await _openDialog(tester);

    expect(find.byType(SeasonalOrnament), findsOneWidget);
    final SeasonalOrnament o =
        tester.widget<SeasonalOrnament>(find.byType(SeasonalOrnament));
    expect(o.kind, SeasonalOrnamentKind.hollyBerry);
    expect(
      find.descendant(
        of: find.byType(SeasonalOrnament),
        matching: find.byType(IgnorePointer),
      ),
      findsOneWidget,
      reason: '挂件必须 IgnorePointer，不能抢命中区（D15）',
    );
    final Size onSize =
        tester.getSize(find.byKey(const Key('glass-dialog-panel')));
    expect(onSize, offSize, reason: '挂件不参与布局，弹窗尺寸一个字都不能变');

    // 点挂件中心：如果挂件没被面板吃掉命中，点会落到遮罩上把弹窗关掉。
    final Offset center =
        tester.getCenter(find.byType(SeasonalOrnament));
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(find.byType(GlassDialog), findsOneWidget,
        reason: '点到挂件不该把弹窗关了');
  });

  testWidgets('320 宽 + 特大字号：挂件不压标题、不压关闭钮', (tester) async {
    AppTokens.christmasLook = ChristmasLook.frost;
    await _openDialog(tester, width: 320, height: 640, textScale: 1.4);

    final Rect ornament =
        tester.getRect(find.byType(SeasonalOrnament));
    final Rect title = tester.getRect(find.text('圣诞外观'));
    final Rect close = tester.getRect(find.byIcon(Icons.close_outlined));
    expect(ornament.overlaps(title), isFalse,
        reason: '挂件 $ornament 压到了标题 $title');
    expect(ornament.overlaps(close), isFalse,
        reason: '挂件 $ornament 压到了关闭钮 $close');
  });

  testWidgets('底部弹层：开档把手右侧一颗金铃，外壳尺寸不变', (tester) async {
    await _pumpSheet(tester);
    final Size offSize =
        tester.getSize(find.byType(GlassSheetPanel));
    await tester.pumpWidget(const SizedBox.shrink());

    AppTokens.christmasLook = ChristmasLook.frost;
    await _pumpSheet(tester);

    expect(find.byType(SeasonalOrnament), findsOneWidget);
    final SeasonalOrnament o =
        tester.widget<SeasonalOrnament>(find.byType(SeasonalOrnament));
    expect(o.kind, SeasonalOrnamentKind.pineBell);
    expect(tester.getSize(find.byType(GlassSheetPanel)), offSize);
  });

  testWidgets('底栏：开档两颗（雪帽 + 松枝金铃），胶囊尺寸不变', (tester) async {
    await _pumpNav(tester);
    final Size offCapsule =
        tester.getSize(find.byKey(const Key('nav-capsule')));
    await tester.pumpWidget(const SizedBox.shrink());

    AppTokens.christmasLook = ChristmasLook.frost;
    await _pumpNav(tester);

    final List<SeasonalOrnament> all =
        tester.widgetList<SeasonalOrnament>(find.byType(SeasonalOrnament))
            .toList();
    expect(all.length, 2, reason: '底栏是一颗松枝金铃 + 一条雪帽');
    expect(
      all.map((SeasonalOrnament o) => o.kind).toSet(),
      <SeasonalOrnamentKind>{
        SeasonalOrnamentKind.pineBell,
        SeasonalOrnamentKind.snowCap,
      },
    );
    expect(tester.getSize(find.byKey(const Key('nav-capsule'))), offCapsule,
        reason: '挂件是叠上去的，胶囊布局不变');
  });
}
