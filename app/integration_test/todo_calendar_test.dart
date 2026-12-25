// app/integration_test/todo_calendar_test.dart
//
// 日历 + 待办核心交互（真实模拟器 / 真实 Drift DB，跨页状态一致）：
//   冷启动日历（无待办 → 信息卡无待办徽章）→ 点另一天 / 点回今天（选择块跟随）
//   → 底栏切到待办 → 新建一条待办 → 回日历看今日信息卡出现「N 项待办」徽章
//   → 回待办页勾选：那一行留在主列表（乐观写，不先消失）、勾变 true、出提示条
//   → 再回日历：待办已完成 → 信息卡待办徽章消失。
// 全部用相对日期（appNow() 的今天 / 同月另一天），不写死具体日期。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shiftassistantpro/core/clock.dart';
import 'package:shiftassistantpro/core/glass/glass.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_check.dart';
import 'package:shiftassistantpro/core/widgets/glass_dialog.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/features/home/home_shell.dart';
import 'package:shiftassistantpro/features/schedule/schedule_screen.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('新增待办 → 日历信息卡徽章出现 → 勾选完成（不回弹）→ 徽章消失',
      (tester) async {
    final session = await launchApp();

    await pumpUntil(
      tester,
      '主壳、日历首屏、网格选中块与今日信息卡',
      () =>
          find.byType(HomeShell).evaluate().isNotEmpty &&
          find.byType(CalendarScreen).evaluate().isNotEmpty &&
          find.byKey(const Key('calendar-grid')).evaluate().isNotEmpty &&
          find.byKey(const Key('calendar-selection-block')).evaluate().isNotEmpty &&
          find.byKey(const Key('info-card-box')).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 10);
    session.expectNoErrors(tester, '冷启动到日历');
    expect(find.byKey(const Key('info-card-todo-hint')), findsNothing,
        reason: '全新库还没有待办，今日信息卡不应出现待办徽章');

    // 选日：选中块跟着走（另一天 → 点回今天）。
    final today = appNow();
    final other = today.day == 1 ? 2 : 1;
    final block = find.byKey(const Key('calendar-selection-block'));
    final beforeCenter = tester.getCenter(block);
    await tester.tap(find.byKey(ValueKey('day-card-$other')));
    await pumpFrames(tester, frames: 14);
    expect(tester.getCenter(block), isNot(equals(beforeCenter)),
        reason: '点另一天后选中块应移到那一格');
    await tester.tap(find.byKey(ValueKey('day-card-${today.day}')));
    await pumpFrames(tester, frames: 14);
    session.expectNoErrors(tester, '日历选日');

    // 切到待办页 → 新建。
    await tapNavPage(tester, 2);
    await pumpUntil(
      tester,
      '待办页与新建按钮',
      () =>
          currentPage(tester) == 2 &&
          find.byType(ScheduleScreen).evaluate().isNotEmpty &&
          find.byKey(const Key('todo-fab')).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 10);
    await tester.tap(find.byKey(const Key('todo-fab')));
    await waitFor(tester, '新建待办弹窗', find.byType(GlassDialog));
    await pumpFrames(tester, frames: 8);
    const title = '集成测试待办';
    await tester.enterText(find.byType(TextField).last, title);
    await dismissKeyboard(tester);
    await tester.tap(find.text(L10n.add));
    await pumpUntil(
      tester,
      '新待办出现在列表且弹窗关闭',
      () =>
          find.byType(GlassDialog).evaluate().isEmpty &&
          find.text(title).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 8);
    session.expectNoErrors(tester, '新增待办');

    // 回日历：今日信息卡出现待办徽章。
    await tapNavPage(tester, 0);
    await pumpUntil(
      tester,
      '回到日历且今日信息卡出现待办徽章',
      () =>
          currentPage(tester) == 0 &&
          find.byType(CalendarScreen).evaluate().isNotEmpty &&
          find.byKey(const Key('info-card-todo-hint')).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 6);
    session.expectNoErrors(tester, '日历待办徽章');

    // 回待办页勾选：乐观写 —— 那一行不先消失，勾变 true，提示条出现。
    await tapNavPage(tester, 2);
    await pumpUntil(
      tester,
      '回到待办页且待办行仍在',
      () =>
          currentPage(tester) == 2 && find.text(title).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 8);
    final tile = find.ancestor(of: find.text(title), matching: find.byType(GlassTile));
    final check = find.descendant(of: tile, matching: find.byType(GlassCheck));
    expect(check, findsOneWidget, reason: '待办行上应有一颗勾选框');
    await tester.tap(check);
    await pumpFrames(tester, frames: 6);
    expect(find.text(title), findsOneWidget,
        reason: '勾选后那一行应留在主列表（乐观写），不能先跳走');
    await pumpUntil(
      tester,
      '勾选生效：勾变 true 且出现完成提示条',
      () =>
          tester.widget<GlassCheck>(check).value &&
          find.text(L10n.todoCheckedOff).evaluate().isNotEmpty,
    );
    session.expectNoErrors(tester, '勾选待办');

    // 再回日历：待办已完成 → 今日信息卡待办徽章消失。
    await tapNavPage(tester, 0);
    await pumpUntil(
      tester,
      '待办完成后信息卡待办徽章消失',
      () =>
          currentPage(tester) == 0 &&
          find.byKey(const Key('info-card-todo-hint')).evaluate().isEmpty,
    );
    await pumpFrames(tester, frames: 6);
    expect(find.byType(CalendarScreen), findsOneWidget);
    session.expectNoErrors(tester, '待办链路收尾');
  });
}
