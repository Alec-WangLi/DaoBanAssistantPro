// app/integration_test/app_smoke_test.dart
//
// 夜间模拟器矩阵（.github/workflows/android-emulator.yml）的冒烟第一关 —— 无真机
// 时的第三层：在真实 Android 模拟器上冷启动完整 App（main() → 真实数据库 /
// SharedPreferences / 原生插件），确认主壳起得来、底栏四页都能切到。
// 业务正确性仍由 `flutter test` 与视觉工装守；这里只抓「装得上、起得来、首屏画得出、
// 导航没断」。设计取舍与探针数据见 docs/decisions/emulator-testing.md。
//
// 预置、错误双转发、有界 pump / 滚动等共用件在 helpers.dart（批次 4）。
// 同目录其余流程：launch_getting_started_test / launch_changelog_test /
// salary_flow_test / todo_calendar_test / supporter_unlock_test。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shiftassistantpro/features/alarm/alarm_screen.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/features/home/home_shell.dart';
import 'package:shiftassistantpro/features/profile/profile_screen.dart';
import 'package:shiftassistantpro/features/schedule/schedule_screen.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('冷启动进主壳，底栏四页都能切到', (tester) async {
    // baseline：language=zh / onboarded=true / lastSeenVersion=appVersion /
    // 今天的更新检查与节假日同步已跑过（见 helpers.dart）。
    final session = await launchApp();

    await pumpUntil(
      tester,
      '主壳 HomeShell、日历首屏与底栏渲染出来',
      () =>
          find.byType(HomeShell).evaluate().isNotEmpty &&
          find.byType(CalendarScreen).evaluate().isNotEmpty &&
          find.byKey(const Key('nav-capsule')).evaluate().isNotEmpty &&
          find.byKey(const Key('nav-highlight')).evaluate().isNotEmpty,
    );
    session.expectNoErrors(tester, '启动到主壳');
    expect(currentPage(tester), 0, reason: '默认应停在日历页（第 0 页）');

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
      await tapNavPage(tester, stop.page, count: stops.length);
      await pumpUntil(
        tester,
        '切到「${stop.name}」页（PageView 第 ${stop.page} 页）',
        () =>
            currentPage(tester) == stop.page &&
            find.byType(stop.screen).evaluate().isNotEmpty,
      );
      // 页面到位后滑块还在 120ms 的吸附动画里，等它收完再量。
      await pumpFrames(tester);
      session.expectNoErrors(tester, '切到「${stop.name}」页');
      final dx = highlightDx();
      expect(dx, isNot(equals(lastDx)),
          reason: '「${stop.name}」的高亮滑块没跟着走（还停在上一格）');
      lastDx = dx;
    }

    // 最后一步回到日历页（默认首屏），确认重进后首屏仍在。
    expect(find.byType(CalendarScreen), findsOneWidget);
    session.expectNoErrors(tester, '冒烟收尾');
  });
}
