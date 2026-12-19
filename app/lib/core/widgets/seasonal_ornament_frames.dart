// app/lib/core/widgets/seasonal_ornament_frames.dart
//
// 圣诞挂件的六套「框边」画法（v0.14.30）—— 饱满档：整圈花环式的松枝 / 雪檐 /
// 金铃 / 冬青红果 / 彩球 / 星 / 礼盒，按宿主分六种盒子：
//
//   · `paintDialogTrim`  弹窗整圈（盒子 = 面板整矩形；内容矩形 = (20,20,W-20,H-16)）
//   · `paintSheetTrim`   底部弹层整圈（盒子 = 面板整矩形；内容矩形 = 四周各 20）
//   · `paintMonthTrim`   日历年月胶囊（盒子 = 胶囊 + 上方 overhang）
//   · `paintSnowCap`     底栏胶囊上沿的雪帽（盒子 = width × 10/8）
//   · `paintNavCluster`  底栏两端帽簇（盒子 = 26×34，右端镜像）
//
// **墨迹不变量**：前两种只把墨画在「内边距环」里 —— 环 = 面板圆角矩形减去内容矩形。
// 题字、✕、按钮、把手全在内容矩形里，所以挂件无论字号 / 语言 / 宽度都结构性地压不到
// 它们；而且墨迹全在面板矩形内，点挂件命中的是面板而不是遮罩（不会误关弹窗）。
// 每个画法把自己的外接矩形回报给 [InkSink]（真的绘制路径，不是另抄一张表），
// 几何用例拿它跟标题 / 关闭钮 / 按钮 / 把手 / 图标文字求交。
//
// 本文件不出现「SeasonalOrnament」这个标识符（白名单守门按它扫）。
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'seasonal_ornament_art.dart';

/// 竖直翻转画布（从底边往上画雪檐）时，把本地坐标的墨迹矩形翻回盒子坐标。
InkSink? _flipYInk(InkSink? ink, double boxHeight) {
  if (ink == null) return null;
  return (Rect r) => ink(Rect.fromLTRB(
      r.left, boxHeight - r.bottom, r.right, boxHeight - r.top));
}

/// 弹窗整圈：顶边松枝雪檐 + 双上角（冬青 / 领结 / 大铃 / 星 / 暖光点）+ 底边雪线
/// + 左下角小礼盒。面板宽 < 240 时降为精简版（短枝、单侧小铃、无星无礼盒）。
void paintDialogTrim(Canvas canvas, Size size, OrnamentColors c,
    {InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || h <= 0) return;
  final bool compact = w < 240;
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(
      Offset.zero & size, const Radius.circular(AppTokens.radiusXL)));

  // 1. 顶边雪檐：平顶，底缘垂到 y≈9.5（环厚 20）。
  drawSnowEave(
    canvas,
    main: c.frost.withValues(alpha: 0.94),
    shade: c.snowShade.withValues(alpha: 0.45),
    left: 0,
    right: w,
    top: 0,
    base: 3.3,
    segs: (w / 26).round().clamp(5, 16),
    dripMin: 2.6,
    dripMax: 5.2,
    phase: 0.6,
    ink: ink,
  );

  // 2. 底边雪线：从底边往上鼓（翻转画布借用同一套雪舌）。
  canvas.save();
  canvas.translate(0, h);
  canvas.scale(1, -1);
  drawSnowEave(
    canvas,
    main: c.frost.withValues(alpha: 0.90),
    shade: c.snowShade.withValues(alpha: 0.40),
    left: 0,
    right: w,
    top: 0,
    base: 1.6,
    segs: (w / 30).round().clamp(5, 14),
    dripMin: 1.6,
    dripMax: 3.8,
    phase: 2.1,
    ink: _flipYInk(ink, h),
  );
  canvas.restore();

  // 3. 松枝：雪檐下面一条水平松枝，左右各一段（y≈14，针尖不越过 y=20）。
  final double boughL = compact ? 46.0 : math.min(w * 0.34, 112.0);
  final int pairs = (boughL / 9).round().clamp(3, 10);
  drawPineBough(canvas, const Offset(15, 14.2), Offset(boughL, 14.2), c,
      needleLen: 6.2, pairs: pairs, curvature: 0.0, ink: ink);
  drawPineBough(canvas, Offset(w - 15, 14.2), Offset(w - boughL, 14.2), c,
      needleLen: 6.2, pairs: pairs, curvature: 0.0, ink: ink);

  // 4. 顶中央小星 + 两粒暖光点（都在顶带里）。
  if (!compact) {
    drawStar(canvas, Offset(w / 2, 9.6), 5.4, c, ink: ink);
  }
  drawWarmDot(canvas, Offset(w / 2 - 24, 11.0), 3.4, c, ink: ink);
  drawWarmDot(canvas, Offset(w / 2 + 24, 11.0), 3.4, c, ink: ink);

  // 5. 左上角冬青 + 红果（全部在 y<20 的顶带；往右挪开圆角裁切，叶子放大一档）。
  drawHollyLeaf(canvas, const Offset(13, 14.6), const Offset(34, 7.0), 3.8, c,
      ink: ink);
  drawHollyLeaf(canvas, const Offset(17.5, 15.0), const Offset(15.6, 4.2), 3.5,
      c,
      dark: true, ink: ink);
  drawBerry(canvas, const Offset(13.0, 16.6), 3.0, c, ink: ink);
  drawBerry(canvas, const Offset(19.4, 17.2), 2.6, c, ink: ink);

  // 6. 右上角冬青 + 小铃（顶带）+ 大铃（垂进右侧条）。
  drawHollyLeaf(canvas, Offset(w - 40, 14.2), Offset(w - 18, 6.2), 3.6, c,
      dark: true, ink: ink);
  drawHollyLeaf(canvas, Offset(w - 35, 13.6), Offset(w - 26, 3.8), 3.3, c,
      ink: ink);
  drawBerry(canvas, Offset(w - 43, 16.0), 3.0, c, ink: ink);
  drawBerry(canvas, Offset(w - 37.5, 17.2), 2.6, c, ink: ink);
  if (!compact) {
    drawBell(canvas, Offset(w - 29, 12.8), 10.0, 12.6, c, ink: ink);
  }
  canvas.drawLine(Offset(w - 11.2, 17.2), Offset(w - 11.2, 19.4),
      strokePaint(c.gold, 1.1));
  drawBell(canvas, Offset(w - 11.2, 26.6), 12.4, 15.6, c, ink: ink);

  // 6b. 两侧条的垂挂：右条大铃下面再吊一颗彩球；左条一根竖直松枝 + 小彩球
  // （面板够高才挂 —— 太矮的弹窗两侧只留顶带与底雪线）。
  if (h >= 110) {
    canvas.drawLine(Offset(w - 10.6, 33.6), Offset(w - 10.6, 35.6),
        strokePaint(c.gold, 1.1));
    drawBauble(canvas, Offset(w - 10.6, 41.2), 8.4, c, ink: ink);
    drawPineBough(canvas, const Offset(10.2, 34.0), const Offset(10.2, 53.0), c,
        needleLen: 4.6,
        needleWidth: 1.05,
        pairs: 4,
        stemWidth: 1.15,
        ink: ink);
    drawBauble(canvas, const Offset(10.4, 57.4), 8.2, c, ink: ink);
  }

  // 7. 左下角小礼盒（压在底雪线上；往右挪开 28dp 圆角裁切，底环里 y ≥ h−16）。
  if (!compact) {
    drawGift(canvas, Offset(25.0, h - 2.0 - 0.48 * 10.5), 10.5, c, ink: ink);
  }
  canvas.restore();
}

/// 底部弹层整圈：顶沿滴落雪檐 + 顶带松枝 / 星 / 暖光点 + 左右两侧垂挂簇
/// （左：冬青 + 竖直松枝 + 小彩球；右：冬青 + 双铃 + 垂挂彩球）+ 底沿薄雪线 + 左下礼盒。
void paintSheetTrim(Canvas canvas, Size size, OrnamentColors c,
    {InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || h <= 0) return;
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(
      Offset.zero & size, const Radius.circular(AppTokens.radiusXL)));

  // 1. 顶沿雪檐（滴得比弹窗深一点）。
  drawSnowEave(
    canvas,
    main: c.frost.withValues(alpha: 0.94),
    shade: c.snowShade.withValues(alpha: 0.45),
    left: 0,
    right: w,
    top: 0,
    base: 3.2,
    segs: (w / 24).round().clamp(5, 18),
    dripMin: 3.2,
    dripMax: 6.8,
    phase: 1.7,
    ink: ink,
  );

  // 2. 底沿薄雪线（镜像）。
  canvas.save();
  canvas.translate(0, h);
  canvas.scale(1, -1);
  drawSnowEave(
    canvas,
    main: c.frost.withValues(alpha: 0.88),
    shade: c.snowShade.withValues(alpha: 0.38),
    left: 0,
    right: w,
    top: 0,
    base: 1.2,
    segs: (w / 34).round().clamp(5, 12),
    dripMin: 1.2,
    dripMax: 3.0,
    phase: 0.4,
    ink: _flipYInk(ink, h),
  );
  canvas.restore();

  // 3. 顶带松枝：向中间伸，在星两侧留口。
  final double boughR = math.max(26.0, w / 2 - 30);
  final int pairs = ((boughR - 14) / 9).round().clamp(3, 9);
  drawPineBough(canvas, const Offset(14, 14.0), Offset(boughR, 14.0), c,
      needleLen: 6.0, pairs: pairs, ink: ink);
  drawPineBough(canvas, Offset(w - 14, 14.0), Offset(w - boughR, 14.0), c,
      needleLen: 6.0, pairs: pairs, ink: ink);

  // 4. 顶带中央小星 + 暖光点（都在 y<20）。
  drawStar(canvas, Offset(w / 2, 10.2), 5.0, c, ink: ink);
  drawWarmDot(canvas, Offset(w / 2 - 19, 12.4), 3.2, c, ink: ink);
  drawWarmDot(canvas, Offset(w / 2 + 19, 12.4), 3.2, c, ink: ink);

  // 5. 左上角冬青 + 红果（顶带）+ 竖直松枝（左侧条）+ 小彩球。
  drawHollyLeaf(canvas, const Offset(12, 13.4), const Offset(30, 6.4), 3.4, c,
      ink: ink);
  drawHollyLeaf(canvas, const Offset(15.5, 14.2), const Offset(13.4, 4.2), 3.2,
      c,
      dark: true, ink: ink);
  drawBerry(canvas, const Offset(11.6, 15.6), 2.8, c, ink: ink);
  drawBerry(canvas, const Offset(17.4, 16.6), 2.5, c, ink: ink);
  drawPineBough(canvas, const Offset(10.2, 18.0), const Offset(10.2, 37.0), c,
      needleLen: 4.6,
      needleWidth: 1.05,
      pairs: 4,
      stemWidth: 1.15,
      ink: ink);
  drawBauble(canvas, const Offset(10.4, 41.0), 8.2, c, ink: ink);

  // 6. 右上角冬青 + 小铃 + 大铃 + 垂挂彩球（全在顶带 / 右侧条里）。
  drawHollyLeaf(canvas, Offset(w - 40, 13.6), Offset(w - 18, 6.0), 3.6, c,
      dark: true, ink: ink);
  drawHollyLeaf(canvas, Offset(w - 35, 13.0), Offset(w - 26, 3.8), 3.3, c,
      ink: ink);
  drawBerry(canvas, Offset(w - 43.5, 15.6), 2.9, c, ink: ink);
  drawBerry(canvas, Offset(w - 37.5, 16.8), 2.6, c, ink: ink);
  drawBell(canvas, Offset(w - 29, 12.6), 9.6, 12.0, c, ink: ink);
  drawBell(canvas, Offset(w - 11.2, 22.4), 12.2, 15.2, c, ink: ink);
  canvas.drawLine(Offset(w - 10.6, 29.8), Offset(w - 10.6, 31.6),
      strokePaint(c.gold, 1.1));
  drawBauble(canvas, Offset(w - 10.6, 38.6), 8.6, c, ink: ink);

  // 7. 左下角小礼盒（压在底雪线上；挪开 28dp 圆角裁切，仍在底环 y ≥ h−20 里）。
  drawGift(canvas, Offset(24.0, h - 2.0 - 0.48 * 9.6), 9.6, c, ink: ink);
  canvas.restore();
}

/// 日历年月胶囊（单行档）：雪顶横跨胶囊上沿（压进 3dp）+ 左端冬青红果 + 顶中央小星
/// + 右端双铃 + 暖光点。
///
/// 盒子坐标：胶囊左边 = x 6、右边 = x (W-6)、上沿 = y [overhang]（盒子向上多出
/// [overhang] 那一截）；墨迹限制在 y ∈ [0, overhang+8]：不越过胶囊两侧 6dp，
/// 往胶囊里最多压 5~7dp（文字字顶在胶囊上沿下 ≥8dp）。
void paintMonthTrim(Canvas canvas, Size size, OrnamentColors c,
    {required double overhang, InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || overhang <= 0 || h <= overhang) return;
  final double over = overhang;
  final bool compact = w < 110;
  final double x0 = 6.0;
  final double x1 = w - 6.0;
  if (x1 - x0 < 30) return;
  final double base = over + 3.0;

  // 1. 雪顶：一排高矮错落的雪包（底部压进胶囊上沿 3dp）。
  final int bumps = ((x1 - x0) / 22).round().clamp(3, 12);
  final double step = (x1 - x0) / bumps;
  final Path cap = Path()..moveTo(x0, base);
  double minPeak = base;
  for (var i = 0; i < bumps; i++) {
    final double peak =
        over - 4.6 + 1.3 * (0.5 + 0.5 * math.sin(i * 2.3 + 0.8));
    if (peak < minPeak) minPeak = peak;
    final double bx = x0 + i * step;
    cap.quadraticBezierTo(bx + step * 0.5, 2 * peak - base, bx + step, base);
  }
  cap
    ..lineTo(x1, base)
    ..close();
  final Path capShade = cap.shift(const Offset(0, 1.3));
  canvas.drawPath(capShade, fillPaint(c.snowShade.withValues(alpha: 0.42)));
  canvas.drawPath(cap, fillPaint(c.frost.withValues(alpha: 0.95)));
  // 二次贝塞尔的实际最高点 = 各段 peak（Path.getBounds 会把控制点算进去，
  // 比实际墨迹高出一截）—— 这里直接报精确外框。
  ink?.call(Rect.fromLTRB(x0, minPeak, x1, base + 1.3));

  // 2. 左端冬青 + 红果。
  drawHollyLeaf(canvas, Offset(17, over + 1.0), Offset(4, over - 4.6), 3.0, c,
      ink: ink);
  drawHollyLeaf(
      canvas, Offset(18.5, over + 0.8), Offset(30, over - 4.4), 2.9, c,
      dark: true, ink: ink);
  drawBerry(canvas, Offset(14.2, over + 0.6), 2.6, c, ink: ink);
  drawBerry(canvas, Offset(20.2, over - 1.2), 2.4, c, ink: ink);

  // 3. 顶中央小星 + 暖光点。
  drawStar(canvas, Offset(w / 2, over - 1.2), 4.2, c, ink: ink);
  if (!compact) {
    drawWarmDot(canvas, Offset(w / 2 - 22, over + 0.4), 2.6, c, ink: ink);
    drawWarmDot(canvas, Offset(w / 2 + 22, over + 0.4), 2.6, c, ink: ink);
  }

  // 4. 右端双铃（坐在雪顶上）。
  drawBell(canvas, Offset(w - 15, over + 0.6), 9.0, 11.0, c, ink: ink);
  if (!compact) {
    drawBell(canvas, Offset(w - 26, over - 0.2), 7.4, 9.0, c, ink: ink);
  }
}

/// 底栏雪帽：两层雪包（后层压暗做底影、前层雪白）+ 顶中央小星 + 两粒暖光点。
/// 盒子 = width × (10 正常 / 8 矮屏)，贴在胶囊上沿（y=0 起、不出盒子）。
void paintSnowCap(Canvas canvas, Size size, OrnamentColors c,
    {InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || h <= 0) return;
  final int bumps = (w / 24).round().clamp(4, 10);
  final double step = w / bumps;
  (Path, double) bumpsPath({
    required double base,
    required double peakMin,
    required double peakMax,
    required double phase,
  }) {
    final Path p = Path()..moveTo(0, base);
    double top = base;
    for (var i = 0; i < bumps; i++) {
      final double bx = i * step;
      final double t = 0.5 + 0.5 * math.sin(i * 2.1 + phase);
      final double peak = peakMin + (peakMax - peakMin) * t;
      if (peak < top) top = peak;
      p.quadraticBezierTo(bx + step * 0.5, 2 * peak - base, bx + step, base);
    }
    p
      ..lineTo(w, base)
      ..close();
    return (p, top);
  }

  final (Path back, double backTop) = bumpsPath(
      base: h - 0.2, peakMin: h * 0.40, peakMax: h * 0.66, phase: 0.9);
  final (Path front, double frontTop) = bumpsPath(
      base: h - 1.0, peakMin: h * 0.30, peakMax: h * 0.56, phase: 0.9);
  canvas.drawPath(back, fillPaint(c.snowShade.withValues(alpha: 0.55)));
  canvas.drawPath(front, fillPaint(c.frost.withValues(alpha: 0.96)));
  // 精确外框（见 `paintMonthTrim` 的同一条说明）：顶 = 最低的峰，底 = 后层底。
  ink?.call(Rect.fromLTRB(0, math.min(frontTop, backTop), w, h - 0.2));

  drawStar(canvas, Offset(w / 2, h * 0.46), h * 0.40, c, ink: ink);
  if (w >= 80) {
    drawWarmDot(canvas, Offset(w / 2 - 24, h * 0.55), 2.5, c, ink: ink);
    drawWarmDot(canvas, Offset(w / 2 + 24, h * 0.55), 2.5, c, ink: ink);
  }
}

/// 底栏两端帽簇（26×34 基准盒，按 size 等比缩放；[right] 为真时水平镜像）：
/// 松枝 + 大小两只金铃 + 冬青两叶两莓 + 小星 + 暖光点。坐标全部落在基准盒内。
void paintNavCluster(Canvas canvas, Size size, OrnamentColors c,
    {required bool right, InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || h <= 0) return;
  const double baseW = 26.0;
  const double baseH = 34.0;
  final double k = math.min(w / baseW, h / baseH);
  final InkSink? base = ink == null
      ? null
      : (Rect r) {
          final Rect s = Rect.fromLTRB(
              r.left * k, r.top * k, r.right * k, r.bottom * k);
          ink(right
              ? Rect.fromLTRB(w - s.right, s.top, w - s.left, s.bottom)
              : s);
        };
  canvas.save();
  canvas.scale(k, k);
  if (right) {
    canvas.translate(baseW, 0);
    canvas.scale(-1, 1);
  }

  // 松枝：从左下朝右上斜出一枝。
  drawPineBough(canvas, const Offset(4.2, 30.5), const Offset(17.2, 8.2), c,
      needleLen: 4.6,
      needleWidth: 1.0,
      pairs: 5,
      stemWidth: 1.15,
      curvature: -0.05,
      ink: base);
  // 两只金铃（挂线 + 铃）。
  canvas.drawLine(const Offset(7.5, 2.0), const Offset(7.5, 5.6),
      strokePaint(c.gold, 1.0));
  drawBell(canvas, const Offset(7.6, 11.0), 8.6, 10.6, c, ink: base);
  canvas.drawLine(const Offset(16.0, 3.0), const Offset(16.0, 10.2),
      strokePaint(c.gold, 1.0));
  drawBell(canvas, const Offset(16.0, 17.6), 12.0, 15.0, c, ink: base);
  // 冬青两叶 + 两粒红果。
  drawHollyLeaf(canvas, const Offset(12.6, 27.4), const Offset(23.2, 21.6),
      2.6, c,
      ink: base);
  drawHollyLeaf(canvas, const Offset(13.4, 28.0), const Offset(21.2, 32.2),
      2.4, c,
      dark: true, ink: base);
  drawBerry(canvas, const Offset(14.6, 26.4), 2.4, c, ink: base);
  drawBerry(canvas, const Offset(18.0, 29.6), 2.1, c, ink: base);
  // 小星 + 暖光点。
  drawStar(canvas, const Offset(22.2, 7.6), 3.3, c, ink: base);
  drawWarmDot(canvas, const Offset(4.0, 18.2), 2.6, c, ink: base);
  canvas.restore();
}
