// app/test/christmas_scene_test.dart
//
// v0.14.31 重做的支持者专属「圣诞贺卡」（264dp 夜景卡，三档 frost / festive / playful）。
// 护栏：
//   1. 关档（palette == null）零节点；
//   2. 三档都是 264dp 高的深色卡：标题升 sectionTitle、右上「12·25」金胶囊、
//      卡内复用 `ChristmasSnow`（isDark + freezeWhenBlurDisabled）；
//   3. 窄窗 168dp / 288dp / 480dp 与 1.6 倍字号下不溢出、文字与日期胶囊全在卡内、
//      标题与副标不互相压；
//   4. `disableAnimations` 时暖窗直接到亮、落雪不建 Ticker（零瞬时回调）；
//      `TickerMode(enabled: false)` 同样零瞬时回调；正常档落雪会动。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/seasonal_tokens.dart';
import 'package:shiftassistantpro/core/theme/christmas_snow.dart';
import 'package:shiftassistantpro/core/widgets/seasonal_ornament_art.dart';
import 'package:shiftassistantpro/features/profile/christmas_scene.dart';
import 'package:shiftassistantpro/features/profile/christmas_scene_art.dart';

const Key _art = Key('christmas-scene-art');
const Key _snow = Key('christmas-scene-snow');

Future<void> _pumpScene(
  WidgetTester tester, {
  required ChristmasLook look,
  double width = 288,
  double textScale = 1.0,
  bool disableAnimations = true,
  bool tickerEnabled = true,
  bool plain = false,
}) async {
  AppTokens.christmasLook = look;
  final Widget scene = Center(
    child: SizedBox(
      width: width,
      child: const ChristmasScene(),
    ),
  );
  await tester.pumpWidget(MaterialApp(
    // MaterialApp 的 home 只在首帧装进路由；换档 / 换宽要整棵树重建。
    key: ValueKey<String>(
        '$look-$width-$textScale-$disableAnimations-$tickerEnabled-${L10n.locale}'),
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 640),
        disableAnimations: disableAnimations,
        textScaler: TextScaler.linear(textScale),
      ),
      child: TickerMode(enabled: tickerEnabled, child: scene),
    ),
  ));
  if (plain) {
    await tester.pump();
  } else {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Rect _textRect(WidgetTester tester, String text) {
  final RenderBox rb = tester.renderObject<RenderBox>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)));
  return MatrixUtils.transformRect(
      rb.getTransformTo(null), Offset.zero & rb.size);
}

void main() {
  setUp(() {
    L10n.locale = 'zh';
    AppTokens.christmasLook = ChristmasLook.off;
  });

  tearDown(() => AppTokens.christmasLook = ChristmasLook.off);

  testWidgets('关档：贺卡零节点（SizedBox.shrink）', (tester) async {
    await _pumpScene(tester, look: ChristmasLook.off, plain: true);
    expect(find.byType(ChristmasSnow), findsNothing);
    expect(find.text('圣诞快乐'), findsNothing);
  });

  testWidgets('三档都是 264dp 深色夜景卡：标题升 sectionTitle、12·25 金胶囊、卡内落雪复用 ChristmasSnow',
      (tester) async {
    for (final ChristmasLook look in const <ChristmasLook>[
      ChristmasLook.frost,
      ChristmasLook.festive,
      ChristmasLook.playful,
    ]) {
      final ChristmasPalette palette = christmasPaletteFor(look)!;
      final OrnamentColors orn = OrnamentColors(palette, isDark: true);
      await _pumpScene(tester, look: look);
      expect(tester.takeException(), isNull, reason: '$look 渲染不应抛异常');

      final Rect outer = tester.getRect(find.byType(ChristmasScene));
      expect(outer.size, const Size(288, christmasSceneHeight),
          reason: '$look 贺卡 288×264');
      expect(christmasSceneHeight, 264);

      // 画面 CustomPaint 铺满整张卡（卡有 1dp 描边，内层 = 外框内缩 1dp）。
      final Rect inner = outer.deflate(1);
      expect(tester.getRect(find.byKey(_art)), inner);

      // 标题升到 sectionTitle 一档，用卡片自己的奶油字色。
      final Text title = tester.widget<Text>(find.text('圣诞快乐'));
      expect(title.style?.fontSize, AppTokens.sectionTitle.fontSize);
      expect(title.style?.fontWeight, AppTokens.sectionTitle.fontWeight);
      expect(title.style?.color, palette.sceneText);

      // 副标与英文版都在。
      expect(find.text('愿这个冬天，班表都顺'), findsOneWidget);
      final Text date = tester.widget<Text>(find.text('12·25'));
      expect(date.style?.color, orn.goldHi,
          reason: '$look 日期胶囊字走这一档的金');

      // 卡内落雪：直接复用日历页的 ChristmasSnow（始终按深色卡底取雪色）。
      final ChristmasSnow snow =
          tester.widget<ChristmasSnow>(find.byKey(_snow));
      expect(snow.palette, palette);
      expect(snow.isDark, isTrue);
      expect(snow.freezeWhenBlurDisabled, isTrue);
      expect(tester.getRect(find.byKey(_snow)), inner);

      // 文字与日期胶囊都落在卡内、互不重叠。
      final Rect titleRect = _textRect(tester, '圣诞快乐');
      final Rect subRect = _textRect(tester, '愿这个冬天，班表都顺');
      final Rect dateRect = _textRect(tester, '12·25');
      for (final Rect r in <Rect>[titleRect, subRect, dateRect]) {
        expect(r.left, greaterThanOrEqualTo(inner.left - 0.01),
            reason: '$look 文字 $r 应完整落在卡 $inner 内');
        expect(r.right, lessThanOrEqualTo(inner.right + 0.01),
            reason: '$look 文字 $r 应完整落在卡 $inner 内');
        expect(r.top, greaterThanOrEqualTo(inner.top - 0.01),
            reason: '$look 文字 $r 应完整落在卡 $inner 内');
        expect(r.bottom, lessThanOrEqualTo(inner.bottom + 0.01),
            reason: '$look 文字 $r 应完整落在卡 $inner 内');
      }
      expect(titleRect.overlaps(subRect), isFalse,
          reason: '$look 标题不压副标（$titleRect vs $subRect）');
      expect(titleRect.overlaps(dateRect), isFalse);
      expect(titleRect.left, closeTo(inner.left + AppTokens.spaceXl, 0.01));
      expect(subRect.bottom, lessThanOrEqualTo(inner.bottom - AppTokens.spaceLg + 0.01));
    }
  });

  testWidgets('窄窗 168 / 288 / 480dp 与 1.6 倍字号：三档不溢出、文字不出卡', (tester) async {
    for (final ChristmasLook look in const <ChristmasLook>[
      ChristmasLook.frost,
      ChristmasLook.festive,
      ChristmasLook.playful,
    ]) {
      for (final double width in const <double>[168, 288, 480]) {
        for (final double scale in const <double>[1.0, 1.6]) {
          await _pumpScene(tester, look: look, width: width, textScale: scale);
          expect(tester.takeException(), isNull,
              reason: '$look @ ${width}dp × $scale 不应溢出');
          final Rect cardRect = tester.getRect(find.byType(ChristmasScene));
          expect(cardRect.height, 264);
          for (final String s in const <String>['圣诞快乐', '愿这个冬天，班表都顺', '12·25']) {
            final Rect r = _textRect(tester, s);
            expect(r.left, greaterThanOrEqualTo(cardRect.left - 0.01),
                reason: '$look $width×$scale "$s" 左出卡');
            expect(r.right, lessThanOrEqualTo(cardRect.right + 0.01),
                reason: '$look $width×$scale "$s" 右出卡');
            expect(r.top, greaterThanOrEqualTo(cardRect.top - 0.01),
                reason: '$look $width×$scale "$s" 上出卡');
            expect(r.bottom, lessThanOrEqualTo(cardRect.bottom + 0.01),
                reason: '$look $width×$scale "$s" 下出卡');
          }
          final Rect titleRect = _textRect(tester, '圣诞快乐');
          final Rect subRect = _textRect(tester, '愿这个冬天，班表都顺');
          expect(titleRect.overlaps(subRect), isFalse,
              reason: '$look $width×$scale 标题不压副标');
        }
      }
    }
  });

  testWidgets('英文档：Merry Christmas / May your winter shifts be kind', (tester) async {
    L10n.locale = 'en';
    await _pumpScene(tester, look: ChristmasLook.frost, width: 288);
    expect(find.text('Merry Christmas'), findsOneWidget);
    expect(find.text('May your winter shifts be kind'), findsOneWidget);
    expect(find.text('圣诞快乐'), findsNothing);
    final Rect cardRect = tester.getRect(find.byType(ChristmasScene));
    final Rect subRect = _textRect(tester, 'May your winter shifts be kind');
    expect(subRect.left, greaterThanOrEqualTo(cardRect.left));
    expect(subRect.bottom, lessThanOrEqualTo(cardRect.bottom - AppTokens.spaceLg + 0.01));
  });

  testWidgets('disableAnimations：暖窗直接到亮、落雪不建 Ticker（零瞬时回调）', (tester) async {
    await _pumpScene(
        tester, look: ChristmasLook.frost, disableAnimations: true);
    expect(tester.binding.transientCallbackCount, 0,
        reason: '移除动画时卡内不该有任何常驻帧回调');
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.binding.transientCallbackCount, 0);
    // 暖窗点亮控制器直接给终态（价值不在动画，在亮度）。
    final CustomPaint paint = tester.widget<CustomPaint>(find.byKey(_art));
    expect(paint.painter, isNotNull);
    expect(paint.painter!.shouldRepaint(paint.painter!), isFalse,
        reason: '静止后 painter 不应再要求重画');
  });

  testWidgets('TickerMode 关闭：落雪与暖窗都停表（零瞬时回调）', (tester) async {
    await _pumpScene(
      tester,
      look: ChristmasLook.playful,
      disableAnimations: false,
      tickerEnabled: false,
    );
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('正常档：落雪 Ticker 在跑、暖窗一次性点亮后仍只靠落雪驱动', (tester) async {
    await _pumpScene(
      tester,
      look: ChristmasLook.festive,
      disableAnimations: false,
    );
    expect(tester.binding.transientCallbackCount, greaterThan(0),
        reason: '正常档落雪在逐帧走');
    // 推进过整体点亮时长，画面不抛异常、仍在跑（落雪常驻）。
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(tester.binding.transientCallbackCount, greaterThan(0));
  });

  testWidgets('场景底图纯绘：三档在多种尺寸下绘制不抛异常', (tester) async {
    for (final ChristmasLook look in const <ChristmasLook>[
      ChristmasLook.frost,
      ChristmasLook.festive,
      ChristmasLook.playful,
    ]) {
      final ChristmasPalette palette = christmasPaletteFor(look)!;
      for (final Size size in const <Size>[
        Size(168, christmasSceneHeight),
        Size(288, christmasSceneHeight),
        Size(480, christmasSceneHeight),
      ]) {
        await tester.pumpWidget(MaterialApp(
          home: Center(
            child: CustomPaint(
              size: size,
              painter: _ProbePainter(palette, look),
            ),
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull,
            reason: '$look @ $size 底图绘制抛异常');
      }
    }
  });
}

class _ProbePainter extends CustomPainter {
  _ProbePainter(this.palette, this.look);
  final ChristmasPalette palette;
  final ChristmasLook look;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.bgDark);
    ChristmasSceneArt.paint(canvas, size, palette: palette, look: look);
  }

  @override
  bool shouldRepaint(covariant _ProbePainter old) =>
      old.palette != palette || old.look != look;
}
