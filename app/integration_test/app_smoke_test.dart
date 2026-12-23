// app/integration_test/app_smoke_test.dart
//
// 夜间模拟器矩阵（.github/workflows/android-emulator.yml）的最小冒烟 —— 无真机时的
// 第三层：在真实 Android 模拟器上冷启动完整 App（main() → 真实数据库 /
// SharedPreferences / 原生插件），确认主壳起得来、底栏四页都能切到。
// 业务正确性仍由 `flutter test` 与视觉工装守；这里只抓「装得上、起得来、首屏画得出、
// 导航没断」。设计取舍与探针数据见 docs/decisions/emulator-testing.md。
//
// 两条硬约束：
// 1. **不用 `pumpAndSettle`** —— 主壳里有一直调度下一帧的动画（背景光晕 / 圣诞落雪 /
//    过场），它会一直等到超时；与 app/test/home_shell_nav_test.dart 一样逐帧有界推进。
// 2. **不直读墙钟** —— 等待上限走 `appNow()`（core/clock.dart 的时钟接缝，E5）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/app_info.dart';
import 'package:shiftassistantpro/core/clock.dart';
import 'package:shiftassistantpro/features/alarm/alarm_screen.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/features/home/home_shell.dart';
import 'package:shiftassistantpro/features/profile/profile_screen.dart';
import 'package:shiftassistantpro/features/schedule/schedule_screen.dart';
import 'package:shiftassistantpro/main.dart' as app;

/// 有界推进，直到 [ready] 成立；超时直接失败并报出在等什么。
Future<void> _pumpUntil(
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

/// 有界推进若干帧，让切页 / 滑块动画收完（durMed 220ms、durFast 120ms）。
Future<void> _pumpFrames(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

int _currentPage(WidgetTester tester) {
  final page = tester.widget<PageView>(find.byType(PageView)).controller!.page!;
  return page.round();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('冷启动进主壳，底栏四页都能切到', (tester) async {
    // 首启引导 / 版本更新弹窗会盖住主壳：预置成「已引导、已见当前版本」。
    // 键名与 home_shell.dart 的 `_maybeShowLaunchDialogs` 一致。
    SharedPreferences.setMockInitialValues(<String, Object>{
      'language': 'zh',
      'onboarded': true,
      'lastSeenVersion': appVersion,
    });

    // flutter_test 绑定自己的处理器：会按 Flutter 惯例把错误记进
    // `_pendingExceptionDetails`（随后由 `takeException()` 取走 / 报出）。`app.main()`
    // 会把它换成「presentError + 写日志」，换掉之后绑定就再也收不到错误 ——
    // 未捕获异步错误走到绑定的 handleUncaughtError 时只剩一句 `_pendingExceptionDetails
    // != null` 的二次断言，原始异常与栈被吞掉（API 30 日志里就是这样）。
    final bindingOnError = FlutterError.onError;
    await app.main();
    final appOnError = FlutterError.onError;

    // 包一层收集给每个阶段断言：**两个原处理器都要转发** ——
    //   · appOnError：presentError + 写 App 日志（原行为）；
    //   · bindingOnError：记入 flutter_test 的待处理异常，原始错误与栈才能完整报出。
    // 只调 appOnError 会复现上面的二次断言；只调 bindingOnError 会丢 App 日志。
    final errors = <FlutterErrorDetails>[];
    FlutterError.onError = (details) {
      errors.add(details);
      appOnError?.call(details);
      bindingOnError?.call(details);
    };
    addTearDown(() {
      FlutterError.onError = bindingOnError;
    });

    void expectNoErrors(String stage) {
      expect(
        errors,
        isEmpty,
        reason: '$stage 出现 Flutter 错误：'
            '${errors.map((e) => e.exceptionAsString()).join(' | ')}',
      );
      final exception = tester.takeException();
      expect(exception, isNull, reason: '$stage 有未取走的异常：$exception');
    }

    await _pumpUntil(
      tester,
      '主壳 HomeShell、日历首屏与底栏渲染出来',
      () =>
          find.byType(HomeShell).evaluate().isNotEmpty &&
          find.byType(CalendarScreen).evaluate().isNotEmpty &&
          find.byKey(const Key('nav-capsule')).evaluate().isNotEmpty &&
          find.byKey(const Key('nav-highlight')).evaluate().isNotEmpty,
    );
    expectNoErrors('启动到主壳');
    expect(_currentPage(tester), 0, reason: '默认应停在日历页（第 0 页）');

    // 底栏胶囊（`nav-capsule`）四等分的中心。**不用图标 finder 找 tab**：日历信息卡上
    // 的待办徽章就用同一颗 `event_note_outlined` 图标（见 home_shell.dart 的注释），按坐标点；
    // 量 `nav-capsule` 而不是整条 `glass-nav-bar`（后者含左右外边距），与手势区分母一致。
    final capsule = tester.getRect(find.byKey(const Key('nav-capsule')));
    double highlightDx() =>
        tester.getTopLeft(find.byKey(const Key('nav-highlight'))).dx;

    final stops = <({String name, Type screen, int page})>[
      (name: '闹钟', screen: AlarmScreen, page: 1),
      (name: '待办', screen: ScheduleScreen, page: 2),
      (name: '我的', screen: ProfileScreen, page: 3),
      (name: '日历', screen: CalendarScreen, page: 0),
    ];
    var lastDx = highlightDx();
    for (final stop in stops) {
      await tester.tapAt(Offset(
        capsule.left + capsule.width * (stop.page + 0.5) / stops.length,
        capsule.center.dy,
      ));
      await _pumpUntil(
        tester,
        '切到「${stop.name}」页（PageView 第 ${stop.page} 页）',
        () =>
            _currentPage(tester) == stop.page &&
            find.byType(stop.screen).evaluate().isNotEmpty,
      );
      // 页面到位后滑块还在 120ms 的吸附动画里，等它收完再量。
      await _pumpFrames(tester);
      expectNoErrors('切到「${stop.name}」页');
      final dx = highlightDx();
      expect(dx, isNot(equals(lastDx)),
          reason: '「${stop.name}」的高亮滑块没跟着走（还停在上一格）');
      lastDx = dx;
    }

    // 最后一步回到日历页（默认首屏），确认重进后首屏仍在。
    expect(find.byType(CalendarScreen), findsOneWidget);
    expectNoErrors('冒烟收尾');
  });
}
