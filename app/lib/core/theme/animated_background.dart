import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../design_tokens.dart';
import '../glass/glass.dart';
import '../lifecycle.dart';
import 'app_colors.dart';

/// 缓慢流动的中性渐变光晕背景（液态玻璃氛围感）。
///
/// 用法一律是 `Scaffold(backgroundColor: <平坦底色>, body: FlowingBackground(child: …))`
/// —— 它**自己不画底色**，只在底色上叠三团缓慢漂移的光斑。玻璃卡片压在一块纯色上时
/// 其实是没东西可磨的（只剩高光与白描边撑着，看起来「素」而不是「润」），这一层就是
/// 给玻璃一层可以透的**弱结构**。
///
/// [intensity] 是光斑透明度的倍率：响铃界面是主角、用满（1.0）；日历页是天天看着的
/// 一页、且一大半被 92% 不透明的格子盖住，调弱一档更耐看。
///
/// [freezeWhenBlurDisabled] 为真时，省电档一开（[glassBlurDisabled]）就**停下**，
/// 只留当前这一帧。那个档的语义是「这台机器不做贵的合成」，而背景只要还在动，页面上
/// 每一层 `BackdropFilter` 就得每帧重算 —— 模糊都关了却继续推动背景，等于把省下来的
/// 又花回去。现有两个调用点（日历页、响铃页）都传 true —— 响铃页从前以为它只出现几秒
/// 不必管，可省电档本来就是「这台机器什么都不该白烧」的承诺，响铃一次亮十几分钟不算短。
/// 默认 false 只为「不传 = 行为与从前一字不差」。
///
/// 它同时**跟随 App 生命周期**：退到后台（paused / hidden / detached）就停表，回前台
/// 从原处续上。`lifecycleState == null` 一律当运行 —— flutter_test 从不设这个值，
/// 写成「只认 resumed」会让 `glow_layer_test` 与 `calendar_liquid_test` 的时序断言全红。
///
/// **驱动方式是按毫秒级的定时器，不是 `AnimationController..repeat()`** —— 这一条是
/// 这个类最要紧的地方，别改回去：
///   · 26 秒一个来回、位移只有 46dp（约 1.8dp/秒）。按帧（60fps）重画，每帧动 0.03dp，
///     没有任何人看得出来；而代价是**整页永久不空闲**：`CustomPaint` 每帧重绘，压在它
///     上面的每一层 `BackdropFilter` 就每帧重算。日历页是长时间停留的一页，这就是白烧
///     电。按最慢那一档时长更新（约 1dp/步）观感与逐帧完全一致，合成开销降到 1/24。
///   · 60fps 的 `repeat()` 还会让 `pumpAndSettle` **永远等不到停**（帧队列永远非空），
///     整个日历的 widget 测试套件都得改成逐帧推进才能跑 —— 低频驱动下它是正常的。
class FlowingBackground extends StatefulWidget {
  const FlowingBackground({
    super.key,
    required this.child,
    this.intensity = 1.0,
    this.freezeWhenBlurDisabled = false,
    this.pauseWhen,
    this.snow = false,
    this.seasonal = true,
  });

  final Widget child;
  final double intensity;
  final bool freezeWhenBlurDisabled;

  /// 是否接受圣诞配色。响铃页传 false：闹钟是功能不是皮肤，凌晨那一屏必须
  /// 保持中性深色与紧急感，不能吃到圣诞暖光。
  final bool seasonal;

  /// 是否叠一层很淡的雪（只有圣诞外观打开且这处传了 true 才画）。
  ///
  /// 默认 false：响铃页也用这个背景，雪落在响铃界面上会抢主角。
  final bool snow;

  /// 这个为真时**把光晕停住**（`_t` 不推进 ⇒ 恢复时从原处续上、不跳回）。
  ///
  /// 日历页拿它传「有东西在动」（拖动 / 滑行 / 多选拖选）：那些交互本来每帧都在画，
  /// 而光晕每 340ms 插进来一帧就是**一次固定掉帧**。默认 `null` ⇒ 行为不变
  /// （响铃界面那一处不传）。
  ///
  /// ⚠️ 它与 [freezeWhenBlurDisabled] 是**两件事**（一个问「机器做不做贵的合成」、
  /// 一个问「此刻有没有别的东西在动」），`_syncRun` 里各判各的。
  final ValueListenable<bool>? pauseWhen;

  @override
  State<FlowingBackground> createState() => _FlowingBackgroundState();
}

class _FlowingBackgroundState extends State<FlowingBackground>
    with WidgetsBindingObserver {
  /// 一个来回的总时长（与从前 `AnimationController` 的 26 秒一致）。
  static const Duration _period = Duration(seconds: 26);

  /// 每次推进的间隔。借最慢那一档时长令牌（`design_tokens_test` 不许界面层写时长
  /// 字面量）—— 它只是个**采样步长**、不是过渡时长，值在这一档上下差几十毫秒对观感
  /// 毫无影响（每步位移不到 1dp），所以没必要为它另立一档令牌。
  static const Duration _tick = AppTokens.durSlow;

  double _t = 0; // 0..1 的循环位置
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    glassBlurDisabled.addListener(_syncRun);
    widget.pauseWhen?.addListener(_syncRun);
    _syncRun();
  }

  /// 退到后台就停表、回前台从原处续上（`_t` 不重置）。判据见 `appInBackground`。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _syncRun();

  @override
  void didUpdateWidget(FlowingBackground old) {
    super.didUpdateWidget(old);
    if (old.pauseWhen != widget.pauseWhen) {
      old.pauseWhen?.removeListener(_syncRun);
      widget.pauseWhen?.addListener(_syncRun);
      _syncRun();
    }
  }

  void _syncRun() {
    final frozen = appInBackground() ||
        (widget.freezeWhenBlurDisabled && glassBlurDisabled.value) ||
        (widget.pauseWhen?.value ?? false);
    if (frozen) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer.periodic(_tick, (_) {
      // `setState` 只重建这一层：内容是以 `widget.child` 传进来的**同一个实例**，
      // 元素会被复用、不会连带重建（整页 42 格 + 信息卡的重建代价一点都不沾）。
      setState(() {
        _t = (_t + _tick.inMilliseconds / _period.inMilliseconds) % 1.0;
      });
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    glassBlurDisabled.removeListener(_syncRun);
    widget.pauseWhen?.removeListener(_syncRun);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // **光晕自己一层**（`Stack` 里的兄弟层），不是「给页面内容加一层
    // `RepaintBoundary`」。两个理由：
    //
    // ① 层序与从前一字不差：原来 `CustomPaint(painter:, child:)` 就是「先画光晕、
    //    再画 child」，这里光晕仍是先画的兄弟 ⇒ 画面不变（`glow_layer_test` 与
    //    `tool/visual` 的逐张比都盯着）。
    // ② 给 child 加边界会把这条链变成「边界里的模糊看不看得见边界外的变化」——
    //    引擎在这件事上有历史问题，一旦跟不上，表现就是**玻璃里的模糊被冻住**
    //    （页面在动、玻璃里的底色不动），那是实打实的观感下降。兄弟层不依赖那条
    //    行为：光晕一变整棵树就重合成，压在它上面的模糊读到的一定是新的光晕。
    //
    // 效果：那一帧只重新录制光晕自己这一层（实测「被画过的绘制节点」139 → 个位数）。
    // 注意它省的是 **UI 线程**那份重绘录制；压在光晕上面的 `BackdropFilter` 仍然会
    // 被合成器重算（那是 GPU 的事）—— 要连那份一起省，只能让光晕别动。
    // 圣诞档：光晕换色，另叠一层很淡的雪（雪在 child 下面，不挡内容）。
    final palette = widget.seasonal ? AppTokens.christmasPalette : null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final showSnow = widget.snow &&
        palette != null &&
        palette.snowAlpha > 0;
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              key: const Key('flowing-background'),
              painter: _WavePainter(_t, widget.intensity, palette, isDark),
            ),
          ),
        ),
        if (showSnow)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  key: const Key('christmas-snow'),
                  painter: _SnowPainter(_t, palette, isDark),
                ),
              ),
            ),
          ),
        widget.child,
      ],
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.t, this.intensity, this.palette, this.isDark);

  final double t;

  /// 光晕走到哪一相位（0..1）。给用例读的 —— 「拖动中它停、松手后接着走」
  /// 只有这一个可断言的口子。
  @visibleForTesting
  double get debugPhase => t;

  /// 光斑透明度的倍率，1.0 = 响铃界面那一档。
  final double intensity;

  /// 圣诞档配色；null = 默认中性光晕。
  final ChristmasPalette? palette;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final blobs = p == null
        ? <(Offset, double, Color, double)>[
            (Offset(size.width * 0.15, size.height * 0.12), 200, Colors.white,
                0.0),
            (Offset(size.width * 0.88, size.height * 0.32), 240,
                AppColors.bgBlob, 1.3),
            (Offset(size.width * 0.55, size.height * 0.9), 280, Colors.white,
                2.1),
          ]
        : <(Offset, double, Color, double)>[
            (Offset(size.width * 0.15, size.height * 0.12), 210,
                isDark ? p.blobDark : p.blobLight, 0.0),
            (Offset(size.width * 0.88, size.height * 0.32), 250,
                isDark ? p.blobAccentDark : p.blobAccentLight, 1.3),
            (Offset(size.width * 0.55, size.height * 0.9), 290,
                isDark ? p.blobDark : p.blobLight, 2.1),
          ];
    final peak = p == null ? 0.26 : 0.20;
    for (var i = 0; i < blobs.length; i++) {
      final (base, radius, color, phase) = blobs[i];
      // 中间那团是「暖窗」：日历页还会乘 intensity≈0.65，所以它的原值要
      // 抬到 0.34，乘完才是评审要求的 0.18–0.22 有效峰值。另外两团保持冷、
      // 压到 0.20，避免整屏泛白。
      final alpha = p == null ? peak : (i == 1 ? 0.34 : 0.20);
      final drift = Offset(
        math.sin((t + phase) * 2 * math.pi) * 46,
        math.cos((t + phase) * 2 * math.pi) * 34,
      );
      final center = base + drift;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha * intensity),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) =>
      old.t != t ||
      old.intensity != intensity ||
      old.palette != palette ||
      old.isDark != isDark;
}

/// 很淡的一层雪：18 颗，按 340ms 的采样步长缓慢下落（与光晕同一笔预算）。
///
/// 不逐帧画：这个 App 是天天开着的，雪只要「在动」就够，没必要每 16ms 重绘
/// 一层半透明粒子。静态出图看到的是某一拍的位置，动起来是缓慢漂移。
class _SnowPainter extends CustomPainter {
  _SnowPainter(this.t, this.palette, this.isDark);

  final double t;
  final ChristmasPalette palette;
  final bool isDark;

  static const int _count = 14;

  @override
  void paint(Canvas canvas, Size size) {
    if (palette.snowAlpha <= 0) return;
    final color = isDark ? palette.snowDark : palette.snowLight;
    final paint = Paint();
    for (var i = 0; i < _count; i++) {
      // 黄金比例铺开，避免规则网格；每颗的相位、速度、半径都由 i 决定。
      final baseX = (i * 0.61803398875) % 1.0;
      final speed = 0.18 + (i % 5) * 0.035;
      final y = ((i * 0.371 + t * speed) % 1.0) * size.height;
      final drift = math.sin((t * 2 + i * 0.7) * math.pi) * (6 + i % 4 * 2);
      final x = baseX * size.width + drift;
      final radius = 1.6 + (i % 4) * 0.55;
      final twinkle = 0.6 + 0.4 * math.sin((t * 3 + i) * 2 * math.pi).abs();
      final alpha = palette.snowAlpha * twinkle;
      // 一圈很淡的外晕 + 一颗柔芯：小硬点会被读成“灰尘”，柔开才像雪。
      paint
        ..color = color.withValues(alpha: alpha * 0.20)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3.2);
      canvas.drawCircle(Offset(x, y), radius * 2.4, paint);
      paint
        ..color = color.withValues(alpha: alpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 0.9);
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SnowPainter old) =>
      old.t != t || old.palette != palette || old.isDark != isDark;
}
