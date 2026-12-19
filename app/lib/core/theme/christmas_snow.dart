// app/lib/core/theme/christmas_snow.dart
//
// 圣诞档日历页的落雪层（v0.14.29 起独立驱动；v0.14.30 换三格图集 + 自转）。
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
//   · 每颗雪不再每帧建 `MaskFilter.blur`：预烘一张 144×64 的三格图集（六臂晶体
//     64 / 六臂星 64 / 圆点 16，按颜色缓存），一帧用一次 `drawRawAtlas` 把 18 颗
//     全部画完；中/近景带缓慢自转（`RSTransform`）。
//
// v0.14.30 为什么换掉 v0.14.29 的「64×64 柔光圆斑」：
//   · 用户真机反馈「雪花不像雪花、好模糊」。旧贴图只有径向渐变、绕中心完全旋转
//     对称 —— 几何上读不出六重对称，再加 `snowAlpha` 只有 0.24，永远是雾点。
//   · 新图集是**硬芯、无宽晕**的六臂晶体（近景带分叉）/ 六臂星（中景）/ 硬边圆点
//     （远景；7dp 以下六臂读不出来，只做景深），`snowAlpha` 提亮到 0.55。
//   · 旋转按 60°（π/3）取模：六重对称，回绕无跳变，也避开长时间后三角函数精度。
//   · 仍是 18 颗（远 9 / 中 6 / 近 3）、一帧一次 `drawRawAtlas`、无新滤镜；
//     贴图必须烘成目标色（`BlendMode.srcIn` 只取色值 alpha，RGB 来自贴图）。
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

/// 三格图集（144×64 px）：晶体 64×64 @ (0,0)、星 64×64 @ (64,0)、圆点 16×16 @ (128,0)。
const double _crystalTile = 64;
const double _starTile = 64;
const double _dotTile = 16;
const double _atlasWidth = 144;
const double _atlasHeight = 64;

/// 一颗雪用哪一格贴图。
const int _tileCrystal = 0;
const int _tileStar = 1;
const int _tileDot = 2;

/// 贴图里「臂长 / 半径」占多少像素 —— 屏幕尺寸按它反推（[spriteSize]）。
const double _crystalArmPx = 27;
const double _starArmPx = 29;
const double _dotRadiusPx = 6.5;

/// 六重对称的周期：60°。
const double _sixthTurn = math.pi / 3;

/// 下落取模时上下各留的余量（最大近景晶体半径 8 + 半笔宽 + 圆头 ≈ 8.6dp）。
const double _verticalMargin = 10.0;

/// 预烘的三格雪图集，按颜色缓存一份。
///
/// 不放进 State 手动 dispose：颜色只有明暗两个变体，缓存住就能跨页面、
/// 跨重建复用；每张 144×64 约 36 KB。
final Map<int, ui.Image> _atlasCache = <int, ui.Image>{};

/// 某一格贴图在画布逻辑坐标里的边长（像素）。
double _tileSizeOf(int tile) {
  switch (tile) {
    case _tileCrystal:
      return _crystalTile;
    case _tileStar:
      return _starTile;
    default:
      return _dotTile;
  }
}

/// 某一格贴图在图集里的矩形。
Rect _tileRect(int tile) {
  switch (tile) {
    case _tileCrystal:
      return const Rect.fromLTWH(0, 0, _crystalTile, _crystalTile);
    case _tileStar:
      return const Rect.fromLTWH(_crystalTile, 0, _starTile, _starTile);
    default:
      return const Rect.fromLTWH(
          _crystalTile + _starTile, 0, _dotTile, _dotTile);
  }
}

ui.Image _snowAtlasFor(Color color) {
  final int key = color.toARGB32();
  return _atlasCache.putIfAbsent(key, () {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Rect rect = Rect.fromLTWH(0, 0, _atlasWidth, _atlasHeight);
    final Canvas canvas = Canvas(recorder, rect);
    _paintCrystalTile(
      canvas,
      Offset(_crystalTile / 2, _crystalTile / 2),
      color,
    );
    _paintStarTile(
      canvas,
      Offset(_crystalTile + _starTile / 2, _starTile / 2),
      color,
    );
    _paintDotTile(
      canvas,
      const Offset(_crystalTile + _starTile, 0),
      color,
    );
    final ui.Picture picture = recorder.endRecording();
    final ui.Image image =
        picture.toImageSync(_atlasWidth.round(), _atlasHeight.round());
    picture.dispose();
    return image;
  });
}

/// 六臂晶体：6 条主臂（长 27、笔宽 3.0、圆头），每臂两对侧枝（±55°），中心实心圆 r=3。
void _paintCrystalTile(Canvas canvas, Offset c, Color color) {
  final Paint arm = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0
    ..strokeCap = StrokeCap.round;
  final Paint twig = Paint()
    ..color = color.withValues(alpha: 0.92)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4
    ..strokeCap = StrokeCap.round;
  // 两对侧枝：(沿主臂的距离, 枝长)。
  const List<(double, double)> branches = <(double, double)>[
    (14.58, 8.0),
    (21.06, 5.0),
  ];
  const double sideAngle = 55 * math.pi / 180;
  for (var k = 0; k < 6; k++) {
    final double a = k * math.pi / 3 - math.pi / 2;
    final Offset dir = Offset(math.cos(a), math.sin(a));
    canvas.drawLine(c, c + dir * _crystalArmPx, arm);
    for (final (double along, double len) in branches) {
      final Offset base = c + dir * along;
      for (final double side in const <double>[-1, 1]) {
        final double ba = a + side * sideAngle;
        canvas.drawLine(
          base,
          base + Offset(math.cos(ba), math.sin(ba)) * len,
          twig,
        );
      }
    }
  }
  canvas.drawCircle(c, 3.0, Paint()..color = color);
}

/// 六臂星：6 条直臂（长 29、笔宽 4.4、圆头）+ 中心圆 r=4.2，不分叉。
void _paintStarTile(Canvas canvas, Offset c, Color color) {
  final Paint arm = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4.4
    ..strokeCap = StrokeCap.round;
  for (var k = 0; k < 6; k++) {
    final double a = k * math.pi / 3 - math.pi / 2;
    canvas.drawLine(
      c,
      c + Offset(math.cos(a), math.sin(a)) * _starArmPx,
      arm,
    );
  }
  canvas.drawCircle(c, 4.2, Paint()..color = color);
}

/// 硬边圆点：16×16 贴图里的径向渐变圆 r=6.5（芯实、边窄）。
///
/// 单独占一格 16px 贴图，避免 64px 贴图被缩小 5~8 倍后双线性采样发虚。
void _paintDotTile(Canvas canvas, Offset origin, Color color) {
  final Rect local = Rect.fromLTWH(origin.dx, origin.dy, _dotTile, _dotTile);
  // 渐变半径以「短边的一半」为单位 → r=6.5px 是 6.5 / 8。
  final double radiusRatio = _dotRadiusPx / (_dotTile / 2);
  canvas.drawRect(
    local,
    Paint()
      ..shader = RadialGradient(
        radius: radiusRatio,
        colors: <Color>[
          color.withValues(alpha: 1.0),
          color.withValues(alpha: 1.0),
          color.withValues(alpha: 0.5),
          color.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.62, 0.86, 1.0],
      ).createShader(local),
  );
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
            image: _snowAtlasFor(color),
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
    required this.tile,
    required this.spriteSize,
    required this.sway,
    required this.swayFreq,
    required this.swayPhase,
    required this.twinkleFreq,
    required this.twinklePhase,
    required this.alpha,
    required this.spin0,
    required this.spinSpeed,
  });

  /// 横向基准位置（0..1，占屏宽的比例）。
  final double x;

  /// 纵向起始相位（0..1）—— 与 [speed] 一起决定 t=0 时落在哪。
  final double startY;

  /// 下落速度（dp/s）。
  final double speed;

  /// 哪一格贴图：[_tileCrystal] / [_tileStar] / [_tileDot]。
  final int tile;

  /// 贴图方形边长（dp）—— 已按层的目标尺寸算好。
  final double spriteSize;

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

  /// 初始朝向（rad，落在 [0, π/3)）与自转角速度（rad/s，带符号；0 = 不自转）。
  final double spin0;
  final double spinSpeed;
}

/// 三层景深：远 9 圆点小慢淡 / 中 6 六臂星 / 近 3 六臂晶体大快亮，共 18 颗。
///
/// 全部由低差异序列（黄金比一族）展开 —— 不随 `i` 规则成网格，也不用随机数，
/// 每次启动同一个画面。
List<_Flake> _buildFlakes() {
  final List<_Flake> out = <_Flake>[];
  void layer(
    int count, {
    required int tile,
    required double rMin,
    required double rMax,
    required double sMin,
    required double sMax,
    required double swMin,
    required double swMax,
    required double aMin,
    required double aMax,
    required double spinMin,
    required double spinMax,
  }) {
    final double tilePx = _tileSizeOf(tile);
    final double weightPx = switch (tile) {
      _tileCrystal => _crystalArmPx,
      _tileStar => _starArmPx,
      _ => _dotRadiusPx,
    };
    for (var j = 0; j < count; j++) {
      final int i = out.length;
      final double f = (i * 0.61803398875) % 1.0;
      final double g = ((i + 1) * 0.75487766625) % 1.0;
      final double h = ((i + 2) * 0.56984029099) % 1.0;
      final double r = rMin + (rMax - rMin) * g;
      final bool spins = spinMax > 0;
      out.add(_Flake(
        x: 0.04 + f * 0.92,
        startY: g,
        speed: sMin + (sMax - sMin) * h,
        tile: tile,
        spriteSize: tilePx * r / weightPx,
        sway: swMin + (swMax - swMin) * f,
        swayFreq: 0.22 + 0.20 * h,
        swayPhase: g * math.pi * 2,
        twinkleFreq: 0.55 + 0.45 * f,
        twinklePhase: h * math.pi * 2,
        alpha: aMin + (aMax - aMin) * h,
        spin0: spins ? ((i + 3) * 0.75487766625) % 1.0 * _sixthTurn : 0,
        spinSpeed: spins
            ? (i.isEven ? 1 : -1) * (spinMin + (spinMax - spinMin) * h)
            : 0,
      ));
    }
  }

  layer(9,
      tile: _tileDot,
      rMin: 0.9,
      rMax: 1.4,
      sMin: 9,
      sMax: 15,
      swMin: 3,
      swMax: 6,
      aMin: 0.42,
      aMax: 0.60,
      spinMin: 0,
      spinMax: 0);
  layer(6,
      tile: _tileStar,
      rMin: 3.8,
      rMax: 4.8,
      sMin: 18,
      sMax: 26,
      swMin: 6,
      swMax: 10,
      aMin: 0.68,
      aMax: 0.84,
      spinMin: 0.25,
      spinMax: 0.55);
  layer(3,
      tile: _tileCrystal,
      rMin: 6.5,
      rMax: 8.0,
      sMin: 32,
      sMax: 42,
      swMin: 9,
      swMax: 13,
      aMin: 0.88,
      aMax: 1.0,
      spinMin: 0.18,
      spinMax: 0.40);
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

/// 某颗 snow 在时刻 [t] 的朝向（rad，按 60° 归一，落在 [0, π/3)）。
double _flakeAngle(_Flake f, double t) =>
    (f.spin0 + t * f.spinSpeed) % _sixthTurn;

class _SnowPainter extends CustomPainter {
  _SnowPainter({
    required this.clock,
    required this.image,
    required this.palette,
  }) : super(repaint: clock) {
    _rects = Float32List(_flakes.length * 4);
    for (var i = 0; i < _flakes.length; i++) {
      final Rect r = _tileRect(_flakes[i].tile);
      _rects[i * 4] = r.left;
      _rects[i * 4 + 1] = r.top;
      _rects[i * 4 + 2] = r.right;
      _rects[i * 4 + 3] = r.bottom;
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

  /// 双线性（`low`）就够；升到 `medium/high` 会启用 mipmap 反而更软。
  final Paint _paint = Paint()..filterQuality = FilterQuality.low;

  @visibleForTesting
  double get debugTimeSeconds =>
      clock.time.inMicroseconds / Duration.microsecondsPerSecond;

  @visibleForTesting
  int get debugFlakeCount => _flakes.length;

  @visibleForTesting
  Offset debugFlakePosition(int index, Size size) =>
      _flakeOffset(_flakes[index], debugTimeSeconds, size);

  /// 0 = 六臂晶体、1 = 六臂星、2 = 圆点。
  @visibleForTesting
  int debugFlakeTile(int index) => _flakes[index].tile;

  /// 当前朝向（rad，落在 [0, π/3)）。
  @visibleForTesting
  double debugFlakeRotation(int index) =>
      _flakeAngle(_flakes[index], debugTimeSeconds);

  /// 自转角速度（rad/s，带符号；远景圆点为 0）。
  @visibleForTesting
  double debugFlakeSpinSpeed(int index) => _flakes[index].spinSpeed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || palette.snowAlpha <= 0) return;
    final double t = debugTimeSeconds;
    for (var i = 0; i < _flakes.length; i++) {
      final _Flake f = _flakes[i];
      final Offset p = _flakeOffset(f, t, size);
      final double tilePx = _tileSizeOf(f.tile);
      final double scale = f.spriteSize / tilePx;
      double scos;
      double ssin;
      if (f.spinSpeed == 0) {
        scos = scale;
        ssin = 0;
      } else {
        final double a = _flakeAngle(f, t);
        scos = scale * math.cos(a);
        ssin = scale * math.sin(a);
      }
      // 贴图锚点在各自那一格的正中：屏幕位置 = R·(局部 − 锚点) + p。
      final double anchor = tilePx / 2;
      _transforms[i * 4] = scos;
      _transforms[i * 4 + 1] = ssin;
      _transforms[i * 4 + 2] = p.dx - scos * anchor + ssin * anchor;
      _transforms[i * 4 + 3] = p.dy - ssin * anchor - scos * anchor;

      final double twinkle = 0.78 +
          0.22 * (0.5 + 0.5 * math.sin(t * f.twinkleFreq + f.twinklePhase));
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
      _paint,
    );
  }

  @override
  bool shouldRepaint(covariant _SnowPainter old) =>
      old.image != image || old.palette != palette;
}
