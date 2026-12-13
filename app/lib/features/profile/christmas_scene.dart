// app/lib/features/profile/christmas_scene.dart
//
// 支持者专属页下半屏那张「圣诞卡」。三档外观各画一种：
//   frost   → 一张恒深的「霜窗」：午夜蓝、松林剪影、一扇暖窗、几条雪线
//   festive → 一棵线描圣诞树 + 暖光小灯
//   playful → 一颗玻璃雪球，里面一棵小树
//
// 全部用 `AppTokens.christmasPalette` 的颜色画，不写 `Color(0x…)` 字面量（D1）；
// 尺寸/圆角/字号只引用角色令牌。它不跑循环动画；唯一的动效是霜窗那扇暖窗
// 进场时**亮一次**（`AppTokens.durSceneLight`），之后完全静止，不占每帧预算。
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/design_tokens.dart';
import '../../core/l10n.dart';
import '../../core/glass/glass.dart';

class ChristmasScene extends StatefulWidget {
  const ChristmasScene({super.key});

  @override
  State<ChristmasScene> createState() => _ChristmasSceneState();
}

class _ChristmasSceneState extends State<ChristmasScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _light = AnimationController(
    vsync: this,
    duration: AppTokens.durSceneLight,
  );
  bool _lit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_lit) return;
    _lit = true;
    // 系统「移除动画」时不做过渡：直接给最终亮度。一次性的 720ms 也不该例外。
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      _light.value = 1;
    } else {
      _light.forward();
    }
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppTokens.christmasPalette;
    if (palette == null) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isFrost = AppTokens.christmasLook == ChristmasLook.frost;
    final rim = isDark ? palette.rimDark : palette.rimLight;
    final titleColor = isFrost ? palette.sceneText : rim;
    final subColor = isFrost
        ? palette.sceneText.withValues(alpha: 0.72)
        : AppTokens.inkMuted(context);

    final content = SizedBox(
      height: 208,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _light,
              builder: (context, _) => CustomPaint(
                painter: _ChristmasScenePainter(
                  palette: palette,
                  isDark: isDark,
                  look: AppTokens.christmasLook,
                  light: _light.value,
                ),
              ),
            ),
          ),
          // 日期放右上角，不挤进左下角那两行字（320dp + 最大字号会从顶部被裁）。
          Positioned(
            top: AppTokens.spaceLg,
            right: AppTokens.spaceLg,
            child: Text(
              '12·25',
              style: AppTokens.microText.copyWith(
                color: titleColor.withValues(alpha: 0.72),
              ),
            ),
          ),
          Positioned(
            left: AppTokens.spaceXl,
            bottom: AppTokens.spaceLg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  L10n.t('圣诞快乐', 'Merry Christmas'),
                  style: AppTokens.labelStrong.copyWith(color: titleColor),
                ),
                const SizedBox(height: AppTokens.gapHair),
                Text(
                  L10n.t('愿这个冬天，班表都顺', 'May your winter shifts be kind'),
                  style: AppTokens.microText.copyWith(color: subColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (isFrost) {
      // 霜窗卡**深浅模式都保持深色**：像一张嵌在页面里的照片，奶油字在任何
      // 主题下都可读；也避免浅色圣诞滑向奶油贴纸。
      return Container(
        height: 208,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTokens.radiusL),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color.lerp(palette.bgDark, Colors.black, 0.18)!,
              palette.blobDark,
            ],
          ),
          border: Border.all(
            color: palette.rimDark.withValues(alpha: 0.58),
            width: 1,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.20),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: content,
      );
    }

    return GlassTile(
      padding: EdgeInsets.zero,
      borderColor: rim,
      child: content,
    );
  }
}

class _ChristmasScenePainter extends CustomPainter {
  _ChristmasScenePainter({
    required this.palette,
    required this.isDark,
    required this.look,
    required this.light,
  });

  final ChristmasPalette palette;
  final bool isDark;
  final ChristmasLook look;

  /// 暖窗的亮度 0…1：进场时一次性升到 1，此后 painter 不再变。
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    final rim = isDark ? palette.rimDark : palette.rimLight;
    final accent = isDark ? palette.accentDark : palette.accentLight;
    final cx = size.width * 0.68;
    final cy = size.height * 0.48;

    // 背景一层很淡的极光：从强调色化开，给玻璃一点可透的结构。
    final wash = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          accent.withValues(alpha: isDark ? 0.20 : 0.12),
          accent.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(
        center: Offset(cx, cy),
        radius: size.width * 0.58,
      ));
    canvas.drawRect(Offset.zero & size, wash);

    switch (look) {
      case ChristmasLook.frost:
        _paintFrostWindow(canvas, size);
      case ChristmasLook.festive:
        _paintTree(canvas, Offset(cx, cy + 8), 1.0, rim, accent);
      case ChristmasLook.playful:
        _paintGlobe(canvas, Offset(cx, cy), 58, rim, accent);
      case ChristmasLook.off:
        break;
    }
  }

  /// 霜窗：三层松林剪影 + 一扇暖窗 + 一条雪线 + 几粒金尘。
  void _paintFrostWindow(Canvas canvas, Size size) {
    final pine = palette.blobDark;
    final gold = palette.blobAccentDark;
    final snow = palette.snowDark;

    // 地平线 / 雪线。
    final groundY = size.height * 0.80;
    final ground = Path()
      ..moveTo(0, groundY)
      ..quadraticBezierTo(size.width * 0.25, groundY - 7, size.width * 0.5,
          groundY + 2)
      ..quadraticBezierTo(size.width * 0.75, groundY + 9, size.width, groundY - 4);
    canvas.drawPath(
      ground,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = snow.withValues(alpha: 0.28),
    );

    // 三层松林：远、中、近，越近越黑越高。
    for (final layer in <({double y, double h, double alpha})>[
      (y: groundY + 4, h: 58, alpha: 0.55),
      (y: groundY + 10, h: 78, alpha: 0.75),
      (y: groundY + 18, h: 100, alpha: 0.95),
    ]) {
      final paint = Paint()..color = pine.withValues(alpha: layer.alpha);
      for (var i = 0; i < 5; i++) {
        final x = size.width * (0.08 + i * 0.21);
        final h = layer.h * (0.72 + (i % 3) * 0.14);
        final w = h * 0.32;
        final baseY = layer.y;
        for (var tier = 0; tier < 3; tier++) {
          final tierTop = baseY - h + tier * h * 0.24;
          final tierW = w * (0.55 + tier * 0.22);
          final path = Path()
            ..moveTo(x, tierTop)
            ..lineTo(x - tierW, tierTop + h * 0.42)
            ..lineTo(x + tierW, tierTop + h * 0.42)
            ..close();
          canvas.drawPath(path, paint);
        }
      }
    }

    // 唯一一扇亮着的窗：暖金 + 柔光 + 十字窗框。
    final window = Rect.fromCenter(
      center: Offset(size.width * 0.72, size.height * 0.56),
      width: 24,
      height: 18,
    );
    final windowRRect = RRect.fromRectAndRadius(
      window,
      const Radius.circular(AppTokens.radiusHair),
    );
    canvas.drawRRect(
      windowRRect.inflate(7 * light),
      Paint()
        ..color = gold.withValues(alpha: 0.26 * light)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawRRect(
      windowRRect,
      Paint()..color = gold.withValues(alpha: 0.92 * (0.45 + 0.55 * light)),
    );
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = palette.bgDark.withValues(alpha: 0.75);
    canvas.drawRRect(windowRRect, frame);
    canvas.drawLine(
      Offset(window.center.dx, window.top),
      Offset(window.center.dx, window.bottom),
      frame,
    );
    canvas.drawLine(
      Offset(window.left, window.center.dy),
      Offset(window.right, window.center.dy),
      frame,
    );

    // 几粒金尘，奖励凑近看的人。
    for (final p in <Offset>[
      Offset(size.width * 0.74, size.height * 0.38),
      Offset(size.width * 0.81, size.height * 0.47),
      Offset(size.width * 0.65, size.height * 0.44),
      Offset(size.width * 0.78, size.height * 0.31),
    ]) {
      canvas.drawCircle(
        p,
        1.5,
        Paint()
          ..color = gold.withValues(alpha: 0.52 * light)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.4),
      );
    }
  }

  void _paintTree(
    Canvas canvas,
    Offset center,
    double scale,
    Color rim,
    Color accent,
  ) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = rim;

    // 三层线描树冠。
    final tiers = <double>[30, 62, 94];
    final halfWidths = <double>[26, 36, 46];
    for (var i = 0; i < tiers.length; i++) {
      final top = center.dy - 62 * scale + tiers[i] * scale;
      final half = halfWidths[i] * scale;
      final path = Path()
        ..moveTo(center.dx, top)
        ..lineTo(center.dx - half, top + 42 * scale)
        ..lineTo(center.dx + half, top + 42 * scale)
        ..close();
      canvas.drawPath(path, line);
    }

    // 树干。
    final trunk = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..color = rim.withValues(alpha: 0.85);
    canvas.drawLine(
      Offset(center.dx, center.dy + 74 * scale),
      Offset(center.dx, center.dy + 92 * scale),
      trunk,
    );

    // 顶星。
    final star = _starPath(Offset(center.dx, center.dy - 70 * scale), 9 * scale);
    canvas.drawPath(
      star,
      Paint()..color = rim,
    );

    // 树上的小灯：位置手工排，疏密有致，不按网格。
    const lights = <Offset>[
      Offset(-0.10, -0.22),
      Offset(0.16, -0.06),
      Offset(-0.24, 0.08),
      Offset(0.05, 0.22),
      Offset(0.28, 0.34),
      Offset(-0.12, 0.44),
    ];
    for (var i = 0; i < lights.length; i++) {
      final p = Offset(
        center.dx + lights[i].dx * 120 * scale,
        center.dy + lights[i].dy * 120 * scale,
      );
      final c = i.isEven ? rim : accent;
      canvas.drawCircle(
        p,
        7 * scale,
        Paint()
          ..color = c.withValues(alpha: 0.22)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawCircle(p, 2.4 * scale, Paint()..color = c);
    }
  }

  void _paintGlobe(
    Canvas canvas,
    Offset center,
    double radius,
    Color rim,
    Color accent,
  ) {
    final glass = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = rim;
    canvas.drawCircle(center, radius, glass);
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            Colors.white.withValues(alpha: isDark ? 0.10 : 0.55),
            Colors.white.withValues(alpha: isDark ? 0.02 : 0.10),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    // 雪球里的小树（缩到 0.55 倍）。
    _paintTree(canvas, center + Offset(0, 8), 0.55, rim, accent);

    // 球内飘雪。
    for (var i = 0; i < 9; i++) {
      final a = i * 2.399963;
      final r = radius * (0.25 + (i % 4) * 0.16);
      final p = center + Offset(math.cos(a) * r, math.sin(a) * r);
      canvas.drawCircle(
        p,
        1.6,
        Paint()..color = Colors.white.withValues(alpha: 0.75),
      );
    }

    // 底座。
    final baseRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + radius + 9),
        width: radius * 1.5,
        height: 12,
      ),
      const Radius.circular(AppTokens.radiusS),
    );
    canvas.drawRRect(
      baseRect,
      Paint()..color = rim.withValues(alpha: 0.90),
    );
  }

  Path _starPath(Offset center, double radius) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? radius : radius * 0.42;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = center + Offset(math.cos(a), math.sin(a)) * r;
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  @override
  bool shouldRepaint(covariant _ChristmasScenePainter old) =>
      old.palette != palette ||
      old.isDark != isDark ||
      old.look != look ||
      old.light != light;
}
