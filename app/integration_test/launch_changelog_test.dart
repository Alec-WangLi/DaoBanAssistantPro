// app/integration_test/launch_changelog_test.dart
//
// 更新后分支：`onboarded=true` 且 `lastSeenVersion` ≠ 当前版本（预置 '0.0.0'）→
// HomeShell 首帧后弹「版本更新」更新日志弹窗（`showChangelogDialog`），点「知道了」
// 能关掉并回到主壳；同时 `lastSeenVersion` 写成当前版本（下次冷启动不再弹）。
// 与首启分支分成两个文件（各自独立进程、各自预置），因为一个文件内不重跑
// `app.main()`。更新 / 节假日联网日键由 baseline 置为今天。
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

  testWidgets('更新后（lastSeenVersion 落后）弹「版本更新」，可关闭并进入主壳',
      (tester) async {
    final session = await launchApp(prefs: const <String, Object>{
      'lastSeenVersion': '0.0.0',
    });

    final okButton = find.text(L10n.ok);
    await pumpUntil(
      tester,
      '主壳与「版本更新」弹窗出现',
      () =>
          find.byType(HomeShell).evaluate().isNotEmpty &&
          find.text(L10n.changelog).evaluate().isNotEmpty &&
          okButton.evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 8);
    session.expectNoErrors(tester, '「版本更新」弹窗出现');
    expect(find.text(L10n.changelog), findsOneWidget);
    expect(okButton, findsOneWidget);

    await tester.tap(okButton);
    await waitGone(tester, '「版本更新」弹窗关闭', find.text(L10n.changelog));
    await waitGone(tester, '「知道了」按钮随弹窗消失', okButton);
    await pumpFrames(tester, frames: 8);
    session.expectNoErrors(tester, '关闭「版本更新」弹窗');

    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(CalendarScreen), findsOneWidget);
    expect(currentPage(tester), 0);

    // 已见版本已写成当前版本（下次不再弹）。
    final sp = await SharedPreferences.getInstance();
    expect(sp.getString('lastSeenVersion'), appVersion);
    session.expectNoErrors(tester, '更新分支收尾');
  });
}
