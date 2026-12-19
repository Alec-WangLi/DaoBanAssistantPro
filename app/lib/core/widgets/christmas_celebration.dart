// app/lib/core/widgets/christmas_celebration.dart
//
// 打开「圣诞外观」那一刻的全屏一次性过场（v0.14.31）：烟花 + 弹性弹入的
// 「圣诞快乐」贺卡 + 雪花金尘爆散 + 彩纸。总时长一条令牌 `AppTokens.durCelebration`。
//
// 接法：
//   · 根 `ShiftAssistantApp.builder` 在 `child` 之上叠一层 `ChristmasCelebrationLayer`
//     （`IgnorePointer`：不挡任何点击，不新增路由，不进返回栈）；
//   · `SupporterScreen` 的圣诞外观开关从关拨到开时把
//     `christmasCelebrationTickProvider` +1；层里 `ref.listen` 收到就播一遍，
//     播完自己卸载（idle 时零节点、零像素、零帧回调）。
//
// 规矩：
//   · `disableAnimations`（系统移除动画）→ 整层不播（不是压成静止帧：过场没有信息量，
//     直接切主题）；从开拨到关不播；已经关着时什么都不播；
//   · 颜色只从 `ChristmasPalette` + `OrnamentColors` 派生，不写色值字面量（D1）；
//     字号 / 圆角 / 时长只用角色令牌；
//   · 画面是 `progress` 0..1 的**纯函数**（`ChristmasCelebrationPainter` +
//     `ChristmasCelebrationView`）—— 工装能截任意进度帧，用例能钉时间轴；
//   · 触觉只在「第一发烟花上天」时来一记 `Haptics.commit()`（动作落实），不是每发都震；
//   · 不用 `MaskFilter.blur` / `saveLayer`：光晕靠径向渐变。
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens.dart';
import '../haptics.dart';
import '../l10n.dart';
import 'seasonal_ornament_art.dart';

/// 过场播放的触发器：`SupporterScreen` 把圣诞外观从关拨到开时 +1。
final StateProvider<int> christmasCelebrationTickProvider =
    StateProvider<int>((Ref ref) => 0);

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
double _ramp(double t, double a, double b) =>
    ((t - a) / (b - a)).clamp(0.0, 1.0);

/// easeOutCubic。
double _easeOutCubic(double t) =>
    1 - math.pow(1 - t.clamp(0.0, 1.0), 3).toDouble();

/// easeOutBack：弹性入场（略微冲过 1 再回落）。
double _easeOutBack(double t) {
  final double u = t.clamp(0.0, 1.0);
  const double c1 = 1.70158;
  const double c3 = c1 + 1;
  final double x = u - 1;
  return 1 + c3 * x * x * x + c1 * x * x;
}

// ── 画面 ────────────────────────────────────────────────────────────────────

/// 过场的纯画面（无状态、无 Ticker）：给 [progress]（0..1）就画那一帧。
class ChristmasCelebrationView extends StatelessWidget {
  const ChristmasCelebrationView({
    super.key,
    required this.progress,
    this.palette,
  });

  final double progress;
  final ChristmasPalette? palette;

  @override
  Widget build(BuildContext context) {
    final ChristmasPalette? p = palette ?? AppTokens.christmasPalette;
    if (p == null) return const SizedBox.shrink();
    final double t = progress.clamp(0.0, 1.0);
    final OrnamentColors c = OrnamentColors(p, isDark: true);

    // 贺卡：0.10 起弹入（easeOutBack），0.84 后退场。
    final double enter = _ramp(t, 0.10, 0.30);
    final double exit = 1 - _ramp(t, 0.84, 1.0);
    final double cardFade = math.min(_ramp(t, 0.08, 0.20), exit);
    final double cardScale = 0.72 + 0.28 * _easeOutBack(enter);
    // 右上「12·25」金胶囊稍晚一拍落位。
    final double dateEnter = _ramp(t, 0.16, 0.32);
    final double dateFade = math.min(dateEnter, exit);

    final Widget card = Container(
      key: const Key('christmas-celebration-card'),
      constraints: const BoxConstraints(maxWidth: 320),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space2xl,
        vertical: AppTokens.spaceXl,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTokens.radiusXL),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color.lerp(p.bgDark, Colors.black, 0.20)!.withValues(alpha: 0.92),
            Color.lerp(p.blobDark, p.bgDark, 0.28)!.withValues(alpha: 0.90),
          ],
        ),
        border: Border.all(
          color: c.gold.withValues(alpha: 0.72),
          width: 1.2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: c.gold.withValues(alpha: 0.24),
            blurRadius: 28,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            L10n.t('圣诞限定外观', 'CHRISTMAS LOOK'),
            textAlign: TextAlign.center,
            style: AppTokens.microStrong.copyWith(
              color: c.goldHi,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Text(
            L10n.t('圣诞快乐', 'Merry Christmas'),
            key: const Key('christmas-celebration-title'),
            textAlign: TextAlign.center,
            style: AppTokens.pageTitle.copyWith(
              color: p.sceneText,
              shadows: <Shadow>[
                Shadow(
                  color: c.gold.withValues(alpha: 0.45),
                  blurRadius: 12,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Text(
            L10n.t('愿这个冬天，班表都顺', 'May your winter shifts be kind'),
            key: const Key('christmas-celebration-subtitle'),
            textAlign: TextAlign.center,
            style: AppTokens.rowSecondary.copyWith(
              color: p.sceneText.withValues(alpha: 0.86),
            ),
          ),
        ],
      ),
    );

    final Widget datePill = Container(
      key: const Key('christmas-celebration-date'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.spaceMd,
        vertical: AppTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: c.gold.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(AppTokens.radiusM),
        border: Border.all(
          color: c.goldHi.withValues(alpha: 0.72),
          width: 1,
        ),
      ),
      child: Text(
        '12·25',
        style: AppTokens.microStrong.copyWith(
          color: c.goldHi,
          letterSpacing: 0.8,
        ),
      ),
    );

    // 过场层挂在根 Navigator 之上，没有 `Material` 祖先：不显式垫一层
    // `DefaultTextStyle` 的话会继承到「无 Material」的黄色下划线兜底样式，
    // 字体族也丢了（测试工装里会退成 Ahem 方块）。
    final TextStyle base = (Theme.of(context).textTheme.bodyMedium ??
            AppTokens.rowPrimary)
        .merge(AppTokens.rowPrimary.copyWith(color: p.sceneText));
    return DefaultTextStyle(
      style: base,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          CustomPaint(
            key: const Key('christmas-celebration-paint'),
            painter: ChristmasCelebrationPainter(progress: t, palette: p),
          ),
          Positioned(
            top: AppTokens.spaceXl,
            right: AppTokens.spaceXl,
            child: Opacity(
              opacity: dateFade,
              child: Transform.translate(
                offset: Offset(0, -AppTokens.spaceSm * (1 - dateEnter)),
                child: datePill,
              ),
            ),
          ),
          Center(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppTokens.spaceXl),
              child: Opacity(
                opacity: cardFade,
                child: Transform.scale(scale: cardScale, child: card),
              ),
            ),
          ),
        ],
      ),
    );
  }

}

/// 烟花 / 金尘 / 彩纸 / 暗角：`progress` 0..1 的纯函数。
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
    final OrnamentColors c = OrnamentColors(palette, isDark: true);

    // ① 暗幕 + 暖金中心光 + 开场闪白（0.86 后整体退场）。
    final double scrim = math.min(_ramp(p, 0.0, 0.07), 1 - _ramp(p, 0.86, 1.0));
    final double flash = p < 0.08
        ? p / 0.08
        : (p < 0.34 ? 1 - (p - 0.08) / 0.26 : 0.0);
    if (scrim > 0) {
      final Rect full = Offset.zero & size;
      canvas.drawRect(
        full,
        Paint()
          ..color = Color.lerp(palette.bgDark, Colors.black, 0.30)!
              .withValues(alpha: 0.46 * scrim),
      );
      final Offset mid = Offset(w * 0.5, h * 0.44);
      final double gr = math.max(w, h) * 0.62;
      canvas.drawCircle(
        mid,
        gr,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              c.gold.withValues(alpha: (0.20 + 0.24 * flash) * scrim),
              c.gold.withValues(alpha: 0.06 * scrim),
              c.gold.withValues(alpha: 0.0),
            ],
            stops: const <double>[0.0, 0.46, 1.0],
          ).createShader(Rect.fromCircle(center: mid, radius: gr)),
      );
    }

    // ② 彩纸（先画，压在烟花下面）。
    _paintConfetti(canvas, size, p, c, scrim);

    // ③ 从贺卡中心爆散的金尘 + 雪粒。
    _paintDustBurst(canvas, size, p, c);

    // ④ 六发烟花：错峰升空 → 爆开 → 余烬熄灭。
    for (var i = 0; i < celebrationShotCount; i++) {
      _paintShot(canvas, size, p, i, c);
    }
  }

  void _paintShot(
    Canvas canvas,
    Size size,
    double p,
    int shot,
    OrnamentColors c,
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
      final double ease = _easeOutCubic(k);
      final Offset head = offsetLerp(
          origin + Offset(0, radius * 0.75), origin, ease);
      final Paint trail = strokePaint(
          tint.withValues(alpha: 0.55 * (0.4 + 0.6 * k)), 2.0);
      canvas.drawLine(head + Offset(0, 16), head, trail);
      canvas.drawCircle(
        head,
        4.4,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              c.frost.withValues(alpha: 0.95),
              tint.withValues(alpha: 0.55),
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
    final double popIn = _ramp(bu, 0.0, 0.08);

    // 爆心的一闪。
    final double burstFlash = _ramp(bu, 0.0, 0.10) * (1 - _ramp(bu, 0.10, 0.42));
    if (burstFlash > 0) {
      canvas.drawCircle(
        origin,
        radius * (0.35 + 0.30 * burstFlash),
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              c.frost.withValues(alpha: 0.85 * burstFlash),
              tint.withValues(alpha: 0.42 * burstFlash),
              tint.withValues(alpha: 0.0),
            ],
            stops: const <double>[0.0, 0.35, 1.0],
          ).createShader(Rect.fromCircle(
              center: origin, radius: radius * (0.35 + 0.30 * burstFlash))),
      );
    }

    final double alpha = fadeOut * popIn;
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
  ) {
    if (scrim <= 0) return;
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
      final double alpha = (ct > 0.82 ? (1 - ct) / 0.18 : 1.0) * scrim;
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
  ) {
    final double u = ((p - 0.08) / 0.62).clamp(0.0, 1.0);
    if (u <= 0 || u >= 1) return;
    final double ease = 1 - math.pow(1 - u, 3).toDouble();
    final double alpha = math.pow(1 - u, 1.25).toDouble();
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

/// 会自己播的一遍过场：进场 `forward()`，播完回调 [onCompleted]。
class ChristmasCelebration extends StatefulWidget {
  const ChristmasCelebration({super.key, this.onCompleted});

  final VoidCallback? onCompleted;

  @override
  State<ChristmasCelebration> createState() => _ChristmasCelebrationState();
}

class _ChristmasCelebrationState extends State<ChristmasCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppTokens.durCelebration,
  );

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed) {
        widget.onCompleted?.call();
      }
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) =>
            ChristmasCelebrationView(progress: _controller.value),
      ),
    );
  }
}

/// 根部常驻的薄层：idle 时零节点；`christmasCelebrationTickProvider` 递增就播一遍，
/// 播完卸载。`disableAnimations` 或没开圣诞外观时不播。
class ChristmasCelebrationLayer extends ConsumerStatefulWidget {
  const ChristmasCelebrationLayer({super.key});

  @override
  ConsumerState<ChristmasCelebrationLayer> createState() =>
      _ChristmasCelebrationLayerState();
}

class _ChristmasCelebrationLayerState
    extends ConsumerState<ChristmasCelebrationLayer> {
  bool _playing = false;
  int _playId = 0;

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(christmasCelebrationTickProvider, (int? prev, int next) {
      if (next == (prev ?? 0)) return;
      // 关着圣诞外观（palette == null）不播。
      if (AppTokens.christmasPalette == null) return;
      // 系统「移除动画」整层不播 —— 过场没有信息量，直接让主题切完就好。
      if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return;
      if (!mounted) return;
      // 第一发烟花上天：动作落实一记 commit（只此一下，不是每发都震）。
      Haptics.commit();
      setState(() {
        _playId++;
        _playing = true;
      });
    });

    if (!_playing) return const SizedBox.shrink();
    return IgnorePointer(
      child: ChristmasCelebration(
        key: ValueKey<int>(_playId),
        onCompleted: () {
          if (!mounted) return;
          setState(() => _playing = false);
        },
      ),
    );
  }
}
