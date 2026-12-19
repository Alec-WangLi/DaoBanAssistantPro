// app/lib/core/widgets/seasonal_ornament_art.dart
//
// 圣诞挂件的「颜料与笔触」（v0.14.30）。
//
// 从 `seasonal_ornament.dart` 拆出来的：整圈的挂件要把铃、松枝、冬青、莓果、
// 彩球、小星、礼盒、暖光点全都画上一遍，放在一个文件里会冲破 E14 的 800 行。
//
// 规矩：
//   · 颜色**只从 `ChristmasPalette` 派生**（`Color.lerp`），这个文件里不写色值
//     字面量 —— `design_tokens_test` 扫 `lib/core/widgets`，扫到 `Color(0x` 就红；
//   · 每个画法都把自己的外接矩形回报给可选的 [InkSink]（只有自检 / 用例会传），
//     几何护栏拿到的就是**真的绘制路径**，不是另抄一张表；
//   · 不用 `MaskFilter.blur` / `saveLayer`：暖光点与雪的高光靠径向渐变，已经够软，
//     静态挂件不需要滤镜。
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// 把一个刚画完的图形的外接矩形回报给墨迹收集器（逻辑坐标：挂件盒子本地）。
typedef InkSink = void Function(Rect bounds);

/// 挂件用色：从 [ChristmasPalette] + 明暗派生。
///
/// 做成显式字段（而不是一堆 getter）是为了 [ghost] —— 透镜色散的鬼影要把
/// **整套**颜色朝一个色相偏，getter 没法逐项覆盖。
class OrnamentColors {
  const OrnamentColors._({
    required this.isDark,
    required this.gold,
    required this.goldHi,
    required this.goldDeep,
    required this.berry,
    required this.berryHi,
    required this.berryDeep,
    required this.pine,
    required this.pineTip,
    required this.pineDeep,
    required this.leaf,
    required this.leafDeep,
    required this.frost,
    required this.snowShade,
    required this.snowHi,
    required this.bauble,
    required this.baubleHi,
    required this.baubleDeep,
  });

  factory OrnamentColors(ChristmasPalette palette, {required bool isDark}) {
    final Color gold = isDark ? palette.rimDark : palette.rimLight;
    final Color berry = isDark ? palette.berryDark : palette.berryLight;
    final Color pine = isDark ? palette.pineDark : palette.pineLight;
    // 浅色档的雪要「近白」：v0.14.31 之前用玻璃底色与主色混出 #AEC4CF 一类的
    // 灰蓝，比浅色胶囊底还暗，读成灰金属条（v0.14.32 真机反馈）。改成纯白雪与
    // 玻璃底色只混 30%，既近白又带一点页面色调；深色分支保持原值不变。
    final Color frost = isDark
        ? palette.snowDark
        : Color.lerp(palette.snowDark, palette.glassTintLight, 0.30)!;
    final Color leaf = isDark
        ? Color.lerp(pine, palette.accentDark, 0.22)!
        : Color.lerp(pine, palette.accentLight, 0.18)!;
    final Color bauble = isDark ? palette.accentDark : palette.accentLight;
    return OrnamentColors._(
      isDark: isDark,
      gold: gold,
      goldHi: Color.lerp(gold, frost, 0.45)!,
      goldDeep: Color.lerp(gold, palette.blobDark, 0.45)!,
      berry: berry,
      berryHi: Color.lerp(berry, frost, 0.55)!,
      berryDeep: Color.lerp(berry, palette.blobDark, 0.40)!,
      pine: pine,
      pineTip: Color.lerp(pine, frost, 0.22)!,
      pineDeep: Color.lerp(pine, palette.blobDark, 0.38)!,
      leaf: leaf,
      leafDeep: Color.lerp(leaf, palette.blobDark, 0.30)!,
      frost: frost,
      snowShade: Color.lerp(
          frost, isDark ? palette.accentDark : palette.accentLight, 0.38)!,
      snowHi: palette.snowDark,
      bauble: bauble,
      baubleHi: Color.lerp(bauble, frost, 0.45)!,
      baubleDeep: Color.lerp(bauble, palette.blobDark, 0.45)!,
    );
  }

  final bool isDark;
  final Color gold;
  final Color goldHi;
  final Color goldDeep;
  final Color berry;
  final Color berryHi;
  final Color berryDeep;
  final Color pine;
  final Color pineTip;
  final Color pineDeep;
  final Color leaf;
  final Color leafDeep;
  final Color frost;
  final Color snowShade;
  final Color snowHi;
  final Color bauble;
  final Color baubleHi;
  final Color baubleDeep;

  /// 色散鬼影用的整套配色：每个颜色朝 [tint] 偏 [amount]，透明度乘 [alphaScale]。
  OrnamentColors ghost(Color tint, double amount, double alphaScale) {
    Color f(Color c) => Color.lerp(c, tint, amount)!
        .withValues(alpha: (c.a * alphaScale).clamp(0.0, 1.0));
    return OrnamentColors._(
      isDark: isDark,
      gold: f(gold),
      goldHi: f(goldHi),
      goldDeep: f(goldDeep),
      berry: f(berry),
      berryHi: f(berryHi),
      berryDeep: f(berryDeep),
      pine: f(pine),
      pineTip: f(pineTip),
      pineDeep: f(pineDeep),
      leaf: f(leaf),
      leafDeep: f(leafDeep),
      frost: f(frost),
      snowShade: f(snowShade),
      snowHi: f(snowHi),
      bauble: f(bauble),
      baubleHi: f(baubleHi),
      baubleDeep: f(baubleDeep),
    );
  }
}

void _mark(InkSink? ink, Rect r) => ink?.call(r);

/// [Path.getBounds] 并把描边宽度算进去（保守地按圆头外扩半个笔宽）。
void _markPath(InkSink? ink, Path path, {double stroke = 0}) {
  if (ink == null) return;
  final Rect b = path.getBounds();
  ink(stroke > 0 ? b.inflate(stroke) : b);
}

void _markLine(InkSink? ink, Offset a, Offset b, double width) =>
    ink?.call(Rect.fromPoints(a, b).inflate(width / 2));

Paint fillPaint(Color color) => Paint()
  ..color = color
  ..isAntiAlias = true;

Paint strokePaint(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..isAntiAlias = true;

/// 二次贝塞尔在 [t] 处的点。
Offset quadPoint(Offset a, Offset c, Offset b, double t) {
  final double u = 1 - t;
  return a * (u * u) + c * (2 * u * t) + b * (t * t);
}

/// 二次贝塞尔的外接矩形（凸包 = 起点 / 控制点 / 终点的包围盒，保守且好算）。
Rect quadBounds(Offset a, Offset c, Offset b) {
  double minX = math.min(a.dx, math.min(c.dx, b.dx));
  double maxX = math.max(a.dx, math.max(c.dx, b.dx));
  double minY = math.min(a.dy, math.min(c.dy, b.dy));
  double maxY = math.max(a.dy, math.max(c.dy, b.dy));
  return Rect.fromLTRB(minX, minY, maxX, maxY);
}

// ── 小件 ─────────────────────────────────────────────────────────────────────

/// 五角金星：外圈金、内芯亮金。
void drawStar(Canvas canvas, Offset center, double r, OrnamentColors c,
    {InkSink? ink}) {
  final Path p = Path();
  for (var i = 0; i < 10; i++) {
    final double rad = i.isEven ? r : r * 0.44;
    final double a = -math.pi / 2 + i * math.pi / 5;
    final Offset pt = center + Offset(math.cos(a), math.sin(a)) * rad;
    if (i == 0) {
      p.moveTo(pt.dx, pt.dy);
    } else {
      p.lineTo(pt.dx, pt.dy);
    }
  }
  p.close();
  canvas.drawPath(p, fillPaint(c.gold));
  canvas.drawCircle(center, r * 0.30, fillPaint(c.goldHi));
  _mark(ink, Rect.fromCircle(center: center, radius: r));
}

/// 一粒莓果：深底 + 体色 + 左上高光。
void drawBerry(Canvas canvas, Offset center, double r, OrnamentColors c,
    {InkSink? ink}) {
  canvas.drawCircle(center, r, fillPaint(c.berryDeep));
  canvas.drawCircle(center + Offset(-r * 0.08, -r * 0.10), r * 0.88,
      fillPaint(c.berry));
  canvas.drawCircle(center + Offset(-r * 0.32, -r * 0.34), r * 0.30,
      fillPaint(c.berryHi));
  _mark(ink, Rect.fromCircle(center: center, radius: r));
}

/// 金铃：[w] × [h]，[center] 是钟身中心。顶上挂环、底缘暗线、铃舌、左上霜高光。
void drawBell(Canvas canvas, Offset center, double w, double h,
    OrnamentColors c, {InkSink? ink}) {
  final double cx = center.dx;
  final double cy = center.dy;
  // 挂环。
  canvas.drawCircle(Offset(cx, cy - h * 0.46), w * 0.11,
      strokePaint(c.goldDeep, math.max(0.9, w * 0.09)));
  // 钟身：上收下放，底缘外翻。
  final Path body = Path()
    ..moveTo(cx - w * 0.46, cy + h * 0.28)
    ..quadraticBezierTo(cx - w * 0.30, cy + h * 0.20, cx - w * 0.28, cy + h * 0.04)
    ..quadraticBezierTo(cx - w * 0.26, cy - h * 0.22, cx - w * 0.14, cy - h * 0.32)
    ..quadraticBezierTo(cx, cy - h * 0.42, cx + w * 0.14, cy - h * 0.32)
    ..quadraticBezierTo(cx + w * 0.26, cy - h * 0.22, cx + w * 0.28, cy + h * 0.04)
    ..quadraticBezierTo(cx + w * 0.30, cy + h * 0.20, cx + w * 0.46, cy + h * 0.28)
    ..quadraticBezierTo(cx, cy + h * 0.36, cx - w * 0.46, cy + h * 0.28)
    ..close();
  final Rect br = Rect.fromCenter(center: center, width: w, height: h);
  canvas.drawPath(
    body,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[c.goldHi, c.gold, c.goldDeep],
        stops: const <double>[0.0, 0.45, 1.0],
      ).createShader(br),
  );
  // 底缘暗线。
  final Path lip = Path()
    ..moveTo(cx - w * 0.42, cy + h * 0.27)
    ..quadraticBezierTo(cx, cy + h * 0.34, cx + w * 0.42, cy + h * 0.27);
  canvas.drawPath(lip, strokePaint(c.goldDeep.withValues(alpha: 0.85), math.max(0.8, w * 0.08)));
  // 铃舌。
  canvas.drawCircle(Offset(cx, cy + h * 0.40), w * 0.13, fillPaint(c.goldDeep));
  // 左上霜高光。
  canvas.drawCircle(Offset(cx - w * 0.12, cy - h * 0.14), w * 0.10,
      fillPaint(c.frost.withValues(alpha: 0.62)));
  _mark(ink, Rect.fromCenter(center: center, width: w * 1.04, height: h * 1.08));
}

/// 玻璃彩球：金盖 + 挂环 + 径向渐变球体 + 霜高光；直径 [d]，[center] 是球心。
void drawBauble(Canvas canvas, Offset center, double d, OrnamentColors c,
    {InkSink? ink}) {
  final double cx = center.dx;
  final double cy = center.dy;
  final double r = d / 2;
  // 挂环。
  canvas.drawCircle(Offset(cx, cy - r - d * 0.24), d * 0.07,
      strokePaint(c.gold, math.max(0.8, d * 0.06)));
  // 球体。
  final Rect ball = Rect.fromCircle(center: center, radius: r);
  canvas.drawCircle(
    center,
    r,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.32, -0.35),
        radius: 1.05,
        colors: <Color>[c.baubleHi, c.bauble, c.baubleDeep],
        stops: const <double>[0.0, 0.48, 1.0],
      ).createShader(ball),
  );
  // 霜高光。
  canvas.drawOval(
    Rect.fromCenter(
        center: center + Offset(-r * 0.34, -r * 0.38),
        width: r * 0.52,
        height: r * 0.34),
    fillPaint(c.frost.withValues(alpha: 0.58 * c.frost.a)),
  );
  // 金盖。
  final Rect cap = Rect.fromCenter(
      center: Offset(cx, cy - r - d * 0.04), width: d * 0.34, height: d * 0.18);
  canvas.drawRRect(
    RRect.fromRectAndRadius(cap, Radius.circular(d * 0.07)),
    fillPaint(c.gold),
  );
  canvas.drawLine(
    Offset(cx - d * 0.10, cap.center.dy - d * 0.02),
    Offset(cx + d * 0.02, cap.center.dy - d * 0.02),
    strokePaint(c.goldHi, math.max(0.7, d * 0.05)),
  );
  _mark(
    ink,
    Rect.fromLTRB(
        cx - r * 1.02, cy - r - d * 0.34, cx + r * 1.02, cy + r * 1.02),
  );
}

/// 小礼盒：红盒 + 亮红盖 + 金色十字丝带 + 蝴蝶结；[s] 是盒宽，[center] 是盒心偏下。
void drawGift(Canvas canvas, Offset center, double s, OrnamentColors c,
    {InkSink? ink}) {
  final double cx = center.dx;
  final double cy = center.dy;
  final double w = s;
  final double h = s * 0.82;
  final double top = cy - s * 0.34;
  final Rect box = Rect.fromLTWH(cx - w / 2, top, w, h);
  canvas.drawRRect(
    RRect.fromRectAndRadius(box, Radius.circular(s * 0.10)),
    fillPaint(c.berry),
  );
  final Rect lid = Rect.fromLTWH(cx - w * 0.56, top - h * 0.16, w * 1.12, h * 0.32);
  canvas.drawRRect(
    RRect.fromRectAndRadius(lid, Radius.circular(s * 0.09)),
    fillPaint(c.berryHi),
  );
  // 竖向丝带（贯穿盖与盒）+ 盖下的横向丝带。
  canvas.drawRect(
    Rect.fromLTWH(cx - w * 0.09, lid.top, w * 0.18, box.bottom - lid.top),
    fillPaint(c.gold),
  );
  canvas.drawRect(
    Rect.fromLTWH(box.left + w * 0.06, top + h * 0.34, w * 0.88, h * 0.15),
    fillPaint(c.goldHi),
  );
  // 蝴蝶结：两片环 + 结。
  final double y0 = lid.top - s * 0.02;
  final Path loops = Path()
    ..moveTo(cx, y0)
    ..cubicTo(cx - s * 0.42, lid.top - s * 0.34, cx - s * 0.48, y0, cx, y0)
    ..moveTo(cx, y0)
    ..cubicTo(cx + s * 0.42, lid.top - s * 0.34, cx + s * 0.48, y0, cx, y0)
    ..close();
  canvas.drawPath(loops, fillPaint(c.goldHi));
  canvas.drawPath(loops, strokePaint(c.goldDeep, math.max(0.8, s * 0.05)));
  canvas.drawCircle(Offset(cx, y0 - s * 0.02), s * 0.10, fillPaint(c.gold));
  _mark(
    ink,
    Rect.fromLTRB(
        cx - w * 0.57, lid.top - s * 0.32, cx + w * 0.57, box.bottom),
  );
}

/// 一片冬青叶：底在 [base]、尖在 [tip]、两侧各鼓出 [bulge]，带一条淡叶脉。
void drawHollyLeaf(Canvas canvas, Offset base, Offset tip, double bulge,
    OrnamentColors c, {bool dark = false, InkSink? ink}) {
  final Offset d = tip - base;
  final double len = d.distance;
  if (len <= 0) return;
  final Offset n = Offset(-d.dy, d.dx) / len;
  final Offset mid = Offset.lerp(base, tip, 0.46)!;
  final Offset a = mid + n * bulge;
  final Offset b = mid - n * bulge;
  final Path p = Path()
    ..moveTo(base.dx, base.dy)
    ..cubicTo(a.dx, a.dy, tip.dx + n.dx * bulge * 0.35,
        tip.dy + n.dy * bulge * 0.35, tip.dx, tip.dy)
    ..cubicTo(tip.dx - n.dx * bulge * 0.35, tip.dy - n.dy * bulge * 0.35,
        b.dx, b.dy, base.dx, base.dy)
    ..close();
  canvas.drawPath(p, fillPaint(dark ? c.leafDeep : c.leaf));
  // 叶脉。
  final Offset v0 = Offset.lerp(base, tip, 0.08)!;
  final Offset v1 = Offset.lerp(base, tip, 0.84)!;
  final double veinW = math.max(0.7, bulge * 0.16);
  canvas.drawLine(v0, v1, strokePaint(c.frost.withValues(alpha: 0.42), veinW));
  _mark(ink, p.getBounds());
}

/// 一根松枝：从 [start] 到 [end]（可带弧度 [curvature] = 拱高 ÷ 枝长），
/// 两侧交错长针；[needleLen] 是针长。
void drawPineBough(
  Canvas canvas,
  Offset start,
  Offset end,
  OrnamentColors c, {
  double needleLen = 7.0,
  double needleWidth = 1.15,
  int pairs = 7,
  double stemWidth = 1.3,
  double curvature = 0.0,
  InkSink? ink,
}) {
  final Offset d = end - start;
  final double len = d.distance;
  if (len <= 0) return;
  final Offset nrm = Offset(-d.dy, d.dx) / len;
  final Offset ctrl = Offset.lerp(start, end, 0.5)! + nrm * (len * curvature);
  final Path stem = Path()
    ..moveTo(start.dx, start.dy)
    ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);
  canvas.drawPath(stem, strokePaint(c.pineDeep, stemWidth));
  _markPath(ink, stem, stroke: stemWidth / 2);
  for (var i = 1; i <= pairs; i++) {
    final double t = i / (pairs + 0.5);
    final Offset base = quadPoint(start, ctrl, end, t);
    final Offset ahead = quadPoint(start, ctrl, end, math.min(1.0, t + 0.02));
    final Offset dir = ahead - base;
    final double ang = math.atan2(dir.dy, dir.dx);
    final double scale = 1.0 - 0.32 * t;
    for (final double side in const <double>[-1, 1]) {
      final double na = ang + side * (0.86 - 0.10 * (i % 2));
      final double nl = needleLen * scale * (side > 0 ? 1.0 : 0.88);
      final Offset tip = base + Offset(math.cos(na), math.sin(na)) * nl;
      canvas.drawLine(
        base,
        tip,
        strokePaint(i.isEven ? c.pine : c.pineTip, needleWidth),
      );
      _markLine(ink, base, tip, needleWidth);
    }
  }
}

/// 静态暖光点：径向渐变光晕 + 霜白芯（[r] 是光晕半径）。
void drawWarmDot(Canvas canvas, Offset center, double r, OrnamentColors c,
    {InkSink? ink}) {
  canvas.drawCircle(
    center,
    r,
    Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          c.goldHi.withValues(alpha: 0.95 * c.goldHi.a),
          c.gold.withValues(alpha: 0.55 * c.gold.a),
          c.gold.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.38, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: r)),
  );
  canvas.drawCircle(
      center,
      r * 0.26,
      fillPaint(c.frost.withValues(alpha: 0.85 * c.frost.a)));
  _mark(ink, Rect.fromCircle(center: center, radius: r));
}

/// 雪檐：从 [left] 到 [right]、顶边平在 [top]、底缘是起伏雪舌的一条。
///
/// 雪舌沿底边（[base]）向下滴 0..[dripMax]，再垫一层偏移的 [OrnamentColors.snowShade]
/// 阴影让雪「坐」在玻璃沿上。[endTaper] > 0 时两端雪舌按到最近一端的距离渐薄
/// （约 4dp 起收、到 [endTaper] 处恢复满高），雪檐不再以齐头断面收尾（v0.14.32）。
Path snowEavePath({
  required double left,
  required double right,
  required double top,
  required double base,
  required int segs,
  double dripMin = 3.0,
  double dripMax = 6.0,
  double phase = 0.0,
  double endTaper = 0.0,
}) {
  final Path p = Path()
    ..moveTo(left, top)
    ..lineTo(right, top)
    ..lineTo(right, base);
  final double seg = (right - left) / segs;
  for (var i = 0; i < segs; i++) {
    final double x1 = right - seg * (i + 1);
    final double xm = x1 + seg / 2;
    double drip = dripMin +
        (dripMax - dripMin) * (0.5 + 0.5 * math.sin(i * 2.17 + phase));
    if (endTaper > 0) {
      final double d = math.min(xm - left, right - xm);
      final double taper = 0.35 + 0.65 * ((d - 4) / endTaper).clamp(0.0, 1.0);
      drip *= taper;
    }
    final double endY = base + 0.9 * math.sin(i * 1.31 + phase);
    // 二次曲线中点 = (起点 + 2×控制点 + 终点) ÷ 4 ⇒ 控制点 = 2×峰 − 底。
    p.quadraticBezierTo(xm, base + 2 * drip - endY, x1, endY);
  }
  p
    ..lineTo(left, top)
    ..close();
  return p;
}

/// 画一条雪檐（含底影），并回报墨迹。[main] / [shade] 是雪体色与底影色。
///
/// [topColor] 给值时雪体改用竖向渐变（[topColor] → [main] → main 与 shade 的
/// 混色），雪脊有高光、下沿有体积，不再是一块平涂白板（v0.14.32）。[endTaper]
/// 透传给 [snowEavePath]。
void drawSnowEave(
  Canvas canvas, {
  required Color main,
  required Color shade,
  required double left,
  required double right,
  required double top,
  required double base,
  required int segs,
  double dripMin = 3.0,
  double dripMax = 6.0,
  double phase = 0.0,
  double endTaper = 0.0,
  Color? topColor,
  InkSink? ink,
}) {
  final Path body = snowEavePath(
    left: left,
    right: right,
    top: top,
    base: base,
    segs: segs,
    dripMin: dripMin,
    dripMax: dripMax,
    phase: phase,
    endTaper: endTaper,
  );
  final Path back = body.shift(const Offset(0, 1.1));
  canvas.drawPath(back, fillPaint(shade));
  if (topColor == null) {
    canvas.drawPath(body, fillPaint(main));
  } else {
    canvas.drawPath(
      body,
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            topColor,
            main,
            Color.lerp(main, shade, 0.35)!,
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ).createShader(body.getBounds()),
    );
  }
  if (ink != null) {
    ink(body.getBounds().expandToInclude(back.getBounds()));
  }
}

// ── 圣诞树原语（v0.14.32 标题角树；过场舞台复用） ──────────────────────────

/// 一层松枝（圣诞树用）：顶点 [apex]、底边半宽 [halfW]、底边 [baseY]，底中下垂
/// [droop]。填松绿纵向渐变 + 左上斜肩一道霜线（裁在本层路径里）。回报本层外框
/// 与霜线外框（两段墨迹）。
void drawPineTier(
  Canvas canvas,
  Offset apex,
  double halfW,
  double baseY,
  OrnamentColors c, {
  double droop = 1.0,
  InkSink? ink,
}) {
  final double cx = apex.dx;
  final double top = apex.dy;
  final double h = baseY - top;
  final Path p = Path()
    ..moveTo(cx, top)
    ..quadraticBezierTo(cx + 0.44 * halfW, top + 0.58 * h, cx + halfW, baseY)
    ..quadraticBezierTo(cx, baseY + 2 * droop, cx - halfW, baseY)
    ..quadraticBezierTo(cx - 0.44 * halfW, top + 0.58 * h, cx, top)
    ..close();
  final Rect bounds = p.getBounds();
  canvas.drawPath(
    p,
    Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[c.pineTip, c.pine],
        stops: const <double>[0.0, 0.62],
      ).createShader(bounds),
  );
  canvas.drawPath(p, strokePaint(c.pineDeep.withValues(alpha: 0.50), 0.8));
  ink?.call(bounds);

  // 左上斜边霜线：沿左侧二次曲线的 t=0.18..0.58 一小段，裁在本层内。
  final Offset cl = Offset(cx - 0.44 * halfW, top + 0.58 * h);
  final Offset b0 = Offset(cx - halfW, baseY);
  final Offset a = quadPoint(apex, cl, b0, 0.18);
  final Offset b = quadPoint(apex, cl, b0, 0.58);
  canvas.save();
  canvas.clipPath(p);
  canvas.drawLine(a, b, strokePaint(c.frost.withValues(alpha: 0.95), 1.6));
  canvas.restore();
  ink?.call(Rect.fromPoints(a, b).inflate(0.8).intersect(bounds));
}

/// 树根雪堆：[center] 是雪堆中心、[halfW] 是半宽；后影椭圆 + 前雪椭圆，
/// 回报合并外框。
void drawSnowDrift(Canvas canvas, Offset center, double halfW, OrnamentColors c,
    {InkSink? ink}) {
  final Rect back =
      Rect.fromLTRB(center.dx - halfW, center.dy + 0.4, center.dx + halfW, center.dy + 2.4);
  final Rect front = Rect.fromLTRB(
      center.dx - halfW + 0.4, center.dy, center.dx + halfW - 0.4, center.dy + 2.0);
  canvas.drawOval(back, fillPaint(c.snowShade.withValues(alpha: 0.55)));
  canvas.drawOval(front, fillPaint(c.frost.withValues(alpha: 0.96)));
  ink?.call(back.expandToInclude(front));
}
