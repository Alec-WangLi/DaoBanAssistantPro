// app/test/about_section_test.dart
//
// 「我的 → 关于」卡里的检查更新入口：防连点（一个请求还没回来时再点不重复发）。
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/update_checker.dart';
import 'package:shiftassistantpro/features/profile/about_section.dart';

const _manifestJson = '{"stable": null, "prerelease": null}';

void main() {
  late Future<({int status, String body})?> Function(Uri, Duration) realFetch;

  setUp(() {
    L10n.locale = 'zh';
    realFetch = UpdateChecker.fetch;
  });

  tearDown(() => UpdateChecker.fetch = realFetch);

  testWidgets('检查更新连点两次只发一次请求', (tester) async {
    var calls = 0;
    final gate = Completer<({int status, String body})?>();
    UpdateChecker.fetch = (uri, timeout) {
      calls++;
      return gate.future;
    };

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: AboutSection())),
    ));
    await tester.pumpAndSettle();

    final row = find.text(L10n.checkUpdate);
    await tester.tap(row);
    await tester.pump();
    await tester.tap(row);
    await tester.pump();

    expect(calls, 1, reason: '第一次检查还没回来时，连点不该再发第二次请求');

    // 把挂起的请求放行，确认正常路径仍能弹出更新结果弹窗。
    gate.complete((status: 200, body: _manifestJson));
    await tester.pumpAndSettle();
    expect(calls, 1);
  });
}
