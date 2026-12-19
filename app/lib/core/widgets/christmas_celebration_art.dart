// app/lib/core/widgets/christmas_celebration_art.dart
//
// 打开「圣诞外观」过场的画面与时间轴（v0.14.31 建；v0.14.32 加圣诞夜景舞台）。
//
// 总时长一条令牌 `AppTokens.durCelebration`（2600ms），这里的 `progress` 0..1 是
// 纯函数输入：工装截任意帧、用例钉时间轴。画面全部由 `ChristmasCelebrationPainter`
// 画在贺卡下层：
//   · 圣诞夜景舞台（v0.14.32）：极光与星点 → 从底部上浮的雪地 → 竖屏中间一棵小松树
//     → 左右两棵挂满彩球 / 暖灯 / 金丝带的圣诞树（弹性弹入）→ 树脚礼盒 → 雪人 →
//     慢落雪片；0.84 后随贺卡一起淡出（`celebrationSceneFade`）；
//   · 原有粒子：六发烟花（升空 → 爆开 → 余烬）、金尘爆散、彩纸。
//
// 规矩：颜色只从 ChristmasPalette + OrnamentColors 派生（淡出用 `ghost(…, 0, fade)`
// 整体乘 alpha，不写色值字面量）；不用 `MaskFilter.blur` / `saveLayer`；不引 Ticker。
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_tokens.dart';
import '../seasonal_tokens.dart';
import 'christmas_tree_art.dart';
import 'seasonal_ornament_art.dart';

// ── 时间轴（纯函数，用例直接钉） ────────────────────────────────────────────

/// 烟花发数（金 / 圣诞红 / 松绿 / 霜白 / 彩蓝 / 红金）。
const int celebrationShotCount = 6;

/// 每发烟花在屏幕上的爆点（0..1 比例坐标）。
const List<Offset> celebrationShotOrigins = <Offset>[
  Offset(0.25, 0.30),
  Offset(0.75, 0.26),
  Offset(0.50, 0.20),
  Offset(0.17, 0.49),
  Offset(0.83, 0.47),
  Offset(0.41, 0.40),
];

/// 每发烟花的出场时刻（占总时长 0..1 的比例）。
const List<double> celebrationShotDelays = <double>[
  0.02,
  0.10,
  0.19,
  0.31,
  0.42,
  0.55,
];

/// 每一发从升空到熄灭占的时长比例。
const double celebrationShotSpan = 0.42;

/// 一发里「升空」占的比例（余下的用于爆开）。
const double celebrationRocketRise = 0.16;

/// 主圣诞树棵数（左大右小各一）。
const int celebrationTreeCount = 2;

/// 第 [shot] 发在当前总进度 [progress]（0..1）下的本地进度：<0 未开始，>1 已熄灭。
double celebrationShotLocal(double progress, int shot) =>
    (progress - celebrationShotDelays[shot]) / celebrationShotSpan;

final double _goldenAngle = math.pi * (3 - math.sqrt(5));

/// 某发烟花第 [particle] 颗（共 [particles] 颗）在爆开阶段 [local]（0..1）的位置。
///
/// 爆开进度 0 时全在原爆点；1 时铺满半径（偶数是外环、奇数是内环），带一点下坠。
Offset celebrationBurstPoint({
  required Offset origin,
  required int shot,
  required int particle,
  required int particles,
  required double local,
  required double radius,
}) {
  final double u = local.clamp(0.0, 1.0);
  final double ease = 1 - math.pow(1 - u, 3).toDouble();
  final double angle =
      particle * _goldenAngle + shot * 0.74 + math.pi * 0.5;
  final double ring = particle.isEven ? 1.0 : 0.60;
  final double rr = radius * ring * ease;
  return origin +
      Offset(math.cos(angle) * rr, math.sin(angle) * rr + radius * 0.24 * u * u);
}

/// 线性爬升：把 [t] 从 [a]..[b] 映射到 0..1 并夹住。
double celebrationRamp(double t, double a, double b) =>
    ((t - a) / (b - a)).clamp(0.0, 1.0);

/// easeOutCubic。
double celebrationEaseOutCubic(double t) =>
    1 - math.pow(1 - t.clamp(0.0, 1.0), 3).toDouble();

/// easeOutBack：弹性入场（略微冲过 1 再回落）。
double celebrationEaseOutBack(double t) {
  final double u = t.clamp(0.0, 1.0);
  const double c1 = 1.70158;
  const double c3 = c1 + 1;
  final double x = u - 1;
  return 1 + c3 * x * x * x + c1 * x * x;
}

// ── 圣诞夜景舞台时间轴（v0.14.32） ─────────────────────────────────────────

/// 整幅舞台 0.84..1.0 的淡出系数（与贺卡同步；1 = 完全显形，0 = 退场）。
double celebrationSceneFade(double p) =>
    1 - celebrationRamp(p, 0.84, 1.0);

/// 天空（极光 + 星点）0.03..0.16 渐显。
double celebrationSkyFade(double p) => celebrationRamp(p, 0.03, 0.16);

/// 雪地 0.02..0.20 从下方上浮就位（easeOutCubic，0..1）。
double celebrationGroundLift(double p) =>
    celebrationEaseOutCubic(celebrationRamp(p, 0.02, 0.20));

/// 第 [index] 棵主树 0.12 / 0.15 起弹入（0.30 / 0.33 到位）。
double celebrationTreeEnter(double p, int index) =>
    celebrationRamp(p, 0.12 + index * 0.03, 0.30 + index * 0.03);

/// 小松树 0.18..0.36 弹入。
double celebrationPineEnter(double p) => celebrationRamp(p, 0.18, 0.36);

/// 第 [index] 只礼盒 0.21 起错峰弹入（每只错 0.015）。
double celebrationGiftEnter(double p, int index) =>
    celebrationRamp(p, 0.21 + index * 0.015, 0.36 + index * 0.015);

/// 雪人 0.24..0.40 弹入。
double celebrationSnowmanEnter(double p) => celebrationRamp(p, 0.24, 0.40);

/// 落雪 0.04..0.14 渐显。
double celebrationSnowfallFade(double p) => celebrationRamp(p, 0.04, 0.14);

/// 舞台布局（纯函数，按视口尺寸算；用例可钉两棵树不出屏、不压卡片安全带）。
typedef CelebrationStageLayout = ({
  double gy,
  double baseY,
  double treeH,
  double rightTreeH,
  double treeLeftX,
  double treeRightX,
  bool smallPine,
  double pineH,
  bool snowman,
  Offset snowmanBase,
  double snowmanScale,
});

/// 为视口尺寸算圣诞舞台的锚点（地平线 / 树根 / 两棵主树 / 小松树 / 雪人）。
CelebrationStageLayout celebrationStageLayout(Size size) {
  final double w = size.width;
  final double h = size.height;
  final double gy = h * 0.78;
  final double baseY = h * 0.90;
  final double treeH =
      math.min(math.min(w * 0.34, h * 0.42), 176.0).clamp(48.0, 176.0);
  final double halfSpan = 0.43 * treeH + 0.03 * w;
  final double leftX = math.max(halfSpan, math.min(0.18 * w, w - halfSpan));
  final double rightX = w - leftX;
  final bool smallPine = w >= 300 && h > w;
  final double pineH = 0.56 * treeH;
  final bool snowman = w >= 300;
  final bool landscape = w > h;
  final double snowmanScale = landscape ? 0.60 : (treeH / 260).clamp(0.36, 0.62);
  final Offset snowmanBase =
      landscape ? Offset(40.0, h * 0.95) : Offset(w * 0.5, h * 0.975);
  return (
    gy: gy,
    baseY: baseY,
    treeH: treeH,
    rightTreeH: 0.86 * treeH,
    treeLeftX: leftX,
    treeRightX: rightX,
    smallPine: smallPine,
    pineH: pineH,
    snowman: snowman,
    snowmanBase: snowmanBase,
    snowmanScale: snowmanScale,
  );
}

// ── 画面 ────────────────────────────────────────────────────────────────────

/// 烟花 / 圣诞夜景舞台 / 金尘 / 彩纸 / 暗角：`progress` 0..1 的纯函数。
class ChristmasCelebrationPainter extends CustomPainter {
  ChristmasCelebrationPainter({required this.progress, required this.palette});

  final double progress;
  final ChristmasPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final double p = progress.clamp(0.0, 1.0);
    final double w = size.width;
    final double h = size.height;
    if (w <= 0 || h <= 0) return;
    final OrnamentColors baseC = OrnamentColors(palette, isDark: true);
    final double sceneFade = celebrationSceneFade(p);
    // 舞台淡出：整套颜色朝自身混 0%、alpha 乘 sceneFade —— 各原语里的半透明
    // 高光已经写成乘自身 alpha，所以一层 ghost 就能整体退场（不用 saveLayer）。
    final OrnamentColors c = sceneFade >= 0.999
        ? baseC
        : baseC.ghost(baseC.frost, 0.0, sceneFade);
    final CelebrationStageLayout lay = celebrationStageLayout(size);

    // ① 暗幕 + 暖金中心光 + 开场闪白（0.86 后整体退场）。
    final double scrim = math.min(
        celebrationRamp(p, 0.0, 0.07), 1 - celebrationRamp(p, 0.86, 1.0));
    final double flash = p < 0.08
        ? p / 0.08
        : (p < 0.34 ? 1 - (p - 0.08) / 0.26 : 0.0);
    if (scrim > 0) {
      final Rect full = Offset.zero & size;
      canvas.drawRect(
        full,
        Paint()
          ..color = Color.lerp(palette.bgDark, Colors.black, 0.30)!
              .withValues(alpha: 0.56 * scrim),
      );
      final Offset mid = Offset(w * 0.5, h * 0.44);
      final double gr = math.max(w, h) * 0.62;
      canvas.drawCircle(
        mid,
        gr,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              baseC.gold.withValues(alpha: (0.20 + 0.24 * flash) * scrim),
              baseC.gold.withValues(alpha: 0.06 * scrim),
              baseC.gold.withValues(alpha: 0.0),
            ],
            stops: const <double>[0.0, 0.46, 1.0],
          ).createShader(Rect.fromCircle(center: mid, radius: gr)),
      );
    }

    // ② 圣诞夜景舞台（贺卡下层）：极光星点 → 雪地 → 松树 / 主树 / 礼盒 / 雪人 → 落雪。
    _paintStageSky(canvas, size, p, celebrationSkyFade(p) * sceneFade, c);
    if (sceneFade > 0.001) {
      _paintStageGround(
        canvas,
        size,
        lay.gy,
        celebrationGroundLift(p),
        sceneFade,
        c,
        showFar: w >= 300,
      );
      _paintTreesAndFriends(canvas, size, p, c, lay);
    }
    _paintSnowfall(canvas, size, p, celebrationSnowfallFade(p) * sceneFade, baseC);

    // ③ 彩纸、金尘、六发烟花（原有粒子，统一乘 sceneFade 与舞台同进同退）。
    _paintConfetti(canvas, size, p, baseC, scrim, sceneFade);
    _paintDustBurst(canvas, size, p, baseC, sceneFade);
    for (var i = 0; i < celebrationShotCount; i++) {
      _paintShot(canvas, size, p, i, baseC, sceneFade);
    }
  }

  ChristmasLook _look() {
    if (identical(palette, kChristmasFestive)) return ChristmasLook.festive;
    if (identical(palette, kChristmasPlayful)) return ChristmasLook.playful;
    return ChristmasLook.frost;
  }

  void _paintStageSky(
    Canvas canvas,
    Size size,
    double p,
    double fade,
    OrnamentColors c,
  ) {
    if (fade <= 0.01) return;
    final double w = size.width;
    final double h = size.height;
    final Color aurora = switch (_look()) {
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
        strokePaint(aurora.withValues(alpha: (0.10 - i * 0.02) * fade),
            24.0 - i * 4),
      );
      canvas.drawPath(
        ribbon,
        strokePaint(aurora.withValues(alpha: (0.17 - i * 0.03) * fade),
            6.0 - i),
      );
    }
    // 星点：16 颗确定性分布（黄金比散列），部分闪烁、大的画十字星芒。
    const int count = 16;
    for (var k = 0; k < count; k++) {
      final double fx = 0.05 + 0.90 * ((k * 0.6180339) % 1.0);
      final double fy = 0.05 + 0.66 * ((k * 0.381966) % 1.0);
      final Offset pt = Offset(w * fx, h * fy);
      final bool big = k % 3 == 0;
      final double r = big ? 1.9 : 0.9 + (k % 4) * 0.25;
      final double twinkle =
          0.72 + 0.28 * math.sin(p * 34 + k * 1.7);
      final double alpha = (big ? 0.80 : 0.55) * fade * twinkle;
      if (big) {
        final Paint stroke = strokePaint(c.frost.withValues(alpha: alpha), 1.0);
        canvas.drawLine(
            pt - Offset(r * 1.8, 0), pt + Offset(r * 1.8, 0), stroke);
        canvas.drawLine(
            pt - Offset(0, r * 1.8), pt + Offset(0, r * 1.8), stroke);
      }
      canvas.drawCircle(pt, r * 0.62, fillPaint(c.frost.withValues(alpha: alpha)));
    }
  }

  void _paintStageGround(
    Canvas canvas,
    Size size,
    double gy,
    double lift,
    double fade,
    OrnamentColors c, {
    required bool showFar,
  }) {
    final double w = size.width;
    final double h = size.height;
    canvas.save();
    canvas.translate(0, (1 - lift) * 0.16 * h);
    final Color bg = palette.bgDark.withValues(alpha: fade);
    final Color far = Color.lerp(c.pineDeep, bg, 0.44)!;
    if (showFar) {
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
        paintMiniPine(canvas, Offset(w * fx, gy + 2), 46 * k, far, c,
            snowAlpha: 0.30);
      }
    }
    final Color snowBody =
        Color.lerp(palette.snowDark, palette.bgDark, 0.62)!.withValues(alpha: fade);
    final Color snowFar =
        Color.lerp(palette.snowDark, palette.bgDark, 0.48)!.withValues(alpha: fade);
    final Color snowHi = palette.snowDark.withValues(alpha: fade);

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
    canvas.drawPath(ridge, strokePaint(snowHi.withValues(alpha: 0.50 * fade), 1.4));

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
        driftTop, strokePaint(snowHi.withValues(alpha: 0.22 * fade), 1.2));
    canvas.restore();
  }

  void _paintTreesAndFriends(
    Canvas canvas,
    Size size,
    double p,
    OrnamentColors c,
    CelebrationStageLayout lay,
  ) {
    final double w = size.width;
    final double h = size.height;

    // 小松树（竖屏且够宽）：居中靠下、两棵主树之间，比主树矮一半。
    if (lay.smallPine) {
      final double e = celebrationPineEnter(p);
      if (e > 0) {
        final double sc = 0.72 + 0.28 * celebrationEaseOutBack(e);
        final Offset b = Offset(w * 0.5, h * 0.88);
        canvas.save();
        canvas.translate(b.dx, b.dy);
        canvas.scale(sc, sc);
        canvas.translate(-b.dx, -b.dy);
        final Color body = Color.lerp(c.pineDeep, c.pine, 0.30)!;
        paintMiniPine(canvas, b, lay.pineH, body, c, snowAlpha: 0.55);
        canvas.restore();
      }
    }

    // 两棵主圣诞树（左大右小）+ 树脚礼盒。
    for (var i = 0; i < celebrationTreeCount; i++) {
      final double e = celebrationTreeEnter(p, i);
      if (e <= 0) continue;
      final double sc = 0.72 + 0.28 * celebrationEaseOutBack(e);
      final Offset base =
          Offset(i == 0 ? lay.treeLeftX : lay.treeRightX, lay.baseY);
      final double height = i == 0 ? lay.treeH : lay.rightTreeH;
      canvas.save();
      canvas.translate(base.dx, base.dy);
      canvas.scale(sc, sc);
      canvas.translate(-base.dx, -base.dy);
      paintHeroTree(
        canvas,
        base,
        height,
        c,
        goldRibbon: true,
        berryBaubles: true,
        starR: math.max(6.5, height * 0.066),
      );
      canvas.restore();

      final double gs = (0.13 * height).clamp(10.0, 22.0);
      final List<(Offset, double, bool)> gifts = <(Offset, double, bool)>[
        (base + Offset(-0.24 * height, 0.03 * height), gs, false),
        (base + Offset(0.22 * height, 0.05 * height), gs * 0.78, true),
      ];
      for (var g = 0; g < gifts.length; g++) {
        final int idx = i * 2 + g;
        final double ge = celebrationGiftEnter(p, idx);
        if (ge <= 0) continue;
        final double gsc = 0.5 + 0.5 * celebrationEaseOutBack(ge);
        final (Offset gc, double sz, bool pineGhost) = gifts[g];
        canvas.save();
        canvas.translate(gc.dx, gc.dy);
        canvas.scale(gsc, gsc);
        canvas.translate(-gc.dx, -gc.dy);
        drawGift(canvas, gc, sz, pineGhost ? c.ghost(c.pine, 0.55, 1.0) : c);
        canvas.restore();
      }
    }

    // 雪人：横屏站在左树外侧的雪地上，竖屏站在画面底部正中（小松树前）。
    if (lay.snowman) {
      final double e = celebrationSnowmanEnter(p);
      if (e > 0) {
        final double sc =
            lay.snowmanScale * (0.72 + 0.28 * celebrationEaseOutBack(e));
        final Offset b = lay.snowmanBase;
        canvas.save();
        canvas.translate(b.dx, b.dy);
        canvas.scale(sc, sc);
        paintSnowman(canvas, Offset.zero, c);
        canvas.restore();
      }
    }
  }

  void _paintSnowfall(
    Canvas canvas,
    Size size,
    double p,
    double fade,
    OrnamentColors c,
  ) {
    if (fade <= 0.01) return;
    final double w = size.width;
    final double h = size.height;
    final double u = math.min(w, h);
    const int count = 24;
    for (var k = 0; k < count; k++) {
      final double seed = (k * 0.6180339) % 1.0;
      final double speed = 0.55 + 0.35 * ((k * 0.27) % 1.0);
      final double fy = ((k * 0.731 + p * speed) % 1.0);
      final double x = w * ((seed + 0.11) % 1.0) +
          math.sin((p * 2.2 + seed) * 2 * math.pi) * 0.018 * w;
      final double r = (1.0 + 0.05 * u).clamp(1.1, 2.4).toDouble();
      canvas.drawCircle(
          Offset(x, h * fy),
          r,
          fillPaint(c.snowHi.withValues(alpha: 0.70 * fade)));
    }
  }

  void _paintShot(
    Canvas canvas,
    Size size,
    double p,
    int shot,
    OrnamentColors c,
    double fade,
  ) {
    final double local = celebrationShotLocal(p, shot);
    if (local <= 0 || local >= 1) return;
    final Offset origin = Offset(
      size.width * celebrationShotOrigins[shot].dx,
      size.height * celebrationShotOrigins[shot].dy,
    );
    final double unit = math.min(size.width, size.height);
    final double radius = (unit * 0.22).clamp(42.0, 118.0);
    final Color tint = switch (shot % 6) {
      0 => c.goldHi,
      1 => c.berryHi,
      2 => c.pineTip,
      3 => c.frost,
      4 => c.baubleHi,
      _ => c.berry,
    };

    // 升空：一颗拖着短尾的亮点从爆点下方升上来。
    if (local < celebrationRocketRise) {
      final double k = local / celebrationRocketRise;
      final double ease = celebrationEaseOutCubic(k);
      final Offset head = offsetLerp(
          origin + Offset(0, radius * 0.75), origin, ease);
      final Paint trail = strokePaint(
          tint.withValues(alpha: 0.55 * (0.4 + 0.6 * k) * fade), 2.0);
      canvas.drawLine(head + Offset(0, 16), head, trail);
      canvas.drawCircle(
        head,
        4.4,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              c.frost.withValues(alpha: 0.95 * fade),
              tint.withValues(alpha: 0.55 * fade),
              tint.withValues(alpha: 0.0),
            ],
            stops: const <double>[0.0, 0.4, 1.0],
          ).createShader(Rect.fromCircle(center: head, radius: 9)),
      );
      return;
    }

    // 爆开。
    final double bu = (local - celebrationRocketRise) /
        (1 - celebrationRocketRise);
    const int particles = 16;
    final double fadeOut = math.pow(1 - bu, 1.35).toDouble();
    final double popIn = celebrationRamp(bu, 0.0, 0.08);

    // 爆心的一闪。
    final double burstFlash =
        celebrationRamp(bu, 0.0, 0.10) * (1 - celebrationRamp(bu, 0.10, 0.42));
    if (burstFlash > 0 && fade > 0.01) {
      canvas.drawCircle(
        origin,
        radius * (0.35 + 0.30 * burstFlash),
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              c.frost.withValues(alpha: 0.85 * burstFlash * fade),
              tint.withValues(alpha: 0.42 * burstFlash * fade),
              tint.withValues(alpha: 0.0),
            ],
            stops: const <double>[0.0, 0.35, 1.0],
          ).createShader(Rect.fromCircle(
              center: origin, radius: radius * (0.35 + 0.30 * burstFlash))),
      );
    }

    final double alpha = fadeOut * popIn * fade;
    if (alpha <= 0.01) return;
    final double dot = (unit / 420).clamp(1.3, 2.6);
    for (var j = 0; j < particles; j++) {
      final Offset pt = celebrationBurstPoint(
        origin: origin,
        shot: shot,
        particle: j,
        particles: particles,
        local: bu,
        radius: radius,
      );
      // 余烬拖尾：稍早一点的位置，更淡。
      if (bu > 0.18) {
        final Offset tail = celebrationBurstPoint(
          origin: origin,
          shot: shot,
          particle: j,
          particles: particles,
          local: bu * 0.84,
          radius: radius,
        );
        canvas.drawLine(
          tail,
          pt,
          strokePaint(tint.withValues(alpha: alpha * 0.28), dot * 0.8),
        );
      }
      final double r = dot * (j.isEven ? 1.35 : 1.0);
      canvas.drawCircle(
        pt,
        r * 2.6,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              tint.withValues(alpha: alpha * 0.46),
              tint.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: pt, radius: r * 2.6)),
      );
      canvas.drawCircle(
        pt,
        r,
        fillPaint(Color.lerp(tint, c.snowHi, 0.30)!.withValues(alpha: alpha)),
      );
      if (j % 5 == 0) {
        // 每隔几颗给一颗四芒星。
        final Paint sp =
            strokePaint(c.frost.withValues(alpha: alpha * 0.85), 1.1);
        canvas.drawLine(pt - Offset(r * 3.2, 0), pt + Offset(r * 3.2, 0), sp);
        canvas.drawLine(pt - Offset(0, r * 3.2), pt + Offset(0, r * 3.2), sp);
      }
    }
  }

  void _paintConfetti(
    Canvas canvas,
    Size size,
    double p,
    OrnamentColors c,
    double scrim,
    double fade,
  ) {
    if (scrim <= 0 || fade <= 0.01) return;
    final List<Color> colors = <Color>[
      c.goldHi,
      c.berryHi,
      c.pineTip,
      c.frost,
      c.baubleHi,
    ];
    const int pieces = 18;
    for (var k = 0; k < pieces; k++) {
      final double f1 = (k * 0.6180339) % 1.0;
      final double f2 = (k * 0.3819660 + 0.13) % 1.0;
      final double delay = 0.06 + f2 * 0.30;
      final double ct = ((p - delay) / 0.62).clamp(0.0, 1.0);
      if (ct <= 0 || ct >= 1) continue;
      final double x0 = size.width * (0.04 + 0.92 * f1);
      final double x =
          x0 + math.sin(ct * 5.2 + k * 1.3) * size.width * 0.045;
      final double y =
          -AppTokens.space2xl + (size.height + AppTokens.space3xl) * ct;
      final double alpha =
          (ct > 0.82 ? (1 - ct) / 0.18 : 1.0) * scrim * fade;
      if (alpha <= 0.01) continue;
      final double rot = k * 0.9 + ct * (5.0 + (k % 3) * 1.4);
      final double flip = math.cos(rot * 1.7);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rot);
      canvas.scale(1.0, 0.25 + 0.75 * flip.abs());
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: 6.4,
            height: 3.4,
          ),
          const Radius.circular(AppTokens.radiusHair),
        ),
        fillPaint(colors[k % colors.length].withValues(alpha: alpha * 0.9)),
      );
      canvas.restore();
    }
  }

  void _paintDustBurst(
    Canvas canvas,
    Size size,
    double p,
    OrnamentColors c,
    double fade,
  ) {
    final double u = ((p - 0.08) / 0.62).clamp(0.0, 1.0);
    if (u <= 0 || u >= 1 || fade <= 0.01) return;
    final double ease = 1 - math.pow(1 - u, 3).toDouble();
    final double alpha = math.pow(1 - u, 1.25).toDouble() * fade;
    final Offset center = Offset(size.width * 0.5, size.height * 0.44);
    final double reach = math.min(size.width, size.height) * 0.62;
    const int count = 26;
    for (var k = 0; k < count; k++) {
      final double a = k * _goldenAngle + 0.4;
      final double ring = 0.32 + (k % 5) * 0.16;
      final double r = reach * ring * ease;
      final Offset pt = center +
          Offset(math.cos(a) * r, math.sin(a) * r + 34 * u * u);
      final bool gold = k.isEven;
      final Color tint = gold ? c.goldHi : c.frost;
      final double rad = gold ? 2.2 : 1.7;
      canvas.drawCircle(
        pt,
        rad * 2.4,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              tint.withValues(alpha: alpha * 0.50),
              tint.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: pt, radius: rad * 2.4)),
      );
      canvas.drawCircle(
          pt, rad, fillPaint(tint.withValues(alpha: alpha * 0.92)));
      if (k % 6 == 0) {
        final Paint sp = strokePaint(
            c.snowHi.withValues(alpha: alpha * 0.8), 1.0);
        canvas.drawLine(pt - Offset(5, 0), pt + Offset(5, 0), sp);
        canvas.drawLine(pt - Offset(0, 5), pt + Offset(0, 5), sp);
      }
    }
  }

  @override
  bool shouldRepaint(covariant ChristmasCelebrationPainter old) =>
      old.progress != progress || old.palette != palette;
}

/// 两个点之间按 [t] 插值（[Offset.lerp] 的空安全包装，便于画升空尾迹）。
Offset offsetLerp(Offset a, Offset b, double t) => Offset.lerp(a, b, t)!;
