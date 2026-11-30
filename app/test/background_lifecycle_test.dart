// app/test/background_lifecycle_test.dart
//
// **护栏**：光晕背景的定时器只在 App 在前台时走（2026-11-30 功耗审计 A4）。
//
// 改前：`FlowingBackground` 的 340ms `Timer.periodic` 不读生命周期 —— App 退到后台后
// Flutter 停止出帧，它却照样每 340ms 醒一次（约 1.06 万次/小时，纯 Dart 回调）。
// 修法见 `core/lifecycle.dart`：paused / hidden / detached 停，`null` 当运行。
//
// ⚠️ **「null 当运行」这条必须有用例钉住**：`flutter_test` 从不设 `lifecycleState`，
// 判据要是写成「只认 resumed」，光晕在测试里根本不动 —— `glow_layer_test` 与
// `calendar_liquid_test` 的时序断言会一起红。这里第一条就是它。

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/lifecycle.dart';
import 'package:shiftassistantpro/core/theme/animated_background.dart';

/// 光晕走到哪一相位（0..1）。与 `test/support/calendar_test_support.dart` 里那个
/// 同一口径 —— 这里不依赖日历那套 DB 工装，直接量 `_WavePainter.debugPhase`。
double _phase(WidgetTester tester) => (tester
        .widget<CustomPaint>(find.byKey(const Key('flowing-background')))
        .painter! as dynamic)
    .debugPhase as double;

/// 光晕的一步（`_tick` = `AppTokens.durSlow` = 340ms）。多推 60ms，确保跨过边界。
const Duration _tick = Duration(milliseconds: 400);

Future<void> _pumpGlow(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(
    home: FlowingBackground(child: SizedBox.expand()),
  ));
  await tester.pump();
}

/// 改生命周期状态，并在用例收尾无条件还原成 resumed —— 它是 binding 级状态，
/// 漏出去会串到同一个文件的下一条用例。
void _setLifecycle(WidgetTester tester, AppLifecycleState state) {
  tester.binding.handleAppLifecycleStateChanged(state);
  addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
}

void main() {
  testWidgets('没收到过生命周期消息（flutter_test 的常态）一律当运行', (tester) async {
    expect(WidgetsBinding.instance.lifecycleState, isNull,
        reason: '这条用例的前提就是测试环境不设 lifecycleState');
    expect(appInBackground(), isFalse);

    await _pumpGlow(tester);
    final double before = _phase(tester);
    await tester.pump(_tick);
    final double after = _phase(tester);
    expect(after, greaterThan(before), reason: '判据把 null 当成了后台，光晕不动了');
  });

  testWidgets('退到后台：光晕停表；回前台：从原处接着走', (tester) async {
    await _pumpGlow(tester);
    await tester.pump(_tick);

    _setLifecycle(tester, AppLifecycleState.paused);
    final double frozen = _phase(tester);
    await tester.pump(_tick);
    await tester.pump(_tick);
    expect(_phase(tester), frozen, reason: '后台还在推光晕 —— 正是 A4 要治的那件事');
    expect(appInBackground(), isTrue);

    _setLifecycle(tester, AppLifecycleState.resumed);
    final double resumed = _phase(tester);
    expect(resumed, frozen, reason: '恢复时不该跳相位');
    await tester.pump(_tick);
    expect(_phase(tester), greaterThan(resumed));
  });

  testWidgets('判据表：inactive 不算后台（它在切换过渡里也会出现）', (tester) async {
    for (final AppLifecycleState s in <AppLifecycleState>[
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.detached,
    ]) {
      _setLifecycle(tester, s);
      expect(appInBackground(), isTrue, reason: '$s 应算后台');
    }
    for (final AppLifecycleState s in <AppLifecycleState>[
      AppLifecycleState.resumed,
      AppLifecycleState.inactive,
    ]) {
      _setLifecycle(tester, s);
      expect(appInBackground(), isFalse, reason: '$s 不该算后台');
    }
  });

  testWidgets('拆掉之后还收到生命周期消息：不炸（观察者已摘）', (tester) async {
    await _pumpGlow(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
    // 挂着的话这里会往一个已 dispose 的 State 里 `setState`，抛「setState() called
    // after dispose()」。
    _setLifecycle(tester, AppLifecycleState.paused);
    await tester.pump(const Duration(milliseconds: 20));
    _setLifecycle(tester, AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byType(FlowingBackground), findsNothing);
  });
}
