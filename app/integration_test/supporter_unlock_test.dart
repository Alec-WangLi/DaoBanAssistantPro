// app/integration_test/supporter_unlock_test.dart
//
// 支持者本地解锁 + 工资开关链路（全程离线、真实 prefs 写入）：
//   未解锁冷启动 → 底栏「我的」→ 滚到「请我喝杯奶茶」→ 打赏弹层
//   → 「我已完成支付」→ 确认弹窗「已完成」→ 本地写入 supporterUnlocked=true
//   → 自动进入支持者专属页 → 打开「工资计算」开关（默认关）
//   → 工资入口行出现、prefs salaryEnabled=true。
// 个人收款码没有支付回调，解锁本来就是用户在弹层里自报（见 supporter_store.dart），
// 不需要网络 / GMS；这一步走通即验证了支持者门控的完整本地路径。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_sheet_panel.dart';
import 'package:shiftassistantpro/core/widgets/glass_switch.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/features/home/home_shell.dart';
import 'package:shiftassistantpro/features/profile/profile_screen.dart';
import 'package:shiftassistantpro/features/profile/supporter_screen.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('支持者自报解锁 → 支持者页 → 打开工资计算开关', (tester) async {
    final session = await launchApp();

    await pumpUntil(
      tester,
      '主壳与日历首屏',
      () =>
          find.byType(HomeShell).evaluate().isNotEmpty &&
          find.byType(CalendarScreen).evaluate().isNotEmpty &&
          find.byKey(const Key('nav-capsule')).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 10);

    // 底栏切到「我的」。
    await tapNavPage(tester, 3);
    await pumpUntil(
      tester,
      '我的页',
      () =>
          currentPage(tester) == 3 &&
          find.byType(ProfileScreen).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 8);
    final profileList = find
        .descendant(
            of: find.byType(ProfileScreen), matching: find.byType(ListView))
        .first;

    // 滚到「请我喝杯奶茶」→ 打开打赏弹层。
    final donateRow = find.text(L10n.supportDeveloper);
    await reveal(tester, donateRow, scrollable: profileList);
    await tester.tap(donateRow);
    final paid = find.text(L10n.donatePaidUnlock);
    await waitFor(tester, '打赏弹层（我已完成支付）', paid);
    await pumpFrames(tester, frames: 10);
    session.expectNoErrors(tester, '打开打赏弹层');

    // 弹层内容可滚动：滚到「我已完成支付」再点。
    final sheetScroll = find
        .descendant(
            of: find.byType(GlassSheetPanel),
            matching: find.byType(SingleChildScrollView))
        .first;
    await reveal(tester, paid, scrollable: sheetScroll);
    await tester.tap(paid);
    final confirm = find.text(L10n.donateUnlockConfirm);
    await waitFor(tester, '解锁确认弹窗', confirm);
    await pumpFrames(tester, frames: 8);
    await tester.tap(confirm);

    // 解锁后：弹层关闭，自动推支持者专属页。
    await waitFor(tester, '解锁后进入支持者专属页', find.byType(SupporterScreen));
    await pumpFrames(tester, frames: 12);
    session.expectNoErrors(tester, '解锁后进入支持者页');
    // 解锁会弹 2s 浮动提示条，会盖住页面底部的「工资计算」开关，点之前先等它收掉。
    await waitSnackGone(tester, what: '解锁提示条消失');
    final sp = await SharedPreferences.getInstance();
    await pumpUntil(tester, 'supporterUnlocked 已落盘',
        () => sp.getBool('supporterUnlocked') == true);

    // 打开「工资计算」开关（默认关）。
    final supporterList = find
        .descendant(
            of: find.byType(SupporterScreen), matching: find.byType(ListView))
        .first;
    final salarySwitch = find.byKey(const Key('supporter-salary-switch'));
    await reveal(tester, salarySwitch, scrollable: supporterList);
    expect(tester.widget<GlassSwitch>(salarySwitch).value, isFalse,
        reason: '工资开关默认关');
    await tester.tap(salarySwitch);
    await pumpUntil(
      tester,
      '工资开关打开且工资入口行出现',
      () =>
          tester.widget<GlassSwitch>(salarySwitch).value &&
          find.byKey(const Key('supporter-salary-open')).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 6);
    await pumpUntil(tester, 'salaryEnabled 已落盘',
        () => sp.getBool('salaryEnabled') == true);
    await reveal(tester, find.byKey(const Key('supporter-salary-open')),
        scrollable: supporterList);
    expect(find.byKey(const Key('supporter-salary-open')), findsOneWidget);
    session.expectNoErrors(tester, '支持者解锁链路收尾');
  });
}
