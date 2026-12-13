// app/test/glass_white_on_white_test.dart
//
// 「白压白」护栏（v0.14.12）。
//
// 起因：用户 2026-12-07 报「打赏金额界面关掉液态玻璃后，滑道消失了」。
// 根因不是一个开关，而是**一批标准档玻璃配方在纯白底上等于没画**：
// `glassTint` / `glassBorder` 的浅色档是白色 @0.80 / @0.90，而弹窗与实心弹层
// 的底是 `colorScheme.surface` = **纯白 #FFFFFF**。液态档之所以看得见，是因为
// 它的胶囊走 `navFill` / `navBorder`（浅色下是一道深色细线）。
//
// 这一组用例钉三件事：
//   1) 标准档的分段器滑道、开关关闭态轨道、输入框描边、弹窗 ✕ 圆底，
//      在**纯白底**上都有可辨识的轮廓（描边合成后与白底的对比 ≥ 1.15）；
//   2) 它们走的就是 `navBorder` —— 不是又抄了一遍别的颜色；
//   3) 深色档两值本来就相等（`navBorder` 深色 = `glassBorder` 深色 = 白 @0.16），
//      换描边不会动深色档一个像素。
//
// 别把判据换成「有没有 border」：白色描边也是 border，那正是这次要拦的东西。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/nav_tokens.dart';
import 'package:shiftassistantpro/core/glass/glass.dart';
import 'package:shiftassistantpro/core/widgets/glass_dialog.dart';
import 'package:shiftassistantpro/core/widgets/glass_input.dart';
import 'package:shiftassistantpro/core/widgets/glass_segment.dart';
import 'package:shiftassistantpro/core/widgets/glass_switch.dart';

/// 描边压在白底上之后的对比度。
///
/// 1.15 是「看得出来是一道线」的下限：`navBorder` 浅色档合成后约 1.36、
/// 输入框那档（×0.8）约 1.28；而旧的白色 @0.90 描边合成后是 1.0 —— 完全隐身。
double _contrastOnWhite(Color c) {
  final double l = Color.alphaBlend(c, Colors.white).computeLuminance();
  // 白色亮度是 1.0。
  return (1.0 + 0.05) / (l + 0.05);
}

Widget _host(Widget child) => MaterialApp(
      theme: ThemeData(brightness: Brightness.light),
      home: Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: child),
      ),
    );

void main() {
  setUp(() {
    liquidGlassActive.value = false; // 标准档那棵树
    addTearDown(() => liquidGlassActive.value = false);
  });

  testWidgets('浅色 + 白底：分段器滑道的描边可见', (tester) async {
    await tester.pumpWidget(_host(SizedBox(
      width: 300,
      child: GlassSegment(
        count: 4,
        selectedIndex: 0,
        onSelected: (_) {},
        itemBuilder: (int i, bool selected) => Text('$i'),
      ),
    )));
    await tester.pumpAndSettle();

    // 滑道是那层「有纯色填充 + 有描边」的 DecoratedBox；滑块是渐变、没有描边。
    final DecoratedBox track = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .firstWhere((DecoratedBox w) {
      final Decoration d = w.decoration;
      return d is BoxDecoration && d.color != null && d.border != null;
    });
    final BorderSide side = (track.decoration as BoxDecoration).border!.top;

    expect(side.color, NavTokens.navBorder(false),
        reason: '滑道描边必须走 navBorder —— glassBorder 在浅色下是白 @0.90，白压白');
    expect(_contrastOnWhite(side.color), greaterThanOrEqualTo(1.15),
        reason: '白底上读不出滑道的轮廓');
  });

  testWidgets('浅色 + 白底：开关关闭态的描边可见', (tester) async {
    await tester.pumpWidget(_host(GlassSwitch(
      value: false,
      onChanged: (_) {},
    )));
    await tester.pumpAndSettle();

    final AnimatedContainer box =
        tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
    final BoxDecoration deco = box.decoration! as BoxDecoration;

    expect(deco.border!.top.color, NavTokens.navBorder(false),
        reason: '关闭态轨道描边必须走 navBorder');
    expect(_contrastOnWhite(deco.border!.top.color),
        greaterThanOrEqualTo(1.15),
        reason: '白底上读不出轨道 —— 只剩一颗白钮');
    // 填充与旧值几乎相同（浅色 0.56 ≈ 原 0.54），页面上的观感不该变。
    expect(deco.color, NavTokens.navFill(false).first);
  });

  testWidgets('浅色 + 白底：未聚焦输入框的描边可见', (tester) async {
    late InputDecoration decoration;
    await tester.pumpWidget(_host(Builder(builder: (BuildContext context) {
      decoration = glassInputDecoration(context);
      return TextField(decoration: decoration);
    })));
    await tester.pumpAndSettle();

    final Color side = decoration.enabledBorder!.borderSide.color;
    expect(side, NavTokens.navBorder(false).withValues(alpha: 0.8),
        reason: '输入框描边必须走 navBorder');
    expect(_contrastOnWhite(side), greaterThanOrEqualTo(1.15),
        reason: '白弹窗里未聚焦的输入框会完全没有框');
  });

  testWidgets('浅色 + 白底：弹窗右上角 ✕ 的圆底有轮廓', (tester) async {
    await tester.pumpWidget(_host(const GlassDialog(
      title: '标题',
      showClose: true,
      content: SizedBox.shrink(),
      actions: [],
    )));
    await tester.pumpAndSettle();

    final Ink ink = tester.widget<Ink>(find
        .ancestor(
          of: find.byIcon(Icons.close_outlined),
          matching: find.byType(Ink),
        )
        .first);
    final BoxDecoration deco = ink.decoration! as BoxDecoration;

    expect(deco.border!.top.color, NavTokens.navBorder(false),
        reason: '✕ 圆底描边必须走 navBorder');
    expect(_contrastOnWhite(deco.border!.top.color),
        greaterThanOrEqualTo(1.15),
        reason: '白弹窗里 ✕ 的圆底整个消失，只剩一个叉');
  });

  test('深色档：navBorder 与 glassBorder 是同一个值 —— 换描边不动深色', () {
    // 深色下两者都是白 @0.16。这条把「深色逐像素不变」的承诺钉在定义上，
    // 免得哪天有人只改其中一边。
    expect(NavTokens.navBorder(true), AppTokens.glassBorder(true));
  });
}
