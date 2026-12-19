// app/lib/features/profile/christmas_scene_art.dart
//
// 支持者专属页那张「圣诞快乐」贺卡的画面（v0.14.31 重做，全部走 `CustomPaint`）。
//
// 三档外观各画一张 264dp 高的夜景贺卡（深色底，奶油字在深浅主题下都可读）：
//   frost   → 午夜蓝雪夜：极光、星、三层松林剪影、亮窗小木屋、两盏路灯、
//             挂彩球/暖灯/金丝带的圣诞树、树下礼盒、落雪；
//   festive → 松绿金调：暖金背光、戴圣诞帽的雪人（莓红围巾）、金丝带圣诞树、礼盒；
//   playful → 莓酒红：一只大玻璃雪球（球里长着圣诞树、球内飘雪）、大糖果拐杖、
//             礼盒、落雪。
//
// 规矩：
//   · 颜色只从 `ChristmasPalette` + `OrnamentColors` 派生，不写色值字面量；
//   · 复用 `seasonal_ornament_art.dart` 的挂件原语（星、彩球、礼盒、暖光点、松枝）
//     和 `seasonal_ornament_frames.dart` 的圣诞帽画法 —— 贺卡与挂件是同一套笔触；
//   · 不用 `MaskFilter.blur` / `saveLayer`：暖光靠径向渐变，静态帧便宜；
//   · 落雪由 `ChristmasScene` 叠加 `ChristmasSnow`，本文件只画静态底。
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/design_tokens.dart';
import '../../core/widgets/seasonal_ornament_art.dart';
import '../../core/widgets/seasonal_ornament_frames.dart' show paintSantaHat;

/// 圣诞贺卡高度（支持者页）。三档与 `ChristmasScene` 共用这一个数。
const double christmasSceneHeight = 264;

/// 贺卡场景的静态底图。`light` 0..1 只影响暖窗 / 路灯 / 雪球的亮度（一次性点亮）。
class ChristmasSceneArt {
  const ChristmasSceneArt._();

  static void paint(
    Canvas canvas,
    Size size, {
    required ChristmasPalette palette,
    required ChristmasLook look,
    double light = 1.0,
  }) {
    if (size.width <= 0 || size.height <= 0) return;
    final OrnamentColors c = OrnamentColors(palette, isDark: true);
    final double w = size.width;
    final double h = size.height;
    final double gy = h * 0.74;

    _paintSky(canvas, size, c, look);
    _paintHorizon(canvas, size, gy, c, palette);

    switch (look) {
      case ChristmasLook.festive:
        _paintFestive(canvas, size, gy, c, palette, light);
      case ChristmasLook.playful:
        _paintPlayful(canvas, size, gy, c, palette, light);
      case ChristmasLook.frost:
      case ChristmasLook.off:
        _paintFrost(canvas, size, gy, c, palette, light);
    }

    // 左下角压一层暗角，保证奶油字压在雪地 / 礼盒上也够对比。
    final Rect scrimRect = Rect.fromLTWH(0, h * 0.58, w, h * 0.42);
    canvas.drawRect(
      scrimRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: <Color>[
            palette.bgDark.withValues(alpha: 0.68),
            palette.bgDark.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.58],
        ).createShader(scrimRect),
    );
  }

  // ── 天空：极光 + 星 ─────────────────────────────────────────────────────────

  static void _paintSky(
    Canvas canvas,
    Size size,
    OrnamentColors c,
    ChristmasLook look,
  ) {
    final double w = size.width;
    final double h = size.height;
    final Color aurora = switch (look) {
      ChristmasLook.festive => c.gold,
      ChristmasLook.playful => c.berryHi,
      _ => c.bauble,
    };
    for (var i = 0; i < 3; i++) {
      final double y = h * (0.11 + i * 0.085);
      final Path ribbon = Path()
        ..moveTo(-w * 0.1, y + h * 0.05)
        ..quadraticBezierTo(w * 0.26, y - h * 0.10, w * 0.52, y + h * 0.02)
        ..quadraticBezierTo(w * 0.82, y + h * 0.13, w * 1.08, y - h * 0.06);
      canvas.drawPath(
        ribbon,
        strokePaint(aurora.withValues(alpha: 0.10 - i * 0.02), 24.0 - i * 4),
      );
      canvas.drawPath(
        ribbon,
        strokePaint(aurora.withValues(alpha: 0.17 - i * 0.03), 6.0 - i),
      );
    }

    // 星：位置手工排，避开树顶星那一带；大的画成十字星芒。
    const List<(double, double, double)> stars = <(double, double, double)>[
      (0.05, 0.15, 0.9),
      (0.12, 0.32, 2.0),
      (0.19, 0.10, 0.8),
      (0.25, 0.24, 1.0),
      (0.33, 0.13, 2.2),
      (0.40, 0.29, 0.8),
      (0.46, 0.09, 1.0),
      (0.53, 0.20, 2.0),
      (0.60, 0.11, 0.8),
      (0.78, 0.08, 1.0),
      (0.84, 0.19, 2.1),
      (0.91, 0.10, 0.9),
      (0.96, 0.26, 1.0),
      (0.16, 0.42, 0.8),
      (0.72, 0.30, 0.8),
    ];
    for (final (double fx, double fy, double r) in stars) {
      final Offset p = Offset(w * fx, h * fy);
      if (r >= 1.8) {
        _sparkle(canvas, p, r, c.frost.withValues(alpha: 0.80));
      } else {
        canvas.drawCircle(p, r, fillPaint(c.frost.withValues(alpha: 0.55)));
      }
    }
  }

  static void _sparkle(Canvas canvas, Offset p, double r, Color color) {
    final Paint stroke = strokePaint(color, 1.0);
    canvas.drawLine(p - Offset(r * 1.8, 0), p + Offset(r * 1.8, 0), stroke);
    canvas.drawLine(p - Offset(0, r * 1.8), p + Offset(0, r * 1.8), stroke);
    canvas.drawCircle(p, r * 0.62, fillPaint(color));
  }

  // ── 远景：山丘剪影 + 远松林 + 雪地 ─────────────────────────────────────────

  static void _paintHorizon(
    Canvas canvas,
    Size size,
    double gy,
    OrnamentColors c,
    ChristmasPalette palette,
  ) {
    final double w = size.width;
    final double h = size.height;
    final Color far = Color.lerp(c.pineDeep, palette.bgDark, 0.44)!;

    final Path hill = Path()
      ..moveTo(0, gy)
      ..quadraticBezierTo(w * 0.24, gy - 22, w * 0.50, gy - 7)
      ..quadraticBezierTo(w * 0.78, gy + 9, w, gy - 13)
      ..lineTo(w, gy + 34)
      ..lineTo(0, gy + 34)
      ..close();
    canvas.drawPath(hill, fillPaint(far));

    const List<(double, double)> trees = <(double, double)>[
      (0.03, 0.92),
      (0.10, 1.16),
      (0.165, 0.80),
      (0.235, 1.02),
      (0.43, 0.74),
      (0.52, 0.96),
      (0.86, 0.86),
      (0.925, 1.10),
      (0.985, 0.82),
    ];
    for (final (double fx, double k) in trees) {
      _miniPine(canvas, Offset(w * fx, gy + 2), 46 * k, far, c,
          snowAlpha: 0.30);
    }

    // 夜雪：比纯白暗一档的冷蓝灰，奶油字压在上面才清楚。
    final Color snowBody = Color.lerp(palette.snowDark, palette.bgDark, 0.62)!;
    final Color snowFar = Color.lerp(palette.snowDark, palette.bgDark, 0.48)!;
    final Color snowHi = palette.snowDark;

    final Path ground = Path()
      ..moveTo(0, gy + 4)
      ..quadraticBezierTo(w * 0.22, gy - 6, w * 0.44, gy + 2)
      ..quadraticBezierTo(w * 0.68, gy + 10, w, gy - 2)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(ground, fillPaint(snowBody));

    final Path ridge = Path()
      ..moveTo(0, gy + 4)
      ..quadraticBezierTo(w * 0.22, gy - 6, w * 0.44, gy + 2)
      ..quadraticBezierTo(w * 0.68, gy + 10, w, gy - 2);
    canvas.drawPath(
        ridge, strokePaint(snowHi.withValues(alpha: 0.50), 1.4));

    final Path drift = Path()
      ..moveTo(0, gy + 28)
      ..quadraticBezierTo(w * 0.30, gy + 16, w * 0.58, gy + 26)
      ..quadraticBezierTo(w * 0.82, gy + 33, w, gy + 21)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(drift, fillPaint(Color.lerp(snowBody, snowFar, 0.55)!));
    final Path driftTop = Path()
      ..moveTo(0, gy + 28)
      ..quadraticBezierTo(w * 0.30, gy + 16, w * 0.58, gy + 26)
      ..quadraticBezierTo(w * 0.82, gy + 33, w, gy + 21);
    canvas.drawPath(
        driftTop, strokePaint(snowHi.withValues(alpha: 0.22), 1.2));
  }

  /// 小松树剪影：三层三角，带可选雪帽。
  static void _miniPine(
    Canvas canvas,
    Offset base,
    double h,
    Color body,
    OrnamentColors c, {
    double snowAlpha = 0.0,
  }) {
    final Paint bodyPaint = fillPaint(body);
    for (var i = 0; i < 3; i++) {
      final double top = base.dy - h + i * h * 0.24;
      final double halfW = (0.17 + i * 0.07) * h;
      final double bottom = top + h * 0.44;
      final Path p = Path()
        ..moveTo(base.dx, top)
        ..quadraticBezierTo(
            base.dx - halfW * 0.55, top + h * 0.24, base.dx - halfW, bottom)
        ..lineTo(base.dx + halfW, bottom)
        ..quadraticBezierTo(
            base.dx + halfW * 0.55, top + h * 0.24, base.dx, top)
        ..close();
      canvas.drawPath(p, bodyPaint);
      if (snowAlpha > 0) {
        final Path cap = Path()
          ..moveTo(base.dx, top)
          ..quadraticBezierTo(base.dx - halfW * 0.55, top + h * 0.24,
              base.dx - halfW, bottom)
          ..quadraticBezierTo(base.dx - halfW * 0.25, bottom - h * 0.09,
              base.dx + halfW * 0.22, bottom - h * 0.10)
          ..quadraticBezierTo(
              base.dx + halfW * 0.62, top + h * 0.16, base.dx, top)
          ..close();
        canvas.drawPath(
            cap, fillPaint(c.frost.withValues(alpha: snowAlpha)));
      }
    }
  }

  // ── 主角：圣诞树 ───────────────────────────────────────────────────────────

  /// 一棵挂满彩球 / 暖灯 / 金丝带（[goldRibbon]）的大圣诞树。
  /// [base] 是树底（埋进雪里一点），[height] 是树高（含星）。[berryBaubles]
  /// 为真时奇数号彩球用圣诞红（`c.ghost(c.berry, …)` 把整套彩球色朝莓红偏）。
  static void _heroTree(
    Canvas canvas,
    Offset base,
    double height,
    OrnamentColors c, {
    required bool goldRibbon,
    required bool berryBaubles,
    double starR = 9.5,
  }) {
    final double cx = base.dx;
    final double top = base.dy - height;
    final OrnamentColors berryC =
        c.ghost(c.berry, berryBaubles ? 0.78 : 0.0, 1.0);

    // 树干（先画，被最下层树冠压住上端）。
    final Rect trunk = Rect.fromCenter(
      center: Offset(cx, base.dy - height * 0.03),
      width: height * 0.10,
      height: height * 0.13,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(trunk, const Radius.circular(AppTokens.radiusHair)),
      fillPaint(c.pineDeep),
    );

    // 五层树冠：上窄下宽，每层左上受光（pineTip → pine → pineDeep）。
    for (var i = 0; i < 5; i++) {
      final double tierTop = top + height * (0.04 + i * 0.172);
      final double tierH = height * (0.34 - i * 0.03);
      final double half = height * (0.14 + i * 0.072);
      final double bottom = math.min(base.dy, tierTop + tierH);
      final double dy = bottom - tierTop;
      final Path tier = Path()
        ..moveTo(cx, tierTop)
        ..quadraticBezierTo(cx - half * 0.62, tierTop + dy * 0.55, cx - half, bottom)
        ..quadraticBezierTo(cx, bottom + height * 0.035, cx + half, bottom)
        ..quadraticBezierTo(cx + half * 0.62, tierTop + dy * 0.55, cx, tierTop)
        ..close();
      canvas.drawPath(
        tier,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[c.pineTip, c.pine, c.pineDeep],
            stops: const <double>[0.0, 0.46, 1.0],
          ).createShader(Rect.fromLTRB(cx - half, tierTop, cx + half, bottom)),
      );

      // 雪帽：每层上半截，下缘带一点垂坠；先垫偏移暗影再盖雪。
      final double capBottom = tierTop + dy * 0.46;
      final double capHalf = half * 0.48;
      final Path cap = Path()
        ..moveTo(cx, tierTop)
        ..quadraticBezierTo(
            cx - half * 0.30, tierTop + dy * 0.30, cx - capHalf, capBottom)
        ..quadraticBezierTo(cx - capHalf * 0.35, capBottom + 4.5, cx, capBottom + 2.2)
        ..quadraticBezierTo(cx + capHalf * 0.45, capBottom + 5.5, cx + capHalf, capBottom)
        ..quadraticBezierTo(
            cx + half * 0.30, tierTop + dy * 0.30, cx, tierTop)
        ..close();
      canvas.drawPath(cap.shift(const Offset(0, 1.8)),
          fillPaint(c.snowShade.withValues(alpha: 0.38)));
      canvas.drawPath(cap, fillPaint(c.frost.withValues(alpha: 0.92)));
    }

    // 金丝带：两道弧形垂花 + 金珠。
    if (goldRibbon) {
      for (final double f in const <double>[0.34, 0.57]) {
        final double y = top + height * f;
        final double half = height * (0.13 + (f - 0.34) * 0.48);
        final Offset a = Offset(cx - half, y);
        final Offset ctrl = Offset(cx, y + height * 0.13);
        final Offset b = Offset(cx + half, y + height * 0.02);
        final Path swag = Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, b.dx, b.dy);
        canvas.drawPath(
            swag, strokePaint(c.gold.withValues(alpha: 0.92), 1.7));
        for (var k = 1; k <= 4; k++) {
          final Offset p = quadPoint(a, ctrl, b, k / 5);
          canvas.drawCircle(
              p + const Offset(0, 1.4), 1.7, fillPaint(c.goldHi));
        }
      }
    }

    // 彩球：大小错落，不按网格。偶数号走强调色，奇数号走莓红。
    const List<(double, double, double)> baubles =
        <(double, double, double)>[
      (-0.20, 0.42, 9.0),
      (0.17, 0.37, 8.0),
      (-0.27, 0.60, 10.5),
      (0.24, 0.56, 8.8),
      (0.02, 0.67, 10.0),
      (-0.12, 0.81, 9.5),
      (0.20, 0.81, 9.0),
      (-0.31, 0.79, 8.0),
      (0.31, 0.74, 8.0),
    ];
    for (var i = 0; i < baubles.length; i++) {
      final (double fx, double fy, double d) = baubles[i];
      final Offset p = Offset(cx + fx * height, top + fy * height);
      drawBauble(canvas, p, d, i.isEven ? c : berryC);
    }

    // 暖灯串。
    const List<(double, double)> lights = <(double, double)>[
      (-0.08, 0.30),
      (0.11, 0.455),
      (-0.21, 0.52),
      (0.22, 0.68),
      (-0.04, 0.61),
      (0.09, 0.86),
      (-0.20, 0.84),
    ];
    for (final (double fx, double fy) in lights) {
      drawWarmDot(canvas, Offset(cx + fx * height, top + fy * height), 6.5, c);
    }

    // 顶星：一圈柔光 + 五角金星。
    final Offset starC = Offset(cx, top - 2);
    canvas.drawCircle(
      starC,
      starR * 3.4,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            c.goldHi.withValues(alpha: 0.42),
            c.gold.withValues(alpha: 0.16),
            c.gold.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.45, 1.0],
        ).createShader(Rect.fromCircle(center: starC, radius: starR * 3.4)),
    );
    drawStar(canvas, starC, starR, c);
  }

  // ── A · frost：小木屋 + 路灯 + 圣诞树 ──────────────────────────────────────

  static void _paintFrost(
    Canvas canvas,
    Size size,
    double gy,
    OrnamentColors c,
    ChristmasPalette palette,
    double light,
  ) {
    final double w = size.width;
    _lamppost(canvas, Offset(w * 0.075, gy + 4), 58, c, light, flip: false);
    _lamppost(canvas, Offset(w * 0.955, gy + 4), 52, c, light, flip: true);
    _cabin(canvas, Offset(w * 0.30, gy + 3), c, palette, light);
    _heroTree(canvas, Offset(w * 0.68, gy + 7), 152, c,
        goldRibbon: true, berryBaubles: true);
    final Offset treeBase = Offset(w * 0.68, gy + 7);
    drawGift(canvas, treeBase + const Offset(-34, 4), 16, c);
    drawGift(canvas, treeBase + const Offset(28, 5), 19, c.ghost(c.pine, 0.55, 1.0));
    drawGift(canvas, treeBase + const Offset(2, 10), 13, c.ghost(c.berry, 0.4, 1.0));
  }

  static void _cabin(
    Canvas canvas,
    Offset base,
    OrnamentColors c,
    ChristmasPalette palette,
    double light,
  ) {
    const double w = 58.0;
    const double wallH = 34.0;
    final double left = base.dx - w / 2;
    final double top = base.dy - wallH;
    final Rect wall = Rect.fromLTWH(left, top, w, wallH);
    canvas.drawRRect(
      RRect.fromRectAndRadius(wall, const Radius.circular(AppTokens.radiusHair)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[c.pine, c.pineDeep],
        ).createShader(wall),
    );
    // 屋顶（松木深色）上覆厚雪。
    final Path roof = Path()
      ..moveTo(base.dx, top - 25)
      ..lineTo(left - 8, top + 3)
      ..lineTo(left + w + 8, top + 3)
      ..close();
    canvas.drawPath(roof, fillPaint(c.pineDeep));
    final Path snowRoof = Path()
      ..moveTo(base.dx, top - 27)
      ..quadraticBezierTo(base.dx - w * 0.22, top - 12, left - 9, top + 2)
      ..quadraticBezierTo(left + w * 0.18, top - 2, base.dx - w * 0.12, top - 5)
      ..quadraticBezierTo(base.dx + w * 0.20, top - 2, left + w + 9, top + 2)
      ..quadraticBezierTo(base.dx + w * 0.22, top - 12, base.dx, top - 27)
      ..close();
    canvas.drawPath(snowRoof.shift(const Offset(0, 1.8)),
        fillPaint(c.snowShade.withValues(alpha: 0.30)));
    canvas.drawPath(snowRoof, fillPaint(c.frost.withValues(alpha: 0.95)));

    // 烟囱：莓红砖 + 雪帽 + 三缕烟。
    final Rect chimney = Rect.fromLTWH(base.dx + w * 0.22, top - 30, 8, 17);
    canvas.drawRect(
        chimney, fillPaint(Color.lerp(c.berry, palette.bgDark, 0.35)!));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(chimney.left - 2, chimney.top - 3, chimney.width + 4, 5),
          const Radius.circular(AppTokens.radiusHair)),
      fillPaint(c.frost),
    );
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(chimney.center.dx + 3 + i * 4.2, chimney.top - 8 - i * 6.5),
        2.4 + i * 0.9,
        fillPaint(c.frost.withValues(alpha: 0.30 - i * 0.07)),
      );
    }

    // 门（莓红）与亮窗（暖金，一次性点亮）。
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(base.dx - w * 0.30, base.dy - 20, 11, 20),
          const Radius.circular(AppTokens.radiusHair)),
      fillPaint(Color.lerp(c.berry, palette.bgDark, 0.30)!),
    );
    final Rect win = Rect.fromCenter(
      center: Offset(base.dx + w * 0.10, base.dy - wallH * 0.50),
      width: 18,
      height: 15,
    );
    final double glowA = 0.45 + 0.55 * light;
    canvas.drawCircle(
      win.center,
      40,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            c.goldHi.withValues(alpha: 0.55 * glowA),
            c.gold.withValues(alpha: 0.26 * glowA),
            c.gold.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.40, 1.0],
        ).createShader(Rect.fromCircle(center: win.center, radius: 40)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(win, const Radius.circular(AppTokens.radiusHair)),
      fillPaint(Color.lerp(c.gold, c.goldHi, 0.30 + 0.35 * light)!),
    );
    final Paint frame =
        strokePaint(Color.lerp(c.berryDeep, palette.bgDark, 0.40)!, 1.3);
    canvas.drawLine(Offset(win.center.dx, win.top), Offset(win.center.dx, win.bottom), frame);
    canvas.drawLine(Offset(win.left, win.center.dy), Offset(win.right, win.center.dy), frame);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(win.left - 3, win.bottom, win.width + 6, 3.4),
          const Radius.circular(AppTokens.radiusHair)),
      fillPaint(c.frost.withValues(alpha: 0.90)),
    );
  }

  static void _lamppost(
    Canvas canvas,
    Offset base,
    double height,
    OrnamentColors c,
    double light, {
    required bool flip,
  }) {
    final double dir = flip ? -1 : 1;
    final double topY = base.dy - height;
    canvas.drawLine(base, Offset(base.dx, topY), strokePaint(c.goldDeep, 2.2));
    final Path arm = Path()
      ..moveTo(base.dx, topY)
      ..quadraticBezierTo(base.dx, topY - 11, base.dx + 10 * dir, topY - 11);
    canvas.drawPath(arm, strokePaint(c.goldDeep, 2.0));
    final Offset lantern = Offset(base.dx + 11 * dir, topY - 4);
    final double glowA = 0.45 + 0.55 * light;
    canvas.drawCircle(
      lantern,
      30,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            c.goldHi.withValues(alpha: 0.60 * glowA),
            c.gold.withValues(alpha: 0.24 * glowA),
            c.gold.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.40, 1.0],
        ).createShader(Rect.fromCircle(center: lantern, radius: 30)),
    );
    final Rect body = Rect.fromCenter(center: lantern, width: 9, height: 12);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(AppTokens.radiusHair)),
      fillPaint(Color.lerp(c.gold, c.goldHi, 0.35 + 0.30 * light)!),
    );
    final Path cap = Path()
      ..moveTo(lantern.dx, body.top - 6)
      ..lineTo(body.right + 2.5, body.top + 1)
      ..lineTo(body.left - 2.5, body.top + 1)
      ..close();
    canvas.drawPath(cap, fillPaint(c.frost.withValues(alpha: 0.95)));
    canvas.drawOval(
      Rect.fromCenter(center: base + const Offset(0, 1.5), width: 15, height: 5),
      fillPaint(c.frost.withValues(alpha: 0.40)),
    );
  }

  // ── B · festive：戴圣诞帽的雪人 + 金丝带圣诞树 ─────────────────────────────

  static void _paintFestive(
    Canvas canvas,
    Size size,
    double gy,
    OrnamentColors c,
    ChristmasPalette palette,
    double light,
  ) {
    final double w = size.width;
    // 树后一圈暖金光。
    final Offset halo = Offset(w * 0.68, gy - 86);
    final Rect haloRect = Rect.fromCircle(center: halo, radius: 136);
    canvas.drawRect(
      haloRect,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            c.gold.withValues(alpha: 0.24 * light),
            c.gold.withValues(alpha: 0.0),
          ],
        ).createShader(haloRect),
    );
    _lamppost(canvas, Offset(w * 0.075, gy + 4), 56, c, light, flip: false);
    _snowman(canvas, Offset(w * 0.27, gy + 4), c, palette);
    _heroTree(canvas, Offset(w * 0.68, gy + 7), 152, c,
        goldRibbon: true, berryBaubles: true);
    final Offset treeBase = Offset(w * 0.68, gy + 7);
    drawGift(canvas, treeBase + const Offset(-34, 4), 16, c);
    drawGift(canvas, treeBase + const Offset(28, 5), 19, c);
    drawGift(canvas, treeBase + const Offset(2, 10), 13, c.ghost(c.pine, 0.55, 1.0));

    // 雪人脚边一堆小礼盒（左）。
    final Offset snowBase = Offset(w * 0.27, gy + 4);
    drawGift(canvas, snowBase + const Offset(-40, 8), 14, c.ghost(c.pine, 0.55, 1.0));
    drawGift(canvas, snowBase + const Offset(34, 8), 12, c);
  }

  static void _snowman(
    Canvas canvas,
    Offset base,
    OrnamentColors c,
    ChristmasPalette palette,
  ) {
    canvas.drawOval(
      Rect.fromCenter(center: base + const Offset(2, 1), width: 60, height: 10),
      fillPaint(c.snowShade.withValues(alpha: 0.38)),
    );
    void ball(Offset ctr, double r) {
      canvas.drawCircle(
        ctr,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.40),
            colors: <Color>[c.snowHi, c.frost, c.snowShade],
            stops: const <double>[0.0, 0.62, 1.0],
          ).createShader(Rect.fromCircle(center: ctr, radius: r)),
      );
    }

    final Offset b = Offset(base.dx, base.dy - 21);
    final Offset m = Offset(base.dx, base.dy - 53);
    final Offset hd = Offset(base.dx, base.dy - 78);
    ball(b, 24);
    ball(m, 17);
    ball(hd, 12.5);

    // 纽扣。
    for (final double dy in const <double>[-7, -1, 5]) {
      canvas.drawCircle(b + Offset(0, dy), 1.9, fillPaint(c.pineDeep));
    }
    // 莓红围巾 + 垂尾。
    final Path scarf = Path()
      ..moveTo(hd.dx - 13, hd.dy + 10)
      ..quadraticBezierTo(m.dx, m.dy - 19, hd.dx + 13, hd.dy + 10)
      ..lineTo(hd.dx + 13, hd.dy + 17)
      ..quadraticBezierTo(m.dx, m.dy - 10, hd.dx - 13, hd.dy + 17)
      ..close();
    canvas.drawPath(scarf, fillPaint(c.berry));
    final Path tail = Path()
      ..moveTo(hd.dx + 8, hd.dy + 14)
      ..quadraticBezierTo(hd.dx + 17, hd.dy + 22, hd.dx + 12, hd.dy + 33)
      ..lineTo(hd.dx + 5, hd.dy + 31)
      ..quadraticBezierTo(hd.dx + 8, hd.dy + 22, hd.dx + 2, hd.dy + 16)
      ..close();
    canvas.drawPath(tail, fillPaint(c.berryDeep));

    // 眼、胡萝卜鼻（金）、笑。
    canvas.drawCircle(hd + const Offset(-4.2, -2.5), 1.5, fillPaint(c.pineDeep));
    canvas.drawCircle(hd + const Offset(4.2, -2.5), 1.5, fillPaint(c.pineDeep));
    final Path nose = Path()
      ..moveTo(hd.dx, hd.dy + 0.4)
      ..lineTo(hd.dx + 8.6, hd.dy + 2.0)
      ..lineTo(hd.dx, hd.dy + 4.2)
      ..close();
    canvas.drawPath(nose, fillPaint(c.gold));
    final Path smile = Path()
      ..moveTo(hd.dx - 3.6, hd.dy + 6.4)
      ..quadraticBezierTo(hd.dx, hd.dy + 9.6, hd.dx + 3.6, hd.dy + 6.4);
    canvas.drawPath(smile, strokePaint(c.pineDeep, 1.1));

    // 松枝手臂。
    final Paint twig = strokePaint(c.pineDeep, 2.0);
    canvas.drawLine(m + const Offset(-16, -4), m + const Offset(-34, -17), twig);
    canvas.drawLine(
        m + const Offset(-25, -11), m + const Offset(-29, -21), strokePaint(c.pineDeep, 1.6));
    canvas.drawLine(m + const Offset(16, -4), m + const Offset(34, -17), twig);
    canvas.drawLine(
        m + const Offset(25, -11), m + const Offset(29, -21), strokePaint(c.pineDeep, 1.6));

    // 圣诞帽：复用挂件那顶（44×36 基准），缩到 0.82 斜戴在头顶。
    const double s = 0.82;
    canvas.save();
    canvas.translate(hd.dx - 22 * s + 1.4, hd.dy - 16 - 28 * s);
    canvas.scale(s, s);
    paintSantaHat(canvas, const Size(44, 36), c);
    canvas.restore();

    // 肩头一点落雪。
    canvas.drawOval(
      Rect.fromCenter(center: m + const Offset(-8, -14), width: 9, height: 3.4),
      fillPaint(palette.snowDark.withValues(alpha: 0.72)),
    );
  }

  // ── C · playful：玻璃雪球 + 糖果拐杖 ───────────────────────────────────────

  static void _paintPlayful(
    Canvas canvas,
    Size size,
    double gy,
    OrnamentColors c,
    ChristmasPalette palette,
    double light,
  ) {
    final double w = size.width;
    final double r = math.min(w * 0.28, 72.0);
    final Offset gc = Offset(w * 0.70, gy - r * 0.62 - 10);
    // 球后莓红光晕。
    final Rect haloRect = Rect.fromCircle(center: gc, radius: r + 56);
    canvas.drawRect(
      haloRect,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            c.berry.withValues(alpha: 0.30 * light),
            c.berry.withValues(alpha: 0.0),
          ],
        ).createShader(haloRect),
    );
    _candyCane(canvas, Offset(w * 0.19, gy + 6), 96, c);
    _snowGlobe(canvas, gc, r, c, palette, light);

    // 球座两侧的礼盒与雪堆：两只小礼盒收在糖果拐杖脚边（不压左下文案）。
    drawGift(canvas, Offset(w * 0.125, gy + 9), 17, c);
    drawGift(canvas, Offset(w * 0.235, gy + 7), 12, c.ghost(c.gold, 0.35, 1.0));
    drawGift(canvas, Offset(w * 0.94, gy + 10), 15, c.ghost(c.pine, 0.55, 1.0));
  }

  static void _candyCane(
    Canvas canvas,
    Offset base,
    double height,
    OrnamentColors c,
  ) {
    final double topY = base.dy - height;
    final Path path = Path()
      ..moveTo(base.dx, base.dy)
      ..lineTo(base.dx, topY + 20);
    // 顶部半圆钩：从左侧点顺时针绕过顶到右侧（半径用 radiusM=16）。
    const double hookR = 16.0;
    path.arcToPoint(
      Offset(base.dx + hookR * 2, topY + 20),
      radius: const Radius.circular(AppTokens.radiusM),
      clockwise: true,
    );
    canvas.drawPath(path, strokePaint(c.berry, 8.6));
    // 霜白斜纹：直段一排斜线 + 弯钩沿弧的短段。
    final Paint stripe = strokePaint(c.snowHi.withValues(alpha: 0.92), 3.0);
    for (double y = base.dy - 8; y > topY + 24; y -= 11) {
      canvas.drawLine(
          Offset(base.dx - 4.0, y + 2.4), Offset(base.dx + 4.0, y - 2.4), stripe);
    }
    final double ccx = base.dx + hookR;
    final double ccy = topY + 20;
    for (double a = math.pi + 0.42; a < math.pi * 2 - 0.36; a += 0.52) {
      final Offset p0 = Offset(ccx + math.cos(a) * hookR, ccy + math.sin(a) * hookR);
      final Offset p1 =
          Offset(ccx + math.cos(a + 0.16) * hookR, ccy + math.sin(a + 0.16) * hookR);
      canvas.drawLine(p0, p1, stripe);
    }
    // 糖拐杖的柔光边（莓红提亮）。
    canvas.drawPath(
        path, strokePaint(c.berryHi.withValues(alpha: 0.42), 1.6));
  }

  static void _snowGlobe(
    Canvas canvas,
    Offset center,
    double r,
    OrnamentColors c,
    ChristmasPalette palette,
    double light,
  ) {
    // 底座：金渐变圆角座 + 暗线 + 托环。
    final Rect baseRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + r + 4),
      width: r * 1.62,
      height: 24,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(baseRect, const Radius.circular(AppTokens.radiusS)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[c.goldHi, c.gold, c.goldDeep],
          stops: const <double>[0.0, 0.42, 1.0],
        ).createShader(baseRect),
    );
    canvas.drawLine(
      Offset(baseRect.left + 10, baseRect.center.dy + 3),
      Offset(baseRect.right - 10, baseRect.center.dy + 3),
      strokePaint(c.goldDeep.withValues(alpha: 0.65), 1.6),
    );

    // 球体内部（裁剪）。
    final Rect sphere = Rect.fromCircle(center: center, radius: r);
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: r - 1.2)));
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.28, -0.34),
          colors: <Color>[
            Color.lerp(c.bauble, c.frost, 0.30)!,
            c.baubleDeep,
            Color.lerp(c.baubleDeep, palette.bgDark, 0.55)!,
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ).createShader(sphere),
    );
    // 球内雪地。
    final double gsy = center.dy + r * 0.50;
    final Path ground = Path()
      ..moveTo(center.dx - r, gsy + 2)
      ..quadraticBezierTo(
          center.dx - r * 0.30, gsy - 10, center.dx + r * 0.25, gsy - 2)
      ..quadraticBezierTo(
          center.dx + r * 0.62, gsy + 4, center.dx + r, gsy - 4)
      ..lineTo(center.dx + r, center.dy + r)
      ..lineTo(center.dx - r, center.dy + r)
      ..close();
    canvas.drawPath(
      ground, fillPaint(Color.lerp(palette.snowDark, palette.bgDark, 0.34)!));
    // 球内圣诞树。
    _heroTree(canvas, Offset(center.dx, gsy + 1), r * 1.34, c,
        goldRibbon: true, berryBaubles: true, starR: 6.6);
    // 球内飘雪（静态点）。
    for (var i = 0; i < 12; i++) {
      final double a = i * 2.399963;
      final double rr = r * (0.20 + (i % 4) * 0.15);
      final Offset p = center + Offset(math.cos(a) * rr, math.sin(a) * rr);
      if ((p - center).distance < r - 5) {
        canvas.drawCircle(
            p, 1.2 + (i % 3) * 0.5, fillPaint(palette.snowDark.withValues(alpha: 0.72)));
      }
    }
    // 球面左上高光弧。
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r - 10),
      math.pi * 1.06,
      math.pi * 0.40,
      false,
      strokePaint(c.snowHi.withValues(alpha: 0.48), 3.4),
    );
    canvas.restore();

    // 玻璃球描边：霜白内线 + 金外线 + 一点高光。
    canvas.drawCircle(
        center, r - 1, strokePaint(c.frost.withValues(alpha: 0.88), 2.0));
    canvas.drawCircle(
        center, r, strokePaint(c.gold.withValues(alpha: 0.60), 1.1));
    canvas.drawCircle(
      center + Offset(-r * 0.50, -r * 0.36),
      3.0,
      fillPaint(c.snowHi.withValues(alpha: 0.78)),
    );
    // 球与底座之间的金托环。
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(center.dx, center.dy + r + 1.0),
            width: r * 0.94,
            height: 8),
        const Radius.circular(AppTokens.radiusHair),
      ),
      fillPaint(c.goldDeep),
    );
    canvas.drawLine(
      Offset(center.dx - r * 0.36, center.dy + r + 1.0),
      Offset(center.dx + r * 0.36, center.dy + r + 1.0),
      strokePaint(c.goldHi.withValues(alpha: 0.72), 1.4),
    );
  }
}
