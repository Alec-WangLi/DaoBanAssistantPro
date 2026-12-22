// app/test/salary_ai_screen_test.dart
//
// AI 填写助手页（v0.15.9）：顶部三步提示、只复制提示词（保留旧行为）、
// 复制提示词 + 我的资料、填写资料页返回后的摘要 / 再编辑 / 清空。
// 剪贴板用 mock 捕获；所有数字为虚构示例，不含任何真实工资信息。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/salary_ai_assistant.dart';
import 'package:shiftassistantpro/domain/salary_ai_brief.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/features/salary/salary_ai_brief_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_ai_screen.dart';

import 'support/fixed_clock.dart';
import 'support/plugin_channels.dart';

Future<List<String>> _pump(WidgetTester tester) async {
  stubPluginChannels();
  final copied = <String>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied.add((call.arguments as Map)['text'] as String);
    }
    return null;
  });
  addTearDown(() => messenger
      .setMockMethodCallHandler(SystemChannels.platform, null));
  tester.view.physicalSize = const Size(420, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const MaterialApp(
    home: SalaryAiAssistantScreen(
      initialConfig: SalaryConfig(basicCents: 500000),
    ),
  ));
  await tester.pumpAndSettle();
  return copied;
}

Future<void> _ensure(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final f = find.byKey(Key('salary-brief-$key'));
  await _ensure(tester, f);
  await tester.enterText(f, text);
  await tester.pump();
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
  });
  setUp(() {
    L10n.locale = 'zh';
  });

  testWidgets('顶部三步提示；没有资料时复制提示词和我的资料 = 只复制提示词', (tester) async {
    final copied = await _pump(tester);
    expect(find.text(L10n.salaryAiSteps), findsOneWidget);
    expect(find.byKey(const Key('salary-ai-copy')), findsOneWidget);
    expect(find.byKey(const Key('salary-ai-copy-bundle')), findsOneWidget);
    expect(find.byKey(const Key('salary-ai-brief-open')), findsOneWidget);
    expect(find.text(L10n.salaryBriefSummaryTitle), findsNothing);

    await _ensure(tester, find.byKey(const Key('salary-ai-copy-bundle')));
    await tester.tap(find.byKey(const Key('salary-ai-copy-bundle')));
    await tester.pumpAndSettle();
    expect(copied, hasLength(1));
    expect(copied.single, buildSalaryAiPrompt());

    await _ensure(tester, find.byKey(const Key('salary-ai-copy')));
    await tester.tap(find.byKey(const Key('salary-ai-copy')));
    await tester.pumpAndSettle();
    expect(copied, hasLength(2));
    expect(copied.last, buildSalaryAiPrompt());
    await _dispose(tester);
  });

  testWidgets('填写资料 → 摘要 → 复制提示词和资料 → 再编辑', (tester) async {
    final copied = await _pump(tester);

    await _ensure(tester, find.byKey(const Key('salary-ai-brief-open')));
    await tester.tap(find.byKey(const Key('salary-ai-brief-open')));
    await tester.pumpAndSettle();
    expect(find.byType(SalaryAiBriefScreen), findsOneWidget);

    await _enter(tester, 'gross', '5000');
    await _enter(tester, 'items', '岗位工资 5000\n奖金 800');
    final submit = find.byKey(const Key('salary-brief-submit'));
    await _ensure(tester, submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.byType(SalaryAiBriefScreen), findsNothing);
    expect(find.text(L10n.salaryBriefSummaryTitle), findsOneWidget);
    expect(find.text(L10n.salaryBriefMemoryNote), findsOneWidget);
    const expected = SalaryAiBrief(
      year: 2026,
      month: 9,
      grossYuan: 5000,
      payslipItems: '岗位工资 5000\n奖金 800',
    );
    final expectedText = buildSalaryAiBriefText(expected);
    expect(find.text(expectedText), findsOneWidget);
    expect(find.text(L10n.salaryAiBriefEdit), findsOneWidget);
    expect(find.byKey(const Key('salary-ai-brief-clear')), findsOneWidget);

    // 复制提示词和我的资料 = 提示词 + 分隔线 + 资料文本。
    await _ensure(tester, find.byKey(const Key('salary-ai-copy-bundle')));
    await tester.tap(find.byKey(const Key('salary-ai-copy-bundle')));
    await tester.pumpAndSettle();
    final bundle = copied.last;
    expect(bundle, startsWith(buildSalaryAiPrompt()));
    expect(bundle, contains(L10n.salaryAiBundleDivider));
    expect(bundle, contains('以下是我的工资信息：'));
    expect(bundle, endsWith(expectedText));
    expect(bundle, buildSalaryAiBundleText(expected));

    // 「只复制提示词」仍只复制提示词（不带资料）。
    await _ensure(tester, find.byKey(const Key('salary-ai-copy')));
    await tester.tap(find.byKey(const Key('salary-ai-copy')));
    await tester.pumpAndSettle();
    expect(copied.last, buildSalaryAiPrompt());
    expect(copied.last, isNot(contains('应发小计')));

    // 再编辑：回填上次填写的值，改完返回摘要跟着变。
    await _ensure(tester, find.byKey(const Key('salary-ai-brief-open')));
    await tester.tap(find.byKey(const Key('salary-ai-brief-open')));
    await tester.pumpAndSettle();
    expect(find.byType(SalaryAiBriefScreen), findsOneWidget);
    final grossField = tester
        .widget<TextField>(find.byKey(const Key('salary-brief-gross')));
    expect(grossField.controller!.text, '5000');
    await _enter(tester, 'gross', '6000');
    await _ensure(tester, submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text(expectedText), findsNothing);
    expect(find.textContaining('应发小计：6000 元'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('清空资料：摘要消失，复制提示词和我的资料退回只复制提示词', (tester) async {
    final copied = await _pump(tester);
    await _ensure(tester, find.byKey(const Key('salary-ai-brief-open')));
    await tester.tap(find.byKey(const Key('salary-ai-brief-open')));
    await tester.pumpAndSettle();
    await _enter(tester, 'gross', '5000');
    final submit = find.byKey(const Key('salary-brief-submit'));
    await _ensure(tester, submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text(L10n.salaryBriefSummaryTitle), findsOneWidget);

    final clear = find.byKey(const Key('salary-ai-brief-clear'));
    await _ensure(tester, clear);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.text(L10n.salaryBriefSummaryTitle), findsNothing);
    expect(find.textContaining('应发小计：5000 元'), findsNothing);
    expect(find.text(L10n.salaryBriefCleared), findsOneWidget);
    expect(find.text(L10n.salaryAiBriefOpen), findsOneWidget);

    await _ensure(tester, find.byKey(const Key('salary-ai-copy-bundle')));
    await tester.tap(find.byKey(const Key('salary-ai-copy-bundle')));
    await tester.pumpAndSettle();
    expect(copied.last, buildSalaryAiPrompt());
    await _dispose(tester);
  });
}
