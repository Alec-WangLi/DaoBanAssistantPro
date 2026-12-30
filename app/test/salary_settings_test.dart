// app/test/salary_settings_test.dart
//
// 工资设置页：保存落盘 prefs JSON 并 pop、非法输入拦下不写、恢复默认二次
// 确认、切换计薪方式、工序增删、时薪制反推时薪回填。
import 'dart:convert';

import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_action_button.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_model.dart';
import 'package:shiftassistantpro/features/salary/salary_settings_screen.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/fixed_clock.dart';
import 'support/plugin_channels.dart';

Future<AppDatabase> _emptyDb() async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

Future<void> _pump(WidgetTester tester, AppDatabase db, {Size? size}) async {
  stubPluginChannels();
  tester.view.physicalSize = size ?? const Size(420, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ProviderScope(
    key: ValueKey(db),
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      home: Consumer(
        builder: (context, ref, _) {
          // 先让 appSettingsProvider 完成异步读盘，再进设置页。
          ref.watch(appSettingsProvider);
          return Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: GlassActionButton(
              key: const Key('open-settings'),
              label: 'open',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const SalarySettingsScreen())),
            ),
          ),
        ),
      );
        },
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('open-settings')));
  await tester.pumpAndSettle();
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
  } else {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
  }
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final f = find.byKey(Key('salary-field-$key'));
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200,
        scrollable: find.byType(Scrollable).last);
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.enterText(f, text);
  await tester.pump();
}

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() {
    L10n.locale = 'zh';
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
    });
  });

  testWidgets('默认月薪制：填基本工资保存 → 写 prefs JSON 并关闭设置页', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);

    expect(find.text(L10n.salaryModeMonthly), findsOneWidget);
    await _enter(tester, 'basic', '5000');
    await _enter(tester, 'fixed', '300');
    await _enter(tester, 'name', '李四');
    await _tap(tester, find.byKey(const Key('salary-save-button')));

    expect(find.byType(SalarySettingsScreen), findsNothing,
        reason: '保存成功后设置页自动关闭');
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.basicCents, 500000);
    expect(cfg.fixedCents, 30000);
    expect(cfg.name, '李四');
    expect(cfg.mode, SalaryPayMode.monthly);
    expect(cfg.isConfigured, isTrue);

    await _dispose(tester);
  });

  testWidgets('非法输入：基本工资填负数 / 字母被拦下，不写 prefs、不关页', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);

    await _enter(tester, 'basic', '-5');
    await _tap(tester, find.byKey(const Key('salary-save-button')));
    expect(find.byType(SalarySettingsScreen), findsOneWidget);
    expect(find.text(L10n.salaryInvalidNumber(L10n.salaryBasicSalary)),
        findsWidgets);
    var sp = await SharedPreferences.getInstance();
    expect(sp.getString(kSalaryConfigKey), isNull);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _enter(tester, 'basic', 'abc');
    await _tap(tester, find.byKey(const Key('salary-save-button')));
    expect(find.byType(SalarySettingsScreen), findsOneWidget);
    sp = await SharedPreferences.getInstance();
    expect(sp.getString(kSalaryConfigKey), isNull);

    await _dispose(tester);
  });

  testWidgets('恢复默认：先出确认弹窗，确认后写默认配置且留在页内', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
              basicCents: 500000, fixedCents: 100000, name: '王五')
          .toJson()),
    });
    final db = await _emptyDb();
    await _pump(tester, db);
    await tester.ensureVisible(find.byKey(const Key('salary-field-basic')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('salary-field-basic')))
            .controller!
            .text,
        '5000',
        reason: '初始配置的 5000 元要带进表单');

    await _tap(tester, find.byKey(const Key('salary-reset-button')));
    expect(find.text(L10n.salaryResetTitle), findsOneWidget);
    // 先取消：什么都不变。
    await _tap(tester, find.text(L10n.cancel));
    final sp = await SharedPreferences.getInstance();
    expect(parseSalaryConfig(sp.getString(kSalaryConfigKey)).basicCents, 500000);

    await _tap(tester, find.byKey(const Key('salary-reset-button')));
    await _tap(tester, find.byKey(const Key('salary-reset-confirm')));
    final after = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(after.isConfigured, isFalse);
    expect(find.byType(SalarySettingsScreen), findsOneWidget);
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('salary-field-basic')))
            .controller!
            .text,
        '0',
        reason: '表单字段回到默认 0');

    await _dispose(tester);
  });

  testWidgets('切换计薪方式：选时薪 → 出现时薪率字段，保存后 mode=hourly', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);

    await _tap(tester, find.byKey(const Key('salary-mode-hourly')));
    expect(find.byKey(const Key('salary-field-hourly')), findsOneWidget);
    expect(find.byKey(const Key('salary-field-basic')), findsNothing);
    await _enter(tester, 'hourly', '30');
    await _tap(tester, find.byKey(const Key('salary-save-button')));

    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.mode, SalaryPayMode.hourly);
    expect(cfg.hourlyRateCents, 3000);

    await _dispose(tester);
  });

  testWidgets('计件：加工序、编辑、删除；工序表写进数据库', (tester) async {
    final db = await _emptyDb();
    final repo = AppRepository(db);
    await _pump(tester, db);

    await _tap(tester, find.byKey(const Key('salary-mode-piece')));
    expect(find.text(L10n.salaryProcessEmpty), findsOneWidget);

    await _tap(tester, find.byKey(const Key('salary-process-add')));
    await tester.enterText(find.byKey(const Key('salary-process-name')), '车缝');
    await tester.enterText(find.byKey(const Key('salary-process-price')), '2.5');
    await tester.pump();
    await _tap(tester, find.byKey(const Key('salary-process-save')));

    var list = await repo.listPieceProcesses();
    expect(list.length, 1);
    expect(list.single.name, '车缝');
    expect(list.single.unitPriceCents, 250);

    // 编辑。
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(Key('salary-process-edit-${list.single.id}')));
    await tester.enterText(find.byKey(const Key('salary-process-price')), '3');
    await tester.pump();
    await _tap(tester, find.byKey(const Key('salary-process-save')));
    list = await repo.listPieceProcesses();
    expect(list.single.unitPriceCents, 300);

    // 删除（确认弹窗里选「删除」）。
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(Key('salary-process-delete-${list.single.id}')));
    expect(find.text(L10n.salaryProcessDeleteTitle), findsOneWidget);
    await _tap(tester, find.text(L10n.delete));
    expect(await repo.listPieceProcesses(), isEmpty);

    await _dispose(tester);
  });

  testWidgets('反推时薪：填已发加班费算出时薪并回填到入力框', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
              mode: SalaryPayMode.hourly, hourlyRateCents: 0)
          .toJson()),
    });
    final db = await _emptyDb();
    // 10 月 16 天 12h 白班（不扣休息）：每天工作日加班 4h × 150% = 6h 加权。
    await AppRepository(db).saveSchedule(
      name: '两班循环',
      anchorDate: DateTime.utc(2026, 10, 1),
      classes: const [
        ShiftClass(name: '白班', abbr: '白', startMinute: 480, endMinute: 1200),
        ShiftClass(name: '休息', abbr: '休', isRest: true),
      ],
      cycle: const [0, 1],
      makeCurrent: true,
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );
    await _pump(tester, db);

    await _tap(tester, find.byKey(const Key('salary-reverse-open')));
    await tester.enterText(find.byKey(const Key('salary-reverse-paid')), '1000');
    await tester.pump();
    await _tap(tester, find.byKey(const Key('salary-reverse-compute')));
    expect(find.byKey(const Key('salary-reverse-result')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('salary-reverse-apply')));
    await tester.pumpAndSettle();

    final hourlyField =
        tester.widget<TextField>(find.byKey(const Key('salary-field-hourly')));
    final text = hourlyField.controller!.text;
    expect(double.tryParse(text), isNotNull);
    expect(double.parse(text), greaterThan(0));
    expect(double.parse(text), lessThan(200));

    await _dispose(tester);
  });

  testWidgets('反推时薪：带上逐日日期性质覆盖（覆盖为休息日 → 按 200% 加权）', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
              mode: SalaryPayMode.hourly, hourlyRateCents: 0)
          .toJson()),
      // 10 月 1/3/…/31（奇数日）全改休息日：16 个 12h 班一律 200%。
      kSalaryDayOverridesKey: salaryDayOverridesToJson({
        for (var d = 1; d <= 31; d += 2)
          dayNumber(DateTime.utc(2026, 10, d)): SalaryDayKind.restday,
      }),
    });
    final db = await _emptyDb();
    await AppRepository(db).saveSchedule(
      name: '两班循环',
      anchorDate: DateTime.utc(2026, 10, 1),
      classes: const [
        ShiftClass(name: '白班', abbr: '白', startMinute: 480, endMinute: 1200),
        ShiftClass(name: '休息', abbr: '休', isRest: true),
      ],
      cycle: const [0, 1],
      makeCurrent: true,
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );
    await _pump(tester, db);

    await _tap(tester, find.byKey(const Key('salary-reverse-open')));
    await tester.enterText(find.byKey(const Key('salary-reverse-paid')), '1000');
    await tester.pump();
    await _tap(tester, find.byKey(const Key('salary-reverse-compute')));
    // 加权 = 16 天 × 720 分 × 200 = 2,304,000 → 1000 × 6000 / 2,304,000
    // = 2.604 → ¥2.60/小时（不带覆盖的话 10/1、10/3 按法定 300% 算，结果更大）。
    expect(
      tester
          .widget<Text>(find.byKey(const Key('salary-reverse-result')))
          .data,
      L10n.salaryHourlyWagePreview(260),
    );

    await _dispose(tester);
  });

  // ── v0.15.7：新字段 / 次月发加班 / 月标准口径 / 按月补发 / 示例 / AI 助手 ──

  testWidgets('v0.15.7 新字段与开关：保存后全部落盘 prefs JSON', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);

    await _enter(tester, 'basic', '5000');
    await _enter(tester, 'bonus', '1000');
    await _enter(tester, 'otherAdd', '150');
    await _enter(tester, 'otherDeduct', '50');
    await _enter(tester, 'annuity', '200');
    await _tap(tester, find.byKey(const Key('salary-tax-switch')));
    await _enter(tester, 'taxSpecial', '1500');
    await _enter(tester, 'taxOther', '300');
    await _tap(tester, find.byKey(const Key('salary-overtime-next-month-switch')));
    await _tap(tester, find.byKey(const Key('salary-comprehensive-switch')));
    await _tap(tester, find.text(L10n.salaryMonthlyStandardWorkdays));
    expect(find.text(L10n.salaryMonthlyStandardWorkdaysHint), findsOneWidget);

    // 按月补发 / 补扣：月份选择器默认停在锚点月份（2026-10），填 80 元。
    await _tap(tester, find.byKey(const Key('salary-adjust-add')));
    await _tap(tester, find.text(L10n.monthShort(10)));
    await tester.enterText(
        find.byKey(const Key('salary-adjust-amount')), '80');
    await _tap(tester, find.byKey(const Key('salary-adjust-confirm')));
    expect(find.text('2026-10'), findsOneWidget);
    expect(find.text('+¥80'), findsOneWidget);

    await _tap(tester, find.byKey(const Key('salary-save-button')));
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.basicCents, 500000);
    expect(cfg.bonusCents, 100000);
    expect(cfg.otherAddCents, 15000);
    expect(cfg.otherDeductCents, 5000);
    expect(cfg.annuityCents, 20000);
    expect(cfg.taxSpecialMonthlyCents, 150000);
    expect(cfg.taxOtherMonthlyCents, 30000);
    expect(cfg.overtimeNextMonth, isTrue);
    expect(cfg.comprehensive, isTrue);
    expect(cfg.monthlyStandardMode, MonthlyStandardMode.statutoryWorkdays);
    expect(cfg.monthAdjustmentFor(2026, 10), 8000);
    await _dispose(tester);
  });

  testWidgets('v0.15.7 按月补发的金额弹窗：空值 / 0 字被拦下，负数补扣可保存', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(basicCents: 500000).toJson()),
    });
    final db = await _emptyDb();
    await _pump(tester, db);
    await _tap(tester, find.byKey(const Key('salary-adjust-add')));
    await _tap(tester, find.text(L10n.monthShort(10)));
    await _tap(tester, find.byKey(const Key('salary-adjust-confirm')));
    expect(find.text(L10n.salaryMonthAdjustInvalid), findsOneWidget,
        reason: '空值不关弹窗、给出提示');
    await tester.enterText(
        find.byKey(const Key('salary-adjust-amount')), '-40');
    await _tap(tester, find.byKey(const Key('salary-adjust-confirm')));
    expect(find.text('-¥40'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('salary-save-button')));
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.monthAdjustmentFor(2026, 10), -4000);
    await _dispose(tester);
  });

  testWidgets('v0.15.7 虚构示例对照：默认收起，点一下展开，再点收起', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);
    expect(find.text(L10n.salaryExampleLines.first), findsNothing);
    await _tap(tester, find.byKey(const Key('salary-example-toggle')));
    expect(find.text(L10n.salaryExampleLines.first), findsOneWidget);
    expect(find.text(L10n.salaryExampleSubtitle), findsOneWidget);
    await _tap(tester, find.byKey(const Key('salary-example-toggle')));
    expect(find.text(L10n.salaryExampleLines.first), findsNothing);
    await _dispose(tester);
  });

  testWidgets('v0.15.7 AI 填写助手：复制提示词取到完整字段模板', (tester) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final db = await _emptyDb();
    await _pump(tester, db);
    await _tap(tester, find.byKey(const Key('salary-ai-open')));
    expect(find.byKey(const Key('salary-ai-paste-field')), findsOneWidget);
    expect(find.byKey(const Key('salary-ai-apply')), findsNothing,
        reason: '还没解析时不出现「应用到设置」');
    await _tap(tester, find.byKey(const Key('salary-ai-copy')));
    final copied = calls
        .where((c) => c.method == 'Clipboard.setData')
        .map((c) => (c.arguments as Map)['text'] as String)
        .toList();
    expect(copied, isNotEmpty);
    expect(copied.last, contains('basic='));
    expect(copied.last, contains('monthAdjust=2026-11:40'));
    await _dispose(tester);
  });

  testWidgets('v0.15.7 AI 填写助手：粘贴 → 解析预览 → 应用到设置表单 → 保存', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);
    await _tap(tester, find.byKey(const Key('salary-ai-open')));
    await tester.enterText(
      find.byKey(const Key('salary-ai-paste-field')),
      'basic=5000\nfixed=800\nmonthAdjust=2026-10:80\nunknownField=1\n',
    );
    await tester.pump();
    await _tap(tester, find.byKey(const Key('salary-ai-parse')));

    expect(
      find.text(L10n.salaryAiChangeLine(
          L10n.salaryBasicSalary, formatYuan(0), formatYuan(500000))),
      findsOneWidget,
    );
    expect(
      find.text(L10n.salaryAiChangeLine(
          L10n.salaryFixedAllowance, formatYuan(0), formatYuan(80000))),
      findsOneWidget,
    );
    expect(find.text(L10n.salaryAiIgnoredTitle), findsOneWidget);
    expect(find.text('unknownfield=1'), findsOneWidget);

    await _tap(tester, find.byKey(const Key('salary-ai-apply')));
    expect(find.byKey(const Key('salary-ai-paste-field')), findsNothing,
        reason: '应用后回到设置页');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('salary-field-basic')))
          .controller!
          .text,
      '5000',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('salary-field-fixed')))
          .controller!
          .text,
      '800',
    );
    expect(find.text('+¥80'), findsOneWidget);

    await _tap(tester, find.byKey(const Key('salary-save-button')));
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.basicCents, 500000);
    expect(cfg.fixedCents, 80000);
    expect(cfg.monthAdjustmentFor(2026, 10), 8000);
    await _dispose(tester);
  });

  testWidgets('v0.15.7 AI 填写助手：无可用字段时提示且不出现应用按钮', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);
    await _tap(tester, find.byKey(const Key('salary-ai-open')));
    await tester.enterText(
        find.byKey(const Key('salary-ai-paste-field')), '我看不出这些信息。');
    await tester.pump();
    await _tap(tester, find.byKey(const Key('salary-ai-parse')));
    expect(find.byKey(const Key('salary-ai-apply')), findsNothing);
    expect(find.text(L10n.salaryAiParseFailed), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('v0.15.8 AI 预览：逐项勾选、把已有值改成 0 的红字提醒、说明与未变字段折叠',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(const SalaryConfig(
        basicCents: 435000,
        fixedCents: 30000,
        nightAllowanceCents: 5000,
      ).toJson()),
    });
    final db = await _emptyDb();
    await _pump(tester, db);
    await _tap(tester, find.byKey(const Key('salary-ai-open')));
    await tester.enterText(
      find.byKey(const Key('salary-ai-paste-field')),
      '说明：假设本月有夜班，夜班津贴合计 0 元\n'
      'basic=4350\n'
      'fixed=500\n'
      'night=0\n'
      'comprehensive=true\n'
      'unknownField=1\n',
    );
    await tester.pump();
    await _tap(tester, find.byKey(const Key('salary-ai-parse')));

    // 说明行不混进「没认出的行」；未变字段不列进改动。
    expect(find.text(L10n.salaryAiNotesTitle), findsOneWidget);
    expect(find.text(L10n.salaryAiUnchangedTitle), findsOneWidget);
    expect(find.text(L10n.salaryAiIgnoredTitle), findsOneWidget);
    expect(find.text('unknownfield=1'), findsOneWidget);
    final unchangedLine =
        L10n.salaryAiSameLine(L10n.salaryBasicSalary, formatYuan(435000));
    expect(find.text(unchangedLine), findsNothing, reason: '未变字段默认折叠');
    await _tap(tester, find.byKey(const Key('salary-ai-unchanged-toggle')));
    expect(find.text(unchangedLine), findsOneWidget);

    final noteLine = '说明：假设本月有夜班，夜班津贴合计 0 元';
    expect(find.text(noteLine), findsNothing, reason: '说明默认折叠');
    await _tap(tester, find.byKey(const Key('salary-ai-notes-toggle')));
    expect(find.text(noteLine), findsOneWidget);

    // 三行改动默认全选；night 会把已有的非零值改成 0，带红字提醒。
    expect(find.text(L10n.salaryAiNeedsConfirm), findsOneWidget);
    expect(find.text(L10n.salaryAiSelectedSummary(3, 3)), findsOneWidget);
    await _tap(tester, find.byKey(const Key('salary-ai-row-night')));
    expect(find.text(L10n.salaryAiSelectedSummary(2, 3)), findsOneWidget);

    await _tap(tester, find.byKey(const Key('salary-ai-apply')));
    expect(find.byKey(const Key('salary-ai-paste-field')), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('salary-field-basic')))
          .controller!
          .text,
      '4350',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('salary-field-fixed')))
          .controller!
          .text,
      '500',
    );
    await _tap(tester, find.byKey(const Key('salary-save-button')));
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.basicCents, 435000);
    expect(cfg.fixedCents, 50000);
    expect(cfg.comprehensive, isTrue);
    expect(cfg.nightAllowanceCents, 5000, reason: '没勾选的字段保持原值');
    await _dispose(tester);
  });

  testWidgets('v0.15.8 AI 预览：全部取消勾选后应用按钮不可用', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);
    await _tap(tester, find.byKey(const Key('salary-ai-open')));
    await tester.enterText(
        find.byKey(const Key('salary-ai-paste-field')), 'basic=5000\n');
    await tester.pump();
    await _tap(tester, find.byKey(const Key('salary-ai-parse')));
    await _tap(tester, find.byKey(const Key('salary-ai-row-basic')));
    expect(find.text(L10n.salaryAiSelectedSummary(0, 1)), findsOneWidget);
    final btn = tester.widget<GlassActionButton>(
        find.byKey(const Key('salary-ai-apply')));
    expect(btn.onPressed, isNull);
    await _dispose(tester);
  });

  // ── v0.15.9：默认月度奖金标签与提示、两个新 map 的保留 / 清空 ─────────────

  testWidgets('v0.15.9 奖金标签与提示；保存保留月度覆盖与年终奖，恢复默认清空', (tester) async {
    const initial = SalaryConfig(
      basicCents: 500000,
      bonusCents: 100000,
      monthlyBonusOverrides: {202610: 80000},
      yearEndBonuses: {202612: 500000},
      monthAdjustments: {202610: 8000},
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(initial.toJson()),
    });
    final db = await _emptyDb();
    await _pump(tester, db);

    expect(find.text(L10n.salaryDefaultBonusLabel), findsOneWidget);
    expect(find.text(L10n.salaryDefaultBonusHint), findsOneWidget);
    await _tap(tester, find.byKey(const Key('salary-save-button')));

    var sp = await SharedPreferences.getInstance();
    var cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.basicCents, 500000);
    expect(cfg.monthlyBonusOverrides, {202610: 80000});
    expect(cfg.yearEndBonuses, {202612: 500000});
    expect(cfg.monthAdjustments, {202610: 8000});
    expect(find.byType(SalarySettingsScreen), findsNothing);
    // v0.15.14 表单多了「桌面小组件」分组，页面变高，恢复默认按钮落进了浮动提示条
    // 的位置 —— 等「已保存」那条（2 秒）自动收起再重新进入。
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // 重新进入 → 恢复默认：两个新 map 与按月补发一起清空。
    await tester.tap(find.byKey(const Key('open-settings')));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('salary-reset-button')));
    await _tap(tester, find.byKey(const Key('salary-reset-confirm')));
    sp = await SharedPreferences.getInstance();
    cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.isConfigured, isFalse);
    expect(cfg.monthlyBonusOverrides, isEmpty);
    expect(cfg.yearEndBonuses, isEmpty);
    expect(cfg.monthAdjustments, isEmpty);
    await _dispose(tester);
  });

  testWidgets('v0.15.9 AI 应用回填表单后再保存：保留月度覆盖与年终奖', (tester) async {
    const initial = SalaryConfig(
      basicCents: 500000,
      monthlyBonusOverrides: {202610: 80000},
      yearEndBonuses: {202612: 500000},
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(initial.toJson()),
    });
    final db = await _emptyDb();
    await _pump(tester, db);
    await _tap(tester, find.byKey(const Key('salary-ai-open')));
    await tester.enterText(
        find.byKey(const Key('salary-ai-paste-field')), 'fixed=800\n');
    await tester.pump();
    await _tap(tester, find.byKey(const Key('salary-ai-parse')));
    await _tap(tester, find.byKey(const Key('salary-ai-apply')));
    await _tap(tester, find.byKey(const Key('salary-save-button')));

    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.basicCents, 500000);
    expect(cfg.fixedCents, 80000);
    expect(cfg.monthlyBonusOverrides, {202610: 80000});
    expect(cfg.yearEndBonuses, {202612: 500000});
    await _dispose(tester);
  });

  // ── v0.15.14：发薪日 + 桌面小组件显示预计工资开关 ─────────────────────────

  testWidgets('v0.15.14 发薪日与桌面显示金额开关：默认关、保存落盘', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);

    expect(find.text(L10n.salaryPaydayLabel), findsOneWidget);
    expect(find.text(L10n.salaryWidgetShowAmount), findsOneWidget);
    final sp0 = await SharedPreferences.getInstance();
    expect(sp0.getBool('showSalaryOnWidget'), isNull,
        reason: '显示金额开关默认关（prefs 里没写过）');

    await _enter(tester, 'basic', '5000');
    await _enter(tester, 'payday', '15');
    await _tap(tester, find.byKey(const Key('salary-widget-show-amount-switch')));
    await _tap(tester, find.byKey(const Key('salary-save-button')));

    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.payday, 15);
    expect(sp.getBool('showSalaryOnWidget'), isTrue);
    await _dispose(tester);
  });

  testWidgets('v0.15.14 发薪日留空 = 未设置（0）；越界值被拦下不写 prefs', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);

    await _enter(tester, 'basic', '5000');
    await _enter(tester, 'payday', '32');
    await _tap(tester, find.byKey(const Key('salary-save-button')));
    expect(find.text(L10n.salaryInvalidNumber(L10n.salaryPaydayLabel)),
        findsOneWidget);
    expect(find.byType(SalarySettingsScreen), findsOneWidget,
        reason: '非法输入不该关掉设置页');
    var sp = await SharedPreferences.getInstance();
    expect(sp.getString(kSalaryConfigKey), isNull,
        reason: '被拦下时不该写 prefs');

    // 改成合法值再保存；然后把发薪日清空 → 0（未设置）。
    await _enter(tester, 'payday', '1');
    await _tap(tester, find.byKey(const Key('salary-save-button')));
    sp = await SharedPreferences.getInstance();
    expect(parseSalaryConfig(sp.getString(kSalaryConfigKey)).payday, 1);

    await tester.tap(find.byKey(const Key('open-settings')));
    await tester.pumpAndSettle();
    await _enter(tester, 'payday', '');
    await _tap(tester, find.byKey(const Key('salary-save-button')));
    sp = await SharedPreferences.getInstance();
    expect(parseSalaryConfig(sp.getString(kSalaryConfigKey)).payday, 0);
    await _dispose(tester);
  });

  // ── 2026-12-30：加班倍率下限 0 + 日薪独立加班基数 ─────────────────────────

  testWidgets('2026-12-30 加班倍率填 0 保存后读回仍是 0，不是 1', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);
    await _enter(tester, 'basic', '5000');
    await _enter(tester, 'rateWd', '0');
    await _enter(tester, 'rateRest', '0');
    await _enter(tester, 'rateHoliday', '0');
    await _tap(tester, find.byKey(const Key('salary-save-button')));
    expect(find.byType(SalarySettingsScreen), findsNothing);
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.overtimeWorkdayPercent, 0);
    expect(cfg.overtimeRestPercent, 0);
    expect(cfg.overtimeHolidayPercent, 0);
    await _dispose(tester);
  });

  testWidgets('2026-12-30 旧表单日薪分支：加班基数默认按日薪；切自定义填金额保存落盘', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);
    await _tap(tester, find.byKey(const Key('salary-mode-daily')));
    await _enter(tester, 'daily', '300');
    expect(find.text(L10n.salaryOvertimeBaseLabel), findsOneWidget);
    expect(find.byKey(const Key('salary-daily-ot-base-daily')),
        findsOneWidget);
    expect(find.byKey(const Key('salary-field-dailyOtBase')), findsNothing,
        reason: '默认按日薪时不显示自定义金额输入框');

    await _tap(tester, find.byKey(const Key('salary-daily-ot-base-custom')));
    expect(find.byKey(const Key('salary-field-dailyOtBase')),
        findsOneWidget);
    await _enter(tester, 'dailyOtBase', '200');
    await _tap(tester, find.byKey(const Key('salary-save-button')));
    expect(find.byType(SalarySettingsScreen), findsNothing);

    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.mode, SalaryPayMode.daily);
    expect(cfg.dailyRateCents, 30000);
    expect(cfg.dailyOvertimeBaseMode, DailyOvertimeBaseMode.custom);
    expect(cfg.dailyOvertimeBaseCustomCents, 20000);
    await _dispose(tester);
  });

  testWidgets('2026-12-30 旧表单日薪分支：不选自定义时保存仍是按日薪', (tester) async {
    final db = await _emptyDb();
    await _pump(tester, db);
    await _tap(tester, find.byKey(const Key('salary-mode-daily')));
    await _enter(tester, 'daily', '300');
    await _tap(tester, find.byKey(const Key('salary-save-button')));
    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.dailyOvertimeBaseMode, DailyOvertimeBaseMode.dailyRate);
    expect(cfg.dailyOvertimeBaseCustomCents, 0);
    await _dispose(tester);
  });
}
