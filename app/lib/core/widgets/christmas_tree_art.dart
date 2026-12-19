// app/lib/core/widgets/christmas_tree_art.dart
//
// 圣诞场景共用的画法原语（v0.14.32 从 `features/profile/christmas_scene_art.dart`
// 抽出，数值一字未改）：大圣诞树 `paintHeroTree`、小松树剪影 `paintMiniPine`、
// 戴圣诞帽的雪人 `paintSnowman`。支持者页三档贺卡与「打开圣诞外观」的过场舞台
// 共用同一套笔触。
//
// 规矩：颜色只从 OrnamentColors 派生；不用 `MaskFilter.blur` / `saveLayer`。
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'seasonal_ornament_art.dart';
import 'seasonal_ornament_frames.dart' show paintSantaHat;

/// 一棵挂满彩球 / 暖灯 / 金丝带（[goldRibbon]，[berryBaubles] 为真时奇数号彩球用
/// 圣诞红）的大圣诞树。[base] 是树底（埋进雪里一点），[height] 是树高（含星）。
void paintHeroTree(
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
        fillPaint(c.snowShade.withValues(alpha: 0.38 * c.frost.a)));
    canvas.drawPath(cap, fillPaint(c.frost.withValues(alpha: 0.92 * c.frost.a)));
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
          swag, strokePaint(c.gold.withValues(alpha: 0.92 * c.frost.a), 1.7));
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
          c.goldHi.withValues(alpha: 0.42 * c.frost.a),
          c.gold.withValues(alpha: 0.16 * c.frost.a),
          c.gold.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: starC, radius: starR * 3.4)),
  );
  drawStar(canvas, starC, starR, c);
}

/// 小松树剪影：三层三角，带可选雪帽。
void paintMiniPine(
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
          cap, fillPaint(c.frost.withValues(alpha: snowAlpha * c.frost.a)));
    }
  }
}

/// 戴圣诞帽的雪人（高约 118、宽约 68，[base] 是脚底中心）。
void paintSnowman(Canvas canvas, Offset base, OrnamentColors c) {
  final double fa = c.frost.a;
  canvas.drawOval(
    Rect.fromCenter(center: base + const Offset(2, 1), width: 60, height: 10),
    fillPaint(c.snowShade.withValues(alpha: 0.38 * fa)),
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
    fillPaint(c.snowHi.withValues(alpha: 0.72 * fa)),
  );
}
