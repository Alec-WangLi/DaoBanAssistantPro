// app/test/salary_ai_screen_test.dart
//
// AI 填写助手页（v0.15.9；v0.15.11 资料页第三组自动带入）：顶部三步提示、
// 只复制提示词（保留旧行为）、复制提示词 + 我的资料（含自动带入的排班与口径）、
// 填写资料页返回后的摘要 / 再编辑 / 清空。
// 剪贴板用 mock 捕获；所有数字与排班为虚构示例，不含任何真实工资信息。
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/salary_ai_assistant.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/features/salary/salary_ai_brief_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_ai_screen.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/fixed_clock.dart';
import 'support/plugin_channels.dart';

const _config = SalaryConfig(
  mode: SalaryPayMode.monthly,
  basicCents: 500000,
);

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await AppRepository(db).saveSchedule(
    name: '四班两倒',
    anchorDate: DateTime.utc(2026, 9, 1),
    classes: const [
      ShiftClass(name: '白班', startMinute: 8 * 60, endMinute: 20 * 60),
      ShiftClass(
          name: '夜班', startMinute: 20 * 60, endMinute: 8 * 60, isNight: true),
      ShiftClass(name: '休息', isRest: true),
    ],
    cycle: const [0, 1, 2, 2],
    makeCurrent: true,
    teamCount: 1,
    teamNames: const ['我'],
    teamOffsets: const [0],
  );
  return db;
}

Future<List<String>> _pump(WidgetTester tester) async {
  stubPluginChannels();
  SharedPreferences.setMockInitialValues(<String, Object>{
    kSupporterUnlockedKey: true,
    kSalaryEnabledKey: true,
    kSalaryConfigKey: jsonEncode(_config.toJson()),
  });
  final db = await _seedDb();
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
  await tester.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: const MaterialApp(
      home: SalaryAiAssistantScreen(initialConfig: _config),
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

String _summaryText(WidgetTester tester) {
  final finder = find.byWidgetPredicate((w) =>
      w is Text && (w.data ?? '').startsWith('【工资条 · 2026年9月】'));
  return tester.widget<Text>(finder).data!;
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

  testWidgets('填写资料 → 摘要（含自动带入的排班与口径）→ 复制提示词和资料 → 再编辑',
      (tester) async {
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
    final summary = _summaryText(tester);
    expect(summary, contains('【工资条 · 2026年9月】'));
    expect(summary, contains('应发小计：5000 元'));
    expect(summary, contains('岗位工资 5000\n奖金 800'));
    expect(summary, contains('【排班与口径】'));
    expect(summary, contains('排班方式：四班两倒：白班 / 夜班 / 休息 / 休息'));
    expect(summary, contains('每班时长：12 小时'));
    expect(summary, contains('本月：上班 16 个班，其中夜班 8 个'));
    expect(summary, contains('加班费归属：当月排班'));
    expect(summary, contains('工时制度：标准工时'));
    expect(summary, contains('加班基数：基本工资'));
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
    expect(bundle, endsWith(summary));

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
    expect(find.text(summary), findsNothing);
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
