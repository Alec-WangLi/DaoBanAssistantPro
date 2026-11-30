// app/lib/core/lifecycle.dart
//
// 「现在是不是在后台」的唯一判据。
//
// 为什么要有这个文件：光晕背景（`FlowingBackground`）与闹钟页各挂着一个周期定时器，
// 它们只在页面可见时才有意义 —— App 退到后台后 Flutter 停止出帧，定时器却照样每
// 340ms / 每分钟醒一次，纯 Dart 回调、看不见，等于白烧电（2026-11-30 功耗审计 A4）。
//
// ⚠️ **`null` 一律当「在运行」**：`WidgetsBinding.instance.lifecycleState` 只有收到过
// 生命周期消息才非空，而 `flutter_test` 从不设它。判据写成「只认 resumed」会让
// `glow_layer_test` 与 `calendar_liquid_test` 的时序断言全红 —— 光晕在测试里根本不走。

import 'package:flutter/widgets.dart';

/// App 是否已经退到后台（[AppLifecycleState.paused] / [hidden] / [detached]）。
///
/// [AppLifecycleState.inactive] **不算**：它在切后台与切前台的过渡里都会出现，那时
/// 页面仍可能在画；真正停止出帧的是 paused 之后。`lifecycleState == null` 也当运行
/// （见文件头）。
bool appInBackground() {
  final state = WidgetsBinding.instance.lifecycleState;
  return state == AppLifecycleState.paused ||
      state == AppLifecycleState.hidden ||
      state == AppLifecycleState.detached;
}
