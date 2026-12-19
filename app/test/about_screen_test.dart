// app/test/about_screen_test.dart
//
// 「关于」页的链接与署名。链接走原生 `openUrl`，这里挂空通道并记录调用，
// 断言地址取的是 `UpdateChecker` 那一份真源，而不是界面里另抄的字符串。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/feedback_links.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/update_checker.dart';
import 'package:shiftassistantpro/features/profile/about_screen.dart';

const _settingsChannel = MethodChannel('com.daoban.shiftassistantpro/settings');

void main() {
  setUp(() => L10n.locale = 'zh');

  testWidgets('关于页列出作者、许可与五个外链', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pumpAndSettle();

    expect(find.text(L10n.aboutDeveloperName), findsOneWidget);
    expect(find.text(L10n.aboutLicenseValue), findsOneWidget);
    expect(find.text(UpdateChecker.siteBase), findsOneWidget);

    // 仓库与 Issues 在首屏之下，滚过去再断言（ListView 是懒构建的）。
    await tester.scrollUntilVisible(find.text(L10n.aboutIssuesValue), 200);
    expect(find.text(UpdateChecker.repoUrl), findsOneWidget);
    expect(find.text(L10n.aboutIssuesValue), findsOneWidget);
  });

  testWidgets('点官网走 openUrl，地址取 siteBase', (tester) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settingsChannel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(_settingsChannel, null));

    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('about-row-website')));
    await tester.pumpAndSettle();

    expect(calls, isNotEmpty);
    expect(calls.last.method, 'openUrl');
    expect((calls.last.arguments as Map)['url'], UpdateChecker.siteBase);
  });
  testWidgets('关于页列出酷安与小红书反馈入口', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
        find.byKey(const Key('about-row-coolapk')), 200);
    expect(find.text(L10n.aboutCoolapk), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('about-row-coolapk')),
            matching: find.text(L10n.aboutCoolapkValue)),
        findsOneWidget);

    await tester.scrollUntilVisible(
        find.byKey(const Key('about-row-xiaohongshu')), 200);
    expect(find.text(L10n.aboutXiaohongshu), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('about-row-xiaohongshu')),
            matching: find.text(L10n.aboutXiaohongshuValue)),
        findsOneWidget);
    expect(FeedbackLinks.xiaohongshu.first,
        contains(FeedbackLinks.xiaohongshuUserId),
        reason: '主页 scheme 必须带分享链接解析出来的 24 位 user_id');
    expect(FeedbackLinks.xiaohongshu.last, contains('/user/profile/'));
  });

  testWidgets('酷安：点按先走 App scheme', (tester) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settingsChannel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(_settingsChannel, null));

    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pumpAndSettle();
    final row = find.byKey(const Key('about-row-coolapk'));
    await tester.scrollUntilVisible(row, 200);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(calls, isNotEmpty);
    expect((calls.last.arguments as Map)['url'], FeedbackLinks.coolapk.first,
        reason: '已装酷安时不该先跳浏览器');
  });

  testWidgets('小红书：两个 App scheme 都打不开时回落主页', (tester) async {
    final calls = <MethodCall>[];
    var failures = 2;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_settingsChannel, (call) async {
      calls.add(call);
      if (failures-- > 0) {
        throw PlatformException(code: 'OPEN_URL_FAILED');
      }
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(_settingsChannel, null));

    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pumpAndSettle();
    final row = find.byKey(const Key('about-row-xiaohongshu'));
    await tester.scrollUntilVisible(row, 200);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(calls, hasLength(3), reason: '主 scheme 失败要试备用 scheme，再回落网页');
    expect((calls.last.arguments as Map)['url'], FeedbackLinks.xiaohongshu.last);
  });
}
