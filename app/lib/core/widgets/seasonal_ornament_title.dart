// app/lib/core/widgets/seasonal_ornament_title.dart
//
// 页面标题右上角的圣诞小树（v0.14.32 重做；原「松枝 + 双铃 + 冬青 + 彩球」角簇
// 在 48×48 里塞了 9 类小件、双铃互相叠压，真机反馈「像圣诞树又不像、有点乱」）。
//
// 新造型：一棵单体小圣诞树 —— 金色短树干 + 树根雪堆 + 三层松枝（纵向松绿渐变、
// 每层左肩一道霜线雪边）+ 四颗红果 + 树脚小礼盒 + 顶端金星。中线 x=24 对称，
// 墨迹约 36×40.2dp，四周留白 4–6dp。颜色只从 OrnamentColors 派生。
//
// 几何护栏：墨迹全在 48×48 基准盒内、≥10 段墨迹、外接宽 >30（christmas_ornament_test）。
// 本文件不出现宿主挂件的类型名（白名单守门按标识符扫）。
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'seasonal_ornament_art.dart';

InkSink? _xformInk(InkSink? sink, double sx, double sy, double tx, double ty) {
  if (sink == null) return null;
  return (Rect r) {
    final double x1 = tx + sx * r.left;
    final double x2 = tx + sx * r.right;
    final double y1 = ty + sy * r.top;
    final double y2 = ty + sy * r.bottom;
    sink(Rect.fromLTRB(
        math.min(x1, x2), math.min(y1, y2), math.max(x1, x2), math.max(y1, y2)));
  };
}

/// 标题右上角的小圣诞树（48×48 基准盒，按 size 等比缩放）。墨迹全在基准盒内。
void paintTitleCluster(Canvas canvas, Size size, OrnamentColors c,
    {InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || h <= 0) return;
  const double base = 48.0;
  final double k = math.min(w / base, h / base);
  canvas.save();
  canvas.scale(k, k);
  final InkSink? bi = _xformInk(ink, k, k, 0, 0);

  // 1. 树干：金色短柱（先画，被雪堆与底层松枝压住上下两端）。
  final Rect trunk = const Rect.fromLTRB(22.0, 37.0, 26.0, 43.2);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
        trunk, Radius.circular(AppTokens.radiusHair * 0.6)),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[c.goldDeep, c.gold],
      ).createShader(trunk),
  );
  bi?.call(trunk);

  // 2. 树根雪堆（后影 + 前雪）。
  drawSnowDrift(canvas, const Offset(24.0, 41.8), 12.0, c, ink: bi);

  // 3. 三层松枝：自下而上 T3 → T2 → T1。
  drawPineTier(canvas, const Offset(24.0, 22.8), 18.0, 37.4, c,
      droop: 1.0, ink: bi);
  drawPineTier(canvas, const Offset(24.0, 17.2), 11.0, 28.8, c,
      droop: 1.0, ink: bi);
  drawPineTier(canvas, const Offset(24.0, 11.5), 5.4, 20.2, c,
      droop: 0.9, ink: bi);

  // 4. 四颗红果挂饰（先垫一圈浅霜晕，浅色下在松绿上也分得开）。
  for (final (Offset center, double r) in <(Offset, double)>[
    (const Offset(20.2, 26.2), 2.3),
    (const Offset(28.4, 26.8), 2.1),
    (const Offset(17.2, 34.0), 2.5),
    (const Offset(30.8, 34.8), 2.4),
  ]) {
    canvas.drawCircle(
        center, r + 0.7, fillPaint(c.frost.withValues(alpha: 0.55)));
    drawBerry(canvas, center, r, c, ink: bi);
  }

  // 5. 树脚小礼盒（左前，靠着雪堆）。
  drawGift(canvas, const Offset(14.6, 40.8), 5.4, c, ink: bi);

  // 6. 顶端金星。
  drawStar(canvas, const Offset(24.0, 8.2), 4.2, c, ink: bi);
  canvas.restore();
}
