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

  // 1. 顶边雪檐：平顶，底缘垂到 y≈9（环厚 20）。v0.14.32 起带雪脊渐变 + 两端收薄。
  drawSnowEave(
    canvas,
    main: c.frost.withValues(alpha: 0.94),
    shade: c.snowShade.withValues(alpha: 0.45),
    topColor: c.snowHi.withValues(alpha: 0.98),
    left: 0,
    right: w,
    top: 0,
    base: 2.6,
    segs: (w / 26).round().clamp(5, 16),
    dripMin: 2.6,
    dripMax: 5.2,
    phase: 0.6,
    endTaper: 16,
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
    topColor: c.snowHi.withValues(alpha: 0.96),
    left: 0,
    right: w,
    top: 0,
    base: 1.6,
    segs: (w / 30).round().clamp(5, 14),
    dripMin: 1.6,
    dripMax: 3.8,
    phase: 2.1,
    endTaper: 14,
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

  // 1. 顶沿雪檐（滴得比弹窗深一点；v0.14.32 起带雪脊渐变 + 两端收薄）。
  drawSnowEave(
    canvas,
    main: c.frost.withValues(alpha: 0.94),
    shade: c.snowShade.withValues(alpha: 0.45),
    topColor: c.snowHi.withValues(alpha: 0.98),
    left: 0,
    right: w,
    top: 0,
    base: 2.6,
    segs: (w / 24).round().clamp(5, 18),
    dripMin: 3.2,
    dripMax: 6.8,
    phase: 1.7,
    endTaper: 18,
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
    topColor: c.snowHi.withValues(alpha: 0.96),
    left: 0,
    right: w,
    top: 0,
    base: 1.2,
    segs: (w / 34).round().clamp(5, 12),
    dripMin: 1.2,
    dripMax: 3.0,
    phase: 0.4,
    endTaper: 14,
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

/// 日历年月胶囊（单行档）：雪顶跟着胶囊上沿走（同轮廓最多上移 2.6dp 的薄雪唇）
/// + 垂落雪舌底缘 + 接触阴影 + 竖向渐变；饰件全部收进胶囊顶带内侧：
/// 中央金星与暖光点、左上弧内一枝冬青红果、右侧直段内两颗小铃。
///
/// 盒子坐标：胶囊左边 = x 6、右边 = x (W-6)、上沿 = y [overhang]（盒子向上多出
/// [overhang] 那一截）。**墨迹一律裁在「胶囊圆角矩形 ∪ 同半径上移 rise 的圆角矩形」
/// 里**（v0.14.32）—— 雪与饰件都长在胶囊轮廓上，不再按外接矩形宽画一块悬在圆角
/// 外的平底白板；往胶囊里最深 7.1dp（文字字顶在胶囊上沿下 ≥8dp 之外还有余量）。
void paintMonthTrim(Canvas canvas, Size size, OrnamentColors c,
    {required double overhang, InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || overhang <= 0 || h <= overhang) return;
  const double left = 6.0;
  final double right = w - 6.0;
  final double top = overhang;
  final double bottom = h;
  if (right - left < 30) return;
  final double pillH = bottom - top;
  final double r = math.min(AppTokens.radiusL, pillH / 2);
  final double rise = math.min(2.6, overhang * 0.24);
  final bool compact = w < 128;

  final RRect pill =
      RRect.fromLTRBR(left, top, right, bottom, Radius.circular(r));
  final RRect lip =
      RRect.fromLTRBR(left, top - rise, right, bottom, Radius.circular(r));
  // 同向子路径的非零填充 = 并集：雪唇最多比胶囊上沿高 rise，其余一切在胶囊内。
  final Path clipPath = Path()
    ..addRRect(pill)
    ..addRRect(lip);
  canvas.save();
  canvas.clipPath(clipPath);

  // 1. 雪带：顶边 y = top - rise（被 clip 塑成胶囊圆弧 / 雪唇），底边是起伏雪舌。
  final int segs = ((right - left) / 26).round().clamp(5, 8);
  final double span = right - left;
  double rawDrip(int i) => 2.2 + 3.4 * (0.5 + 0.5 * math.sin(1.9 * i + 0.7));
  double taperAt(double x) {
    final double d = math.min(x - left, right - x);
    return 0.35 + 0.65 * ((d - 4) / 12).clamp(0.0, 1.0);
  }

  double bottomAt(int i, double x) => top + rawDrip(i) * taperAt(x);

  final Path band = Path()
    ..moveTo(left, top - rise)
    ..lineTo(right, top - rise);
  final double firstEnd = bottomAt(0, right);
  band.lineTo(right, firstEnd);
  double prevY = firstEnd;
  for (var i = 0; i < segs; i++) {
    final double x1 = right - span * (i + 1) / segs;
    final double x0 = right - span * i / segs;
    final double xm = (x0 + x1) / 2;
    final double peakY = bottomAt(i, xm);
    final double endY = i + 1 < segs ? bottomAt(i + 1, x1) : bottomAt(i, x1);
    // 让 quadratic 的中点正好落在 peakY：ctrlY = 2·peak − (prevY+endY)/2。
    band.quadraticBezierTo(xm, 2 * peakY - (prevY + endY) / 2, x1, endY);
    prevY = endY;
  }
  band
    ..lineTo(left, top - rise)
    ..close();

  // 接触阴影（下移 1.2dp）+ 雪体竖向渐变（雪脊高光 → 霜白 → 冷下沿）。
  canvas.save();
  canvas.translate(0, 1.2);
  canvas.drawPath(
      band, fillPaint(c.snowShade.withValues(alpha: c.isDark ? 0.42 : 0.52)));
  canvas.restore();
  canvas.drawPath(
    band,
    Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          c.snowHi.withValues(alpha: 0.98),
          c.frost.withValues(alpha: 0.96),
          Color.lerp(c.frost, c.snowShade, 0.45)!.withValues(alpha: 0.94),
        ],
        stops: const <double>[0.0, 0.55, 1.0],
      ).createShader(Rect.fromLTRB(left, top - rise, right, top + 6.8)),
  );
  // 唇顶轮廓：深色画雪脊亮线，浅色画冷蓝灰细边（近白对白底也要有形）。
  if (c.isDark) {
    canvas.drawLine(
      Offset(left + r, top - rise + 0.45),
      Offset(right - r, top - rise + 0.45),
      strokePaint(c.snowHi.withValues(alpha: 0.85), 0.9),
    );
  } else {
    final Path lipTop = Path()
      ..moveTo(left, top - rise + r)
      ..arcToPoint(Offset(left + r, top - rise), radius: Radius.circular(r))
      ..lineTo(right - r, top - rise)
      ..arcToPoint(Offset(right, top - rise + r), radius: Radius.circular(r));
    canvas.drawPath(lipTop,
        strokePaint(c.snowShade.withValues(alpha: 0.50), 0.9));
  }
  ink?.call(Rect.fromLTRB(left + 3, top - rise, right - 3, top + 6.9));

  // 2. 顶中央金星 + 两粒暖光点（都压在雪面上）。
  drawStar(canvas, Offset(w / 2, top + 2.8), compact ? 2.8 : 3.2, c, ink: ink);
  if (!compact) {
    drawWarmDot(canvas, Offset(w / 2 - 16, top + 4.0), 1.9, c, ink: ink);
    drawWarmDot(canvas, Offset(w / 2 + 16, top + 4.0), 1.9, c, ink: ink);
  }

  // 3. 左端冬青：贴左上弧内侧的一枝平卧小叶 + 红果（不再伸到胶囊圆角外的空气里）。
  drawHollyLeaf(canvas, Offset(left + 19, top + 5.4), Offset(left + 34, top + 2.0),
      2.2, c,
      ink: ink);
  if (!compact) {
    drawHollyLeaf(
        canvas, Offset(left + 20, top + 5.2), Offset(left + 34, top + 4.2), 1.9, c,
        dark: true, ink: ink);
  }
  drawBerry(canvas, Offset(left + 19.5, top + 5.0), 2.0, c, ink: ink);
  if (!compact) {
    drawBerry(canvas, Offset(left + 23.8, top + 5.4), 1.7, c, ink: ink);
  }

  // 4. 右端双铃：缩进右侧直段内，挂在雪檐下（不压胶囊金边）。
  drawBell(canvas, Offset(right - 19.0, top + 3.8), 6.0, 5.8, c, ink: ink);
  if (!compact) {
    drawBell(canvas, Offset(right - 28.0, top + 3.7), 5.0, 5.0, c, ink: ink);
  }
  canvas.restore();
}

/// 底栏雪帽：两层雪包（后层压暗做底影、前层雪白）+ 顶中央小星 + 两粒暖光点。
/// 盒子 = width × (10 正常 / 8 矮屏)，贴在胶囊上沿（y=0 起、不出盒子）。
///
/// [cornerRadius] > 0（v0.14.32 底栏全宽雪檐）时按胶囊圆角收薄两端：雪包越靠近
/// 端点越矮，在 `0.12R..0.62R` 之间平滑沉入底边——配上宿主对胶囊圆角的裁切，
/// 雪檐顺着圆角自然收薄而不是被齐头切掉。默认 0 走旧算式（待办「重复待办」的
/// 伸缩雪帽一个像素都不变）。
void paintSnowCap(Canvas canvas, Size size, OrnamentColors c,
    {double cornerRadius = 0, InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || h <= 0) return;
  final bool fullWidth = cornerRadius > 0;
  final int bumps = fullWidth
      ? (w / 24).round().clamp(6, 24)
      : (w / 24).round().clamp(4, 10);
  final double step = w / bumps;
  final double taperNear = 0.12 * cornerRadius;
  final double taperFar = 0.62 * cornerRadius;
  double taperAt(double x) {
    if (!fullWidth) return 1.0;
    final double d = math.min(x, w - x);
    final double t = ((d - taperNear) / (taperFar - taperNear)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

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
      final double cx = bx + step / 2;
      final double t = 0.5 + 0.5 * math.sin(i * 2.1 + phase);
      final double rawPeak = peakMin + (peakMax - peakMin) * t;
      // 端部收薄：peak 往 base 靠（f=0 时完全贴底）。
      final double f = taperAt(cx);
      final double peak = base - (base - rawPeak) * f;
      if (peak < top) top = peak;
      p.quadraticBezierTo(cx, 2 * peak - base, bx + step, base);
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
  canvas.drawPath(
    front,
    fullWidth
        ? (Paint()
          ..isAntiAlias = true
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              c.snowHi.withValues(alpha: 0.98),
              c.frost.withValues(alpha: 0.96),
              Color.lerp(c.frost, c.snowShade, 0.35)!.withValues(alpha: 0.94),
            ],
            stops: const <double>[0.0, 0.55, 1.0],
          ).createShader(Offset.zero & size))
        : fillPaint(c.frost.withValues(alpha: 0.96)),
  );
  // 精确外框（见 `paintMonthTrim` 的同一条说明）：顶 = 最低的峰，底 = 后层底。
  ink?.call(Rect.fromLTRB(0, math.min(frontTop, backTop), w, h - 0.2));

  drawStar(canvas, Offset(w / 2, h * 0.46), h * 0.40, c, ink: ink);
  if (w >= 80) {
    drawWarmDot(canvas, Offset(w / 2 - 24, h * 0.55), 2.5, c, ink: ink);
    drawWarmDot(canvas, Offset(w / 2 + 24, h * 0.55), 2.5, c, ink: ink);
  }
  if (fullWidth && w >= 220) {
    drawWarmDot(canvas, Offset(w / 2 - 64, h * 0.55), 2.2, c, ink: ink);
    drawWarmDot(canvas, Offset(w / 2 + 64, h * 0.55), 2.2, c, ink: ink);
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

// ── v0.14.31：信息卡 / 页面 / 空态 / 按钮的新宿主 ───────────────────────────

/// 把画布变换（`translate(tx,ty)` + `scale(sx,sy)`）下的本地墨迹矩形换算回盒子坐标。
/// [sx] 为负时左右会对调 —— 先取 min/max 再回报。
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

/// 左上 / 右上 / 右下的「冬青两叶 + 两莓」本地簇（设计盒 26×11；y∈[1.8,10.6]）。
/// 调用方先设好平移 / 缩放（以及需要时水平镜像），并传入换算后的 [ink]。
void _hollyCluster(Canvas canvas, OrnamentColors c, InkSink? ink) {
  drawHollyLeaf(canvas, const Offset(8.5, 9.6), const Offset(25.0, 2.6), 2.7, c,
      ink: ink);
  drawHollyLeaf(canvas, const Offset(11.5, 9.8), const Offset(10.2, 1.8), 2.6, c,
      dark: true, ink: ink);
  drawBerry(canvas, const Offset(8.8, 8.4), 2.2, c, ink: ink);
  drawBerry(canvas, const Offset(13.6, 8.1), 1.9, c, ink: ink);
}

/// 卡片整圈环带（v0.14.31）：给**定高信息卡**与「我的 → 外观」卡用。
///
/// 盒子 = 卡片整矩形；[contentInset] = 内容矩形相对盒子四边的内缩（含 GlassPanel 的
/// 1dp 描边）；[barWidth] > 0 时左侧那条装饰色条占据 `x∈[0,barWidth]`、
/// `y∈[top−1, H−bottom+1]`，本画法绕开它。**所有墨迹只在留白环里** ——
/// 不进入内容矩形，也不碰色条 ⇒ 定高、网格高度、命中区一律不变。
void paintCardTrim(Canvas canvas, Size size, OrnamentColors c,
    {required EdgeInsets contentInset,
    double barWidth = 0,
    InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || h <= 0) return;
  final double t = contentInset.top;
  final double b = contentInset.bottom;
  final double l = contentInset.left;
  final double r = contentInset.right;
  if (t <= 2 || b <= 2 || l <= 2 || r <= 2) return;
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(
      Offset.zero & size, const Radius.circular(AppTokens.radiusL)));

  // 1. 顶沿雪檐（贴卡片上沿；最低下探 base+dripMax，恒小于 t）。v0.14.32 加雪脊
  // 渐变 + 两端收薄。
  final double eaveBase = math.min(3.0, t * 0.30);
  final double eaveDripMax = math.max(1.8, math.min(4.6, t - eaveBase - 0.6));
  drawSnowEave(
    canvas,
    main: c.frost.withValues(alpha: 0.94),
    shade: c.snowShade.withValues(alpha: 0.45),
    topColor: c.snowHi.withValues(alpha: 0.98),
    left: 0,
    right: w,
    top: 0,
    base: eaveBase,
    segs: (w / 26).round().clamp(4, 16),
    dripMin: eaveDripMax * 0.52,
    dripMax: eaveDripMax,
    phase: 0.7,
    endTaper: 12,
    ink: null,
  );
  // 雪檐的 `Path.getBounds` 会把二次贝塞尔的控制点算进去（偏深）：直接报精确外框。
  ink?.call(Rect.fromLTRB(0, 0, w, eaveBase + eaveDripMax));

  // 2. 底沿薄雪线（翻转画布）。
  final double lineBase = math.min(1.6, b * 0.18);
  final double lineDripMax = math.max(1.4, math.min(3.2, b - lineBase - 1.2));
  canvas.save();
  canvas.translate(0, h);
  canvas.scale(1, -1);
  drawSnowEave(
    canvas,
    main: c.frost.withValues(alpha: 0.90),
    shade: c.snowShade.withValues(alpha: 0.40),
    topColor: c.snowHi.withValues(alpha: 0.96),
    left: 0,
    right: w,
    top: 0,
    base: lineBase,
    segs: (w / 30).round().clamp(4, 14),
    dripMin: lineDripMax * 0.50,
    dripMax: lineDripMax,
    phase: 2.2,
    endTaper: 12,
    ink: null,
  );
  canvas.restore();
  ink?.call(Rect.fromLTRB(0, h - (lineBase + lineDripMax), w, h));

  // 3. 左上 / 右上冬青簇（缩放进顶带）。有色条时左上簇只能到色条上沿为止
  //    （色条从 y = contentInset.top − 1 起；紧档 9 的顶带里两者差 1dp）。
  final double topMax = (barWidth > 0
          ? math.min(t, contentInset.top - 1.0)
          : t) -
      0.4;
  final double k = (topMax - 0.6) / 10.6;
  if (k > 0.4) {
    canvas.save();
    canvas.translate(0, 0.6);
    canvas.scale(k, k);
    _hollyCluster(canvas, c, _xformInk(ink, k, k, 0, 0.6));
    canvas.restore();
    canvas.save();
    canvas.translate(w, 0.6);
    canvas.scale(-k, k);
    _hollyCluster(canvas, c, _xformInk(ink, -k, k, w, 0.6));
    canvas.restore();
  }

  // 4. 顶带中央小星 + 暖光点（窄卡只留星）。
  if (w >= 120) {
    final double sr = math.min(4.2, t * 0.5 - 0.5);
    final double sy = t * 0.52;
    if (sr > 1.6) drawStar(canvas, Offset(w / 2, sy), sr, c, ink: ink);
    if (w >= 190) {
      final double dr = math.min(3.0, t * 0.5 - 0.8);
      drawWarmDot(canvas, Offset(w / 2 - 24, sy + 0.4), dr, c, ink: ink);
      drawWarmDot(canvas, Offset(w / 2 + 24, sy + 0.4), dr, c, ink: ink);
    }
  }

  // 5. 右沿竖带：挂线 + 金铃 + 垂吊彩球（整件在内容矩形右侧之外）。
  final double bx = w - r + r / 2;
  final double bw = math.min(10.0, r - 2.6);
  if (bw >= 6.0) {
    final double bh = bw * 1.28;
    final double lineTop = t - 1.0;
    final double bellCy = lineTop + 2.4 + bh * 0.54;
    canvas.drawLine(Offset(bx, lineTop), Offset(bx, bellCy - bh * 0.52),
        strokePaint(c.gold, 1.1));
    drawBell(canvas, Offset(bx, bellCy), bw, bh, c, ink: ink);
    final double bellBottom = bellCy + bh * 0.54;
    final double bd = math.min(8.2, r - 3.0);
    if (bd >= 5.0) {
      final double bcy = bellBottom + 2.4 + bd * 0.84;
      final double inkBottom = bcy + bd * 0.51;
      if (inkBottom <= h - 4.0) {
        canvas.drawLine(Offset(bx, bellBottom + 0.2), Offset(bx, bcy - bd * 0.84),
            strokePaint(c.gold, 1.1));
        drawBauble(canvas, Offset(bx, bcy), bd, c, ink: ink);
      }
    }
  }

  // 6. 左沿竖带（色条右侧那条缝）：竖直松枝 + 小彩球。
  final double lx = barWidth > 0 ? (barWidth + l) / 2 : l / 2;
  final double leftFree = barWidth > 0 ? l - barWidth : l;
  final double needle = math.min(4.2, leftFree / 2 - 1.1);
  final double y0 = t + 3.0;
  final double y1 = h - b - 3.0;
  if (needle >= 2.2 && y1 - y0 >= 14) {
    drawPineBough(
        canvas, Offset(lx, y0), Offset(lx, y1), c,
        needleLen: needle,
        needleWidth: 1.0,
        pairs: ((y1 - y0) / 9).round().clamp(3, 6),
        stemWidth: 1.1,
        ink: ink);
    final double bd = math.min(7.2, leftFree - 4.0);
    if (bd >= 4.6) {
      final double bcy = y1 + 2.6 + bd * 0.84;
      if (bcy + bd * 0.51 <= h - b - 2.4) {
        canvas.drawLine(Offset(lx, y1 + 0.2), Offset(lx, bcy - bd * 0.84),
            strokePaint(c.gold, 1.0));
        drawBauble(canvas, Offset(lx, bcy), bd, c, ink: ink);
      }
    }
  }

  // 7. 左下小礼盒（在底带里；从色条右侧 2dp 起，避开色条）。
  final double giftS = ((b - 3.0) / 1.2712).clamp(4.0, 8.6);
  if (b >= 8.0) {
    final double gx = (barWidth > 0 ? barWidth + 2.0 : 2.4) + giftS * 0.57;
    drawGift(canvas, Offset(gx, h - 2.0 - 0.48 * giftS), giftS, c, ink: ink);
  }

  // 8. 右下冬青小枝（放进底带，与左下礼盒呼应）。
  final double kb = (b - 1.0) / 11.0;
  if (kb > 0.4 && w >= 120) {
    canvas.save();
    canvas.translate(w - 2.0, h - b + 0.6);
    canvas.scale(-kb, kb);
    // 本地簇在 x∈[6.6,25.4] → 盒内 x ∈ [w−2−25.4kb, w−2−6.6kb]。
    _hollyCluster(canvas, c, _xformInk(ink, -kb, kb, w - 2.0, h - b + 0.6));
    canvas.restore();
  }
  canvas.restore();
}

// `paintTitleCluster`（标题右上角）v0.14.32 搬去 `seasonal_ornament_title.dart`：
// 改成单棵小圣诞树，并让本文件降回 E14 的 800 行以内。

/// 空态上方的圣诞花环（88×88 基准盒，按 size 等比缩放）：松枝环 + 四组冬青红果
/// + 底端红蝴蝶结 + 顶星 + 暖光点。墨迹全在基准盒内。
void paintWreath(Canvas canvas, Size size, OrnamentColors c, {InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || h <= 0) return;
  const double base = 88.0;
  final double k = math.min(w / base, h / base);
  canvas.save();
  canvas.scale(k, k);
  final InkSink? bi = _xformInk(ink, k, k, 0, 0);
  const Offset center = Offset(44, 44);

  // 两圈松枝环（错开半步，饱满）。
  for (var pass = 0; pass < 2; pass++) {
    final double rad = pass == 0 ? 31.5 : 29.0;
    const int segs = 12;
    final double off = pass == 0 ? 0.0 : math.pi / segs;
    for (var i = 0; i < segs; i++) {
      final double a0 = off + i * 2 * math.pi / segs;
      final double a1 = a0 + 2 * math.pi / segs * 1.18;
      final Offset p0 = center + Offset(math.cos(a0), math.sin(a0)) * rad;
      final Offset p1 = center + Offset(math.cos(a1), math.sin(a1)) * rad;
      drawPineBough(canvas, p0, p1, c,
          needleLen: pass == 0 ? 4.8 : 4.4,
          needleWidth: 1.2,
          pairs: 3,
          stemWidth: 1.35,
          curvature: (i.isEven ? 1 : -1) * 0.10,
          ink: bi);
    }
  }

  // 四组冬青叶 + 红果（沿对角方向伸出环外）。
  for (final double a in <double>[-2.36, -0.78, 0.78, 2.36]) {
    final Offset dir = Offset(math.cos(a), math.sin(a));
    final Offset n = Offset(-dir.dy, dir.dx);
    final Offset b0 = center + dir * 28.0;
    drawHollyLeaf(canvas, b0, center + dir * 40.0 + n * 2.6, 3.4, c, ink: bi);
    drawHollyLeaf(canvas, b0 + n * 1.4, center + dir * 38.2 - n * 3.2, 3.0, c,
        dark: true, ink: bi);
    drawBerry(canvas, center + dir * 33.0 + n * 3.4, 2.6, c, ink: bi);
    drawBerry(canvas, center + dir * 35.2 - n * 2.6, 2.2, c, ink: bi);
  }

  // 底端的红蝴蝶结（两环 + 两飘带 + 金结）。
  final Path loops = Path()
    ..moveTo(44, 73)
    ..cubicTo(34, 62, 22, 66, 25, 74)
    ..cubicTo(27, 80, 38, 78, 44, 73)
    ..moveTo(44, 73)
    ..cubicTo(54, 62, 66, 66, 63, 74)
    ..cubicTo(61, 80, 50, 78, 44, 73)
    ..close();
  canvas.drawPath(loops, fillPaint(c.berry));
  canvas.drawPath(loops, strokePaint(c.berryDeep, 1.4));
  final Path tails = Path()
    ..moveTo(42, 75)
    ..lineTo(33, 86)
    ..lineTo(39, 86)
    ..lineTo(44, 77)
    ..moveTo(46, 75)
    ..lineTo(55, 86)
    ..lineTo(49, 86)
    ..lineTo(44, 77);
  canvas.drawPath(tails, fillPaint(c.berryHi));
  canvas.drawCircle(const Offset(44, 74), 3.4, fillPaint(c.gold));
  canvas.drawCircle(const Offset(44, 74), 3.4, strokePaint(c.goldDeep, 1.0));
  bi?.call(const Rect.fromLTRB(24, 62, 64, 86));

  // 顶星 + 两粒暖光点。
  drawStar(canvas, const Offset(44, 10.5), 6.0, c, ink: bi);
  drawWarmDot(canvas, const Offset(29, 20), 3.0, c, ink: bi);
  drawWarmDot(canvas, const Offset(59, 20), 3.0, c, ink: bi);
  canvas.restore();
}

/// 待办「新建」按钮上的圣诞帽（44×36 基准盒，等比缩放）：红帽 + 白绒球 + 白帽檐
/// + 金边。墨迹全在基准盒内。
void paintSantaHat(Canvas canvas, Size size, OrnamentColors c, {InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || h <= 0) return;
  const double baseW = 44.0;
  const double baseH = 36.0;
  final double k = math.min(w / baseW, h / baseH);
  canvas.save();
  canvas.scale(k, k);
  final InkSink? bi = _xformInk(ink, k, k, 0, 0);

  // 帽身（红）：从左下帽檐爬向右上的帽尖。
  final Path cone = Path()
    ..moveTo(9.0, 26.0)
    ..cubicTo(10.0, 15.0, 19.5, 6.2, 33.0, 5.4)
    ..cubicTo(32.2, 13.2, 34.4, 19.5, 35.6, 26.0)
    ..close();
  canvas.drawPath(
    cone,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: <Color>[c.berryDeep, c.berry, c.berryHi],
        stops: const <double>[0.0, 0.55, 1.0],
      ).createShader(const Rect.fromLTRB(8, 5, 36, 26)),
  );
  // 摺痕阴影 + 金边。
  final Path fold = Path()
    ..moveTo(30.5, 7.4)
    ..cubicTo(28.6, 13.0, 29.2, 18.6, 31.6, 24.6);
  canvas.drawPath(
      fold,
      strokePaint(
          c.berryDeep.withValues(alpha: 0.55 * c.berryDeep.a), 1.4));
  final Path trim = Path()
    ..moveTo(10.2, 22.6)
    ..quadraticBezierTo(22.5, 20.6, 35.0, 22.6);
  canvas.drawPath(trim, strokePaint(c.gold, 1.6));
  // 帽檐（白毛边）：上沿一排绒球 + 圆角底带。
  canvas.drawRRect(
    RRect.fromLTRBR(3.4, 26.2, 38.6, 34.6, const Radius.circular(AppTokens.spaceXs)),
    fillPaint(c.frost),
  );
  for (final double x in <double>[8.2, 14.6, 21.0, 27.4, 33.8]) {
    canvas.drawCircle(Offset(x, 26.8), 3.2, fillPaint(c.frost));
  }
  canvas.drawRRect(
    RRect.fromLTRBR(5.0, 32.6, 37.0, 34.6, const Radius.circular(AppTokens.radiusHair)),
    fillPaint(c.snowShade.withValues(alpha: 0.55 * c.snowShade.a)),
  );
  // 帽尖白绒球。
  canvas.drawCircle(const Offset(35.6, 6.2), 5.4, fillPaint(c.snowShade));
  canvas.drawCircle(const Offset(35.2, 5.6), 4.9, fillPaint(c.frost));
  canvas.drawCircle(const Offset(33.8, 4.4), 1.6,
      fillPaint(c.snowHi.withValues(alpha: 0.9 * c.snowHi.a)));
  // 分件回报（帽身 / 帽檐 / 绒球），让宿主能精确断言不压到 ＋ 号。
  bi?.call(const Rect.fromLTRB(8.0, 4.6, 36.0, 26.0));
  bi?.call(const Rect.fromLTRB(3.4, 23.6, 38.6, 34.6));
  bi?.call(const Rect.fromLTRB(30.2, 0.7, 41.0, 11.6));
  canvas.restore();
}

/// 页面顶部的雪檐（铺满宽度、高 8）：雪包 + 顶沿小星与暖光点。
/// 盒子 `width × height`（高度由宿主给 8）；墨迹全在盒子内且 ≤ 顶端留白。
void paintPageEave(Canvas canvas, Size size, OrnamentColors c, {InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || h <= 0) return;
  final double base = h * 0.40;
  final double dripMax = math.max(1.6, h - base - 0.4);
  drawSnowEave(
    canvas,
    main: c.frost.withValues(alpha: 0.92),
    shade: c.snowShade.withValues(alpha: 0.42),
    topColor: c.snowHi.withValues(alpha: 0.98),
    left: 0,
    right: w,
    top: 0,
    base: base,
    segs: (w / 28).round().clamp(5, 18),
    dripMin: dripMax * 0.50,
    dripMax: dripMax,
    phase: 1.1,
    endTaper: 24,
    ink: null,
  );
  ink?.call(Rect.fromLTRB(0, 0, w, base + dripMax));
  if (w >= 120) {
    final double sr = math.min(2.6, base * 0.85);
    drawStar(canvas, Offset(w / 2, base * 0.85), sr, c, ink: ink);
    if (w >= 150) {
      final double dr = math.min(2.2, base * 0.70);
      drawWarmDot(canvas, Offset(w / 2 - 18, base * 0.95), dr, c, ink: ink);
      drawWarmDot(canvas, Offset(w / 2 + 18, base * 0.95), dr, c, ink: ink);
    }
  }
}

/// 「下一次响铃」行首的小金铃（16×16 基准盒 —— 与行首 `AppIcon(iconSm=16)` 同尺寸，
/// 摘要在圣诞档的高度/位置一个像素都不变）。
void paintMiniBell(Canvas canvas, Size size, OrnamentColors c, {InkSink? ink}) {
  final double w = size.width;
  final double h = size.height;
  if (w <= 0 || h <= 0) return;
  const double baseW = 16.0;
  const double baseH = 16.0;
  final double k = math.min(w / baseW, h / baseH);
  canvas.save();
  canvas.scale(k, k);
  drawBell(canvas, const Offset(8, 8.9), 10.4, 12.6, c,
      ink: _xformInk(ink, k, k, 0, 0));
  canvas.restore();
}
