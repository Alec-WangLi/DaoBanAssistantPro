// app/lib/core/theme/christmas_snow.dart
//
// 圣诞档日历页的落雪层（v0.14.29）。
//
// 为什么从 `animated_background.dart` 拆出来、还要自己一条 Ticker：
//   · v0.14.16 的雪与光晕共用同一条 340ms `Timer.periodic` —— 每步只挪 2~3dp，
//     看起来一帧一帧的；`t` 每 26 秒从 1 回到 0 时，`t * speed % 1` 还会让每颗雪
//     瞬移一截。
//   · 光晕那条低频定时器不能改（`glow_layer_test` / `calendar_liquid_test` 盯着
//     「光晕 340ms 一步」「拖动时停」），所以雪独立出来：按屏幕刷新率逐帧走，
//     时间是**单调累计**的秒数（无回绕），位置是 `t` 的纯函数 → 帧率无关。
//   · 雪层有自己的 `RepaintBoundary`，用 `CustomPainter(repaint:)` 驱动 —— 每帧
//     只重画雪自己，不 setState、不牵连整页。
//   · 每颗雪不再每帧建 `MaskFilter.blur`：预烘一张 64×64 柔光雪片（按颜色缓存），
//     一帧用一次 `drawRawAtlas` 把全部雪片画完。
//
// 三条「该停就停」：
//   · `MediaQuery.disableAnimations`：画一幅静止雪，不建 Ticker；
//   · App 退后台（`appInBackground()`）：停表，回前台从原处续上；
//   · 省电档（`glassBlurDisabled`；`freezeWhenBlurDisabled` 为真时）与光晕一起停。
// 拖动 / 换月只停光晕（`FlowingBackground.pauseWhen`）—— 雪不是 340ms 脉冲，
// 没有那种单帧尖峰，继续落着更自然。
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../design_tokens.dart';
import '../glass/glass.dart';
import '../lifecycle.dart';

/// 雪片贴图边长（像素）。64 足够装下柔光外晕，放大后仍然柔。
const double _spriteSide = 64;

/// 雪片贴图的半边。
const double _spriteHalf = _spriteSide / 2;

/// 雪片绘制直径 = 芯半径 × 这个倍率（外晕半径 2.5r，与旧版 2.4r 的外晕同量级）。
const double _spriteScale = 5.0;

/// 下落取模时上下各留的余量（最大雪片半宽 = 2.8 × 2.5 = 7dp）。
const double _verticalMargin = 8.0;

/// 预烘的柔光雪片（外晕 + 芯），按颜色缓存一份。
///
/// 不放进 State 手动 dispose：颜色只有明暗两个变体，缓存住就能跨页面、
/// 跨重建复用；每张 64×64 约 16 KB。
final Map<int, ui.Image> _spriteCache = <int, ui.Image>{};

ui.Image _snowSpriteFor(Color color) {
  final int key = color.toARGB32();
  return _spriteCache.putIfAbsent(key, () {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Rect rect =
        Rect.fromLTWH(0, 0, _spriteSide, _spriteSide);
    final Canvas canvas = Canvas(recorder, rect);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            color.withValues(alpha: 1.0),
            color.withValues(alpha: 0.55),
            color.withValues(alpha: 0.24),
            color.withValues(alpha: 0.07),
            color.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.16, 0.36, 0.65, 1.0],
        ).createShader(rect),
    );
    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = picture.toImageSync(_spriteSide.round(), _spriteSide.round());
    picture.dispose();
    return image;
  });
}

/// 圣诞档落雪层。调色板为 null 时不构建（由宿主判 `AppTokens.christmasPalette`）。
class ChristmasSnow extends StatefulWidget {
  const ChristmasSnow({
    super.key,
    required this.palette,
    required this.isDark,
    this.freezeWhenBlurDisabled = true,
  });

  final ChristmasPalette palette;
  final bool isDark;

  /// 省电档（`glassBlurDisabled`）时是否冻结 —— 与光晕同一个开关。
  final bool freezeWhenBlurDisabled;

  @override
  State<ChristmasSnow> createState() => _ChristmasSnowState();
}

class _ChristmasSnowState extends State<ChristmasSnow>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _SnowClock _clock = _SnowClock();
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastElapsed = Duration.zero;
  bool _disableAnimations = false;
  bool _tickerModeEnabled = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    glassBlurDisabled.addListener(_syncRun);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _tickerModeEnabled = TickerMode.valuesOf(context).enabled;
    _syncRun();
  }

  @override
  void didUpdateWidget(ChristmasSnow old) {
    super.didUpdateWidget(old);
    _syncRun();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _syncRun();

  bool get _shouldRun =>
      !_disableAnimations &&
      _tickerModeEnabled &&
      !appInBackground() &&
      !(widget.freezeWhenBlurDisabled && glassBlurDisabled.value);

  void _syncRun() {
    if (_shouldRun) {
      if (!_ticker.isActive) {
        // 每次启动 Ticker 的第一帧 elapsed 恒为 0；把它当新的起点，暂停前
        // 已经累计的时间留在 `_clock` 里 —— 恢复时不跳。
        _lastElapsed = Duration.zero;
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    final Duration dt = elapsed - _lastElapsed;
    _lastElapsed = elapsed;
    if (dt <= Duration.zero) return;
    _clock.advance(dt);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    glassBlurDisabled.removeListener(_syncRun);
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color color =
        widget.isDark ? widget.palette.snowDark : widget.palette.snowLight;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          key: const Key('christmas-snow'),
          painter: _SnowPainter(
            clock: _clock,
            image: _snowSpriteFor(color),
            palette: widget.palette,
          ),
        ),
      ),
    );
  }
}

/// 雪的时间轴（单调累计）。每帧 `advance` 后通知 `CustomPainter` 重绘自己。
class _SnowClock extends ChangeNotifier {
  Duration _time = Duration.zero;

  Duration get time => _time;

  void advance(Duration dt) {
    _time += dt;
    notifyListeners();
  }
}

class _Flake {
  const _Flake({
    required this.x,
    required this.startY,
    required this.speed,
    required this.radius,
    required this.sway,
    required this.swayFreq,
    required this.swayPhase,
    required this.twinkleFreq,
    required this.twinklePhase,
    required this.alpha,
  });

  /// 横向基准位置（0..1，占屏宽的比例）。
  final double x;

  /// 纵向起始相位（0..1）—— 与 [speed] 一起决定 t=0 时落在哪。
  final double startY;

  /// 下落速度（dp/s）。
  final double speed;

  /// 芯半径（dp）。
  final double radius;

  /// 横摆幅度（dp）。
  final double sway;

  /// 横摆角频率（rad/s）。
  final double swayFreq;
  final double swayPhase;

  /// 闪烁角频率（rad/s）。
  final double twinkleFreq;
  final double twinklePhase;

  /// 相对 `palette.snowAlpha` 的透明度系数（分层景深用）。
  final double alpha;
}

/// 三层景深：远 9 小慢淡 / 中 6 / 近 3 大快亮，共 18 颗。
///
/// 全部由低差异序列（黄金比一族）展开 —— 不随 `i` 规则成网格，也不用随机数，
/// 每次启动同一个画面。
List<_Flake> _buildFlakes() {
  final List<_Flake> out = <_Flake>[];
  void layer(
    int count, {
    required double rMin,
    required double rMax,
    required double sMin,
    required double sMax,
    required double swMin,
    required double swMax,
    required double aMin,
    required double aMax,
  }) {
    for (var j = 0; j < count; j++) {
      final int i = out.length;
      final double f = (i * 0.61803398875) % 1.0;
      final double g = ((i + 1) * 0.75487766625) % 1.0;
      final double h = ((i + 2) * 0.56984029099) % 1.0;
      out.add(_Flake(
        x: 0.04 + f * 0.92,
        startY: g,
        speed: sMin + (sMax - sMin) * h,
        radius: rMin + (rMax - rMin) * g,
        sway: swMin + (swMax - swMin) * f,
        swayFreq: 0.22 + 0.20 * h,
        swayPhase: g * math.pi * 2,
        twinkleFreq: 0.55 + 0.45 * f,
        twinklePhase: h * math.pi * 2,
        alpha: aMin + (aMax - aMin) * h,
      ));
    }
  }

  layer(9,
      rMin: 1.0,
      rMax: 1.5,
      sMin: 10,
      sMax: 16,
      swMin: 3,
      swMax: 6,
      aMin: 0.58,
      aMax: 0.76);
  layer(6,
      rMin: 1.6,
      rMax: 2.0,
      sMin: 20,
      sMax: 27,
      swMin: 6,
      swMax: 10,
      aMin: 0.76,
      aMax: 0.90);
  layer(3,
      rMin: 2.3,
      rMax: 2.8,
      sMin: 34,
      sMax: 43,
      swMin: 10,
      swMax: 14,
      aMin: 0.90,
      aMax: 1.0);
  return out;
}

final List<_Flake> _flakes = _buildFlakes();

Offset _flakeOffset(_Flake f, double t, Size size) {
  final double span = size.height + 2 * _verticalMargin;
  final double y =
      ((f.startY * span + t * f.speed) % span) - _verticalMargin;
  final double x =
      f.x * size.width + math.sin(t * f.swayFreq + f.swayPhase) * f.sway;
  return Offset(x, y);
}

class _SnowPainter extends CustomPainter {
  _SnowPainter({
    required this.clock,
    required this.image,
    required this.palette,
  }) : super(repaint: clock) {
    _rects = Float32List(_flakes.length * 4);
    for (var i = 0; i < _flakes.length; i++) {
      _rects[i * 4] = 0;
      _rects[i * 4 + 1] = 0;
      _rects[i * 4 + 2] = _spriteSide;
      _rects[i * 4 + 3] = _spriteSide;
    }
    _transforms = Float32List(_flakes.length * 4);
    _colors = Int32List(_flakes.length);
  }

  final _SnowClock clock;
  final ui.Image image;
  final ChristmasPalette palette;

  late final Float32List _rects;
  late final Float32List _transforms;
  late final Int32List _colors;

  @visibleForTesting
  double get debugTimeSeconds =>
      clock.time.inMicroseconds / Duration.microsecondsPerSecond;

  @visibleForTesting
  int get debugFlakeCount => _flakes.length;

  @visibleForTesting
  Offset debugFlakePosition(int index, Size size) =>
      _flakeOffset(_flakes[index], debugTimeSeconds, size);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || palette.snowAlpha <= 0) return;
    final double t = debugTimeSeconds;
    for (var i = 0; i < _flakes.length; i++) {
      final _Flake f = _flakes[i];
      final Offset p = _flakeOffset(f, t, size);
      final double scale = (f.radius * _spriteScale) / _spriteSide;
      // 雪片径向对称：RSTransform 只需要缩放 + 平移（scos = scale, ssin = 0）。
      _transforms[i * 4] = scale;
      _transforms[i * 4 + 1] = 0;
      _transforms[i * 4 + 2] = p.dx - scale * _spriteHalf;
      _transforms[i * 4 + 3] = p.dy - scale * _spriteHalf;

      final double twinkle = 0.68 +
          0.32 * (0.5 + 0.5 * math.sin(t * f.twinkleFreq + f.twinklePhase));
      final double alpha =
          (palette.snowAlpha * f.alpha * twinkle).clamp(0.0, 1.0);
      // `BlendMode.srcIn` 下只有色值的 alpha 有用（dart:ui drawRawAtlas 文档示例）。
      _colors[i] = (alpha * 255).round() << 24;
    }
    canvas.drawRawAtlas(
      image,
      _transforms,
      _rects,
      _colors,
      BlendMode.srcIn,
      null,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(covariant _SnowPainter old) =>
      old.image != image || old.palette != palette;
}
