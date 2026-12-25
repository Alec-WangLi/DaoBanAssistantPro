// app/integration_test/helpers.dart
//
// integration_test 共用夹具（2026-12-25，减少真机依赖 · 批次 4）：
//   · `baselinePrefs` / `launchApp`：预置 SharedPreferences baseline 并走真实
//     `app.main()`（真实数据库 / 原生插件），错误处理器双转发（app + flutter_test
//     绑定）—— 与 v0.12.x 冒烟里踩出来的那条修法一致；
//   · `pumpUntil` / `pumpFrames` / `waitFor`：有界推进，**不用 `pumpAndSettle`**
//     （主壳有一直调度下一帧的动画，会等到超时）；等待上限走 `appNow()`；
//   · `reveal` / `tapNavPage`：可滚动列表里把目标滚进可见区（有界）、按坐标点
//     底栏胶囊（不用图标 finder —— 日历信息卡的待办徽章与「待办」tab 同图标）。
//
// 本文件不是测试用例（文件名不以 `_test.dart` 结尾），默认发现不会被当成
// 独立测试文件。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/app_info.dart';
import 'package:shiftassistantpro/core/clock.dart';
import 'package:shiftassistantpro/main.dart' as app;

/// 「同一天只做一次」的日键口径：`yyyyMMdd` 整数。
/// 与 `home_shell.dart` 的 `lastUpdateCheckDay`、`holiday_sync.dart` 的
/// `holidayTableCheckedDay` 一致。
int dayCheckKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

/// 默认 prefs baseline：已引导、已见当前版本、今天的更新检查与节假日同步
/// 都已跑过 —— 冷启动不弹首启 / 更新弹窗、也不发更新 / 节假日网络请求。
/// 用例通过 [overrides] 覆写（如 `onboarded: false`、`lastSeenVersion: '0.0.0'`、
/// `supporterUnlocked: true`）。
Map<String, Object> baselinePrefs([Map<String, Object> overrides = const {}]) {
  final today = dayCheckKey(appNow());
  return <String, Object>{
    'language': 'zh',
    'onboarded': true,
    'lastSeenVersion': appVersion,
    'lastUpdateCheckDay': today,
    'holidayTableCheckedDay': today,
    ...overrides,
  };
}

/// 一次冷启动会话：收集 Flutter 框架错误，供每个阶段断言为空。
class AppSession {
  AppSession(this.errors);

  final List<FlutterErrorDetails> errors;

  /// 断言到 [stage] 为止没有任何 Flutter 错误 / 未取走异常。
  void expectNoErrors(WidgetTester tester, String stage) {
    expect(
      errors,
      isEmpty,
      reason: '$stage 出现 Flutter 错误：'
          '${errors.map((e) => e.exceptionAsString()).join(' | ')}',
    );
    final exception = tester.takeException();
    expect(exception, isNull, reason: '$stage 有未取走的异常：$exception');
  }
}

/// 预置 prefs 并走真实 `app.main()`。
///
/// `app.main()` 会把 `FlutterError.onError` 换成自己的（presentError + 写日志），
/// 顶掉 flutter_test 绑定的处理器：只转发给 app 会让未捕获异步错误退化成
/// `_pendingExceptionDetails != null` 二次断言、原始栈被吞。所以启动前记住绑定
/// 处理器、启动后取 app 的处理器，包一层时**两个都转发**；tearDown 还原绑定处理器。
Future<AppSession> launchApp({Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues(baselinePrefs(prefs));
  final bindingOnError = FlutterError.onError;
  await app.main();
  final appOnError = FlutterError.onError;
  final errors = <FlutterErrorDetails>[];
  FlutterError.onError = (details) {
    errors.add(details);
    appOnError?.call(details);
    bindingOnError?.call(details);
  };
  addTearDown(() {
    FlutterError.onError = bindingOnError;
  });
  return AppSession(errors);
}

/// 有界推进，直到 [ready] 成立；超时直接失败并报出在等什么。
Future<void> pumpUntil(
  WidgetTester tester,
  String what,
  bool Function() ready, {
  Duration timeout = const Duration(seconds: 90),
}) async {
  final deadline = appNow().add(timeout);
  while (appNow().isBefore(deadline)) {
    if (ready()) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail('等待超时（${timeout.inSeconds}s）：$what');
}

/// [finder] 出现也算就绪的简写。
Future<void> waitFor(
  WidgetTester tester,
  String what,
  Finder finder, {
  Duration timeout = const Duration(seconds: 90),
}) =>
    pumpUntil(tester, what, () => finder.evaluate().isNotEmpty,
        timeout: timeout);

/// [finder] 消失也算就绪的简写。
Future<void> waitGone(
  WidgetTester tester,
  String what,
  Finder finder, {
  Duration timeout = const Duration(seconds: 90),
}) =>
    pumpUntil(tester, what, () => finder.evaluate().isEmpty, timeout: timeout);

/// 等浮动提示条（`SnackBar`）收掉，再推 [frames] 帧让退场动画完整收尾。
///
/// 解锁等操作会弹一条约 2s 的 floating `SnackBar`，它浮在页面底部、盖住底部
/// 附近的开关 / 按钮：直接 tap 会命中提示条、点不到目标控件。要点底部可点
/// 控件之前，先 `await waitSnackGone(tester, what: '… 消失')`。
Future<void> waitSnackGone(
  WidgetTester tester, {
  String what = '提示条消失',
  Duration timeout = const Duration(seconds: 10),
  int frames = 4,
}) async {
  await waitGone(tester, what, find.byType(SnackBar), timeout: timeout);
  await pumpFrames(tester, frames: frames);
}

/// 有界推进若干帧，让切页 / 弹窗 / 滑块动画收完（durMed 220ms、durFast 120ms）。
Future<void> pumpFrames(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// 当前 `PageView` 的整数页码。
int currentPage(WidgetTester tester) {
  final page = tester.widget<PageView>(find.byType(PageView)).controller!.page!;
  return page.round();
}

/// 收起软键盘（integration_test 的绑定不注册 TestTextInput，`enterText` 会走
/// 真实输入通道、弹起系统输入法）。焦点一撤，EditableText 自己关连接、框架发
/// `TextInput.hide`，输入法跟着收起，随后点弹窗 / 页面上的按钮才不会被键盘挡。
Future<void> dismissKeyboard(WidgetTester tester, {int frames = 8}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await pumpFrames(tester, frames: frames);
}

/// 按坐标点底栏胶囊的第 [page] 格（0 日历 / 1 闹钟 / 2 待办 / 3 我的）。
///
/// **不用图标 finder 找 tab**：日历信息卡的待办徽章与「待办」tab 是同一颗
/// `event_note_outlined`；量 `nav-capsule`（不含 `glass-nav-bar` 左右外边距），
/// 与手势区分母一致。只负责发出点击并推几帧，到位与否由调用方 `pumpUntil`。
Future<void> tapNavPage(
  WidgetTester tester,
  int page, {
  int count = 4,
}) async {
  final capsule = tester.getRect(find.byKey(const Key('nav-capsule')));
  await tester.tapAt(Offset(
    capsule.left + capsule.width * (page + 0.5) / count,
    capsule.center.dy,
  ));
  await pumpFrames(tester, frames: 4);
}

/// 在可滚动容器里把 [target] 滚进可见区（有界）。
///
/// 默认在树上**最后一个 `ListView`**（当前页 / 最上层路由的纵向列表）上按
/// [dy] 拖动：负值向下翻找后面的内容，正值向上翻找前面的内容。弹窗 / 底栏请传
/// [scrollable]（如 `find.byType(SingleChildScrollView).last`）。目标已被构建但在
/// 视口外时用 `ensureVisible` 对齐。
Future<void> reveal(
  WidgetTester tester,
  Finder target, {
  Finder? scrollable,
  double dy = -240,
  int maxDrags = 30,
}) async {
  final scroll = scrollable ?? find.byType(ListView).last;
  var drags = 0;
  while (target.evaluate().isEmpty && drags < maxDrags) {
    await tester.drag(scroll, Offset(0, dy));
    await tester.pump(const Duration(milliseconds: 100));
    drags++;
  }
  if (target.evaluate().isEmpty) {
    fail('滚动 $maxDrags 次（dy=$dy）仍找不到目标：$target');
  }
  final inScrollable = find
      .ancestor(of: target.first, matching: find.byType(Scrollable))
      .evaluate()
      .isNotEmpty;
  if (inScrollable) {
    await tester.ensureVisible(target.first);
    await pumpFrames(tester, frames: 4);
  }
}

/// 滚进可见区再点，并推几帧让点击后的状态更新。
Future<void> revealAndTap(
  WidgetTester tester,
  Finder target, {
  Finder? scrollable,
  double dy = -240,
  int maxDrags = 30,
}) async {
  await reveal(tester, target, scrollable: scrollable, dy: dy, maxDrags: maxDrags);
  await tester.tap(target.first);
  await pumpFrames(tester, frames: 6);
}
