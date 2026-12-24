// app/integration_test/launch_getting_started_test.dart
//
// 首启分支：`onboarded=false` → HomeShell 首帧后弹「开始使用」精简版
// （`showGettingStartedDialog`），点「知道了」能关掉并回到主壳；同时
// `onboarded` 落盘为 true、`lastSeenVersion` 写成当前版本（下次冷启动不再弹）。
// 预置经 helpers.baselinePrefs 覆写 onboarded=false；更新 / 节假日联网日键已在
// baseline 里置为今天，冷启动不发网络请求。
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/app_info.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/features/home/home_shell.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('首启（onboarded=false）弹「开始使用」，可关闭并进入主壳', (tester) async {
    final session = await launchApp(prefs: const <String, Object>{
      'onboarded': false,
    });

    final okButton = find.text(L10n.ok);
    await pumpUntil(
      tester,
      '主壳与「开始使用」弹窗出现',
      () =>
          find.byType(HomeShell).evaluate().isNotEmpty &&
          find.text(L10n.gettingStarted).evaluate().isNotEmpty &&
          okButton.evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 8);
    session.expectNoErrors(tester, '「开始使用」弹窗出现');
    expect(find.text(L10n.gettingStarted), findsOneWidget);
    expect(okButton, findsOneWidget);

    await tester.tap(okButton);
    await waitGone(tester, '「开始使用」弹窗关闭', find.text(L10n.gettingStarted));
    await waitGone(tester, '「知道了」按钮随弹窗消失', okButton);
    await pumpFrames(tester, frames: 8);
    session.expectNoErrors(tester, '关闭「开始使用」弹窗');

    // 弹窗关掉后主壳与日历首屏仍在。
    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(CalendarScreen), findsOneWidget);
    expect(currentPage(tester), 0);

    // 首启标记已落盘（与 home_shell.dart 的 `_maybeShowLaunchDialogs` 一致）。
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool('onboarded'), isTrue);
    expect(sp.getString('lastSeenVersion'), appVersion);
    session.expectNoErrors(tester, '首启分支收尾');
  });
}
