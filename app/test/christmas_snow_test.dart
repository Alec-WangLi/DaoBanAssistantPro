// app/test/christmas_snow_test.dart
//
// 圣诞档落雪（v0.14.29 起独立驱动）的护栏：
//   1. 只在圣诞档 + 传了 `snow: true` + 不是 `seasonal: false` 时才画雪。
//   2. 雪按屏幕刷新率逐帧推进，但**时间连续、帧率无关** —— 60/120fps 走同样总时长
//      位置一致；跨过旧版 26s 回绕点时没有整批位移。
//   3. 一帧只重绘雪那一层（`RepaintBoundary` + `CustomPainter(repaint:)`），
//      不再像 v0.14.16 那样跟光晕共用 340ms 定时器，也不牵动静态内容。
//   4. `disableAnimations` → 静止雪（不建 Ticker）；退后台 / 省电档停表，恢复续上、
//      不跳。
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/glass/glass.dart';
import 'package:shiftassistantpro/core/theme/animated_background.dart';

const Size _size = Size(400, 800);

/// 当前雪层的 painter（动态读取 `@visibleForTesting` 的口子）。
dynamic _snowPainter(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byKey(const Key('christmas-snow'))).painter;

double _time(WidgetTester tester) =>
    (_snowPainter(tester).debugTimeSeconds as double);

int _flakeCount(WidgetTester tester) =>
    _snowPainter(tester).debugFlakeCount as int;

Offset _flakeAt(WidgetTester tester, int i) =>
    _snowPainter(tester).debugFlakePosition(i, _size) as Offset;

Future<void> _pump(
  WidgetTester tester, {
  bool snow = true,
  bool seasonal = true,
  bool freezeWhenBlurDisabled = true,
  bool disableAnimations = false,
  Widget? child,
}) async {
  await tester.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: _size, disableAnimations: disableAnimations),
      child: SizedBox(
        width: _size.width,
        height: _size.height,
        child: FlowingBackground(
          snow: snow,
          seasonal: seasonal,
          // 日历页传的就是 true（`calendar_screen.dart` 的 FlowingBackground）。
          freezeWhenBlurDisabled: freezeWhenBlurDisabled,
          child: child ?? const SizedBox.expand(),
        ),
      ),
    ),
  ));
}

/// 让 Ticker 完成「第一帧 elapsed = 0」的起点对齐。
Future<void> _warmUp(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 1));

void main() {
  setUp(() {
    AppTokens.christmasLook = ChristmasLook.frost;
    glassBlurDisabled.value = false;
  });

  tearDown(() {
    AppTokens.christmasLook = ChristmasLook.off;
    glassBlurDisabled.value = false;
  });

  testWidgets('关掉圣诞档 / 响铃页 seasonal:false 都不画雪', (tester) async {
    AppTokens.christmasLook = ChristmasLook.off;
    await _pump(tester);
    expect(find.byKey(const Key('christmas-snow')), findsNothing);

    AppTokens.christmasLook = ChristmasLook.frost;
    await _pump(tester, seasonal: false, snow: true);
    expect(find.byKey(const Key('christmas-snow')), findsNothing,
        reason: '响铃页传 seasonal:false，圣诞档不能把雪带进去');
  });

  testWidgets('帧率无关：60fps 与 120fps 各推 1 秒，累计时间一致', (tester) async {
    Future<double> runAt(int fps) async {
      await _pump(tester);
      await _warmUp(tester);
      final double t0 = _time(tester);
      final Duration step = Duration(microseconds: (1000000 / fps).round());
      for (var i = 0; i < fps; i++) {
        await tester.pump(step);
      }
      final double t1 = _time(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      return t1 - t0;
    }

    final double at60 = await runAt(60);
    final double at120 = await runAt(120);

    expect(at60, closeTo(1.0, 0.002), reason: '60 帧 × 16.667ms 应累计约 1 秒');
    expect(at120, closeTo(1.0, 0.002), reason: '120 帧 × 8.333ms 应累计约 1 秒');
    expect((at60 - at120).abs(), lessThan(0.001),
        reason: '累计时间只跟真实经过的时间走，与帧率无关');
  });

  testWidgets('跨过旧版 26s 回绕点：下一帧没有整批跳变', (tester) async {
    await _pump(tester);
    await _warmUp(tester);

    // 一步推到 25.99s，再走 16ms 跨过 26s 的旧回绕点。
    await tester.pump(const Duration(milliseconds: 25990));
    final List<Offset> before =
        List<Offset>.generate(_flakeCount(tester), (i) => _flakeAt(tester, i));

    await tester.pump(const Duration(milliseconds: 16));
    final List<Offset> after =
        List<Offset>.generate(_flakeCount(tester), (i) => _flakeAt(tester, i));

    expect(before.length, greaterThanOrEqualTo(12),
        reason: '三层景深应至少有 12 颗雪');
    for (var i = 0; i < before.length; i++) {
      final Offset a = before[i];
      final Offset b = after[i];
      // 从画外落回画外（y 取模回绕）是允许的；画内的位移必须只有
      // 速度 × dt（最快 43dp/s × 0.016s ≈ 0.69dp）。
      final bool offscreenWrap =
          (a.dy < 0 || a.dy > _size.height) && (b.dy < 0 || b.dy > _size.height);
      if (offscreenWrap) continue;
      expect((b.dy - a.dy).abs(), lessThan(0.8),
          reason: '第 $i 颗雪跨 26s 时 y 跳了 ${b.dy - a.dy}');
      expect((b.dx - a.dx).abs(), lessThan(0.4),
          reason: '第 $i 颗雪跨 26s 时 x 跳了 ${b.dx - a.dx}');
    }
  });

  testWidgets('disableAnimations：雪仍画，但不建 Ticker、时间不走', (tester) async {
    await _pump(tester, disableAnimations: true);
    expect(find.byKey(const Key('christmas-snow')), findsOneWidget,
        reason: '移除动画时给一幅静止的雪，而不是整层消失');

    await tester.pump(const Duration(milliseconds: 1));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_time(tester), 0, reason: '移除动画时不跑表');
  });

  testWidgets('退后台停表、回前台从原处续上；省电档同样停表', (tester) async {
    await _pump(tester);
    await _warmUp(tester);
    await tester.pump(const Duration(milliseconds: 400));
    final double t1 = _time(tester);
    expect(t1, closeTo(0.4, 0.002));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    addTearDown(() => tester.binding
        .handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_time(tester), t1, reason: '后台不该继续推雪');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _warmUp(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_time(tester), closeTo(t1 + 0.4, 0.002),
        reason: '回前台从原处续上，不跳');

    // 省电档（高级材质关）：与光晕一样停表。
    final double t2 = _time(tester);
    glassBlurDisabled.value = true;
    await tester.pump(const Duration(milliseconds: 400));
    expect(_time(tester), t2, reason: '省电档不做贵的合成，雪也停');
    glassBlurDisabled.value = false;
    await _warmUp(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_time(tester), closeTo(t2 + 0.4, 0.002));
  });

  testWidgets('一帧只重绘雪层：静态内容不被牵连重绘', (tester) async {
    final GlobalKey childKey = GlobalKey();
    await _pump(
      tester,
      child: RepaintBoundary(
        child: CustomPaint(
          key: childKey,
          painter: const _CountingPainter(),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await _warmUp(tester);

    final List<RenderObject> painted = <RenderObject>[];
    debugProfilePaintsEnabled = true;
    debugOnProfilePaint = (RenderObject child) => painted.add(child);
    await tester.pump(const Duration(milliseconds: 16));
    debugOnProfilePaint = null;
    debugProfilePaintsEnabled = false;

    final RenderObject snowPaint =
        tester.renderObject(find.byKey(const Key('christmas-snow')));
    final RenderObject childPaint =
        tester.renderObject(find.byKey(childKey));
    expect(painted, contains(snowPaint), reason: '雪那一层这帧确实重画了');
    expect(painted, isNot(contains(childPaint)),
        reason: '雪走自己的 RepaintBoundary，不该把静态内容一起重画');
    expect(painted.length, lessThanOrEqualTo(8),
        reason: '一帧只该重画雪层（实测 ${painted.length} 个绘制节点）');
  });
}

class _CountingPainter extends CustomPainter {
  const _CountingPainter();

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(covariant _CountingPainter oldDelegate) => false;
}
