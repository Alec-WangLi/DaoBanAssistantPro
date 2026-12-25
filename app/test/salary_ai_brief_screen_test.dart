// app/test/salary_ai_brief_screen_test.dart
//
// 「填写我的工资资料」页（v0.15.9；v0.15.11 第三组自动带入）：
// 默认上一个自然月、可改月份、自动带入当前排班 / 统计 / 配置口径、切换月份
// 重算、重新带入覆盖手改的自动项、留空项不生成、非法输入拦下、口径 chips、
// 生成后把内存里的 SalaryAiBrief 交回上一页、再编辑回填。
// 全部数字与排班为虚构示例，不含任何真实工资信息。
import 'dart:convert';

import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_choice_chip.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/salary_ai_brief.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/features/salary/salary_ai_brief_screen.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/fixed_clock.dart';
import 'support/plugin_channels.dart';

const _defaultConfig = SalaryConfig(
  mode: SalaryPayMode.monthly,
  basicCents: 500000,
);

const _richConfig = SalaryConfig(
  mode: SalaryPayMode.monthly,
  basicCents: 500000,
  fixedCents: 30000,
  comprehensive: true,
  monthlyStandardMode: MonthlyStandardMode.fixed,
  monthlyStandardMinutes: 10080,
  overtimeNextMonth: true,
  overtimeBaseMode: OvertimeBaseMode.custom,
  overtimeBaseCustomCents: 450000,
  breakMinutesPerShift: 60,
  socialEnabled: true,
  socialBaseMode: SocialBaseMode.manual,
  socialBaseManualCents: 500000,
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

/// 打开资料填写页，返回一个存放 `Navigator.pop` 结果的盒子。
Future<List<SalaryAiBrief?>> _pumpHost(
  WidgetTester tester, {
  SalaryAiBrief? initialBrief,
  SalaryConfig config = _defaultConfig,
}) async {
  stubPluginChannels();
  SharedPreferences.setMockInitialValues(<String, Object>{
    kSupporterUnlockedKey: true,
    kSalaryEnabledKey: true,
    kSalaryConfigKey: jsonEncode(config.toJson()),
  });
  final db = await _seedDb();
  tester.view.physicalSize = const Size(420, 3600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final box = <SalaryAiBrief?>[];
  await tester.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const Key('open-brief'),
              onPressed: () async {
                final r = await Navigator.of(context).push<SalaryAiBrief>(
                  MaterialPageRoute(
                    builder: (_) => SalaryAiBriefScreen(
                        initialBrief: initialBrief, config: config),
                  ),
                );
                box.add(r);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.byKey(const Key('open-brief')));
  await tester.pumpAndSettle();
  return box;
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

Future<void> _tap(WidgetTester tester, Finder f) async {
  await _ensure(tester, f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<String> _textOf(WidgetTester tester, String key) async {
  final f = find.byKey(Key('salary-brief-$key'));
  await _ensure(tester, f);
  return tester.widget<TextField>(f).controller!.text;
}

bool _selected(WidgetTester tester, String key) =>
    tester.widget<GlassChoiceChip>(find.byKey(Key('salary-brief-$key'))).selected;

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() {
    L10n.locale = 'zh';
  });

  testWidgets('默认上一个自然月并自动带入第三组；填应发小计与明细生成资料并返回',
      (tester) async {
    final box = await _pumpHost(tester);
    expect(find.text(L10n.salaryBriefPrivacy), findsOneWidget);
    expect(find.text(L10n.salaryBriefGroupPayslip), findsOneWidget);
    expect(find.text(L10n.salaryBriefGroupTaxApp), findsOneWidget);
    expect(find.text(L10n.salaryBriefGroupSchedule), findsOneWidget);
    // 锚点 2026-10-15 → 上一个自然月是 2026 年 9 月。
    expect(find.text(L10n.yearMonth(DateTime(2026, 9))), findsOneWidget);
    expect(find.text(L10n.salaryBriefAutoHint), findsOneWidget);
    expect(find.byKey(const Key('salary-brief-auto-reload')), findsOneWidget);
    expect(await _textOf(tester, 'pattern'), startsWith('四班两倒：白班 / 夜班'));
    expect(await _textOf(tester, 'workShifts'), '16');
    expect(await _textOf(tester, 'nightShifts'), '8');

    await _enter(tester, 'gross', '5000');
    await _enter(tester, 'items', '岗位工资 5000\n奖金 800');
    await _tap(tester, find.byKey(const Key('salary-brief-submit')));

    expect(find.byType(SalaryAiBriefScreen), findsNothing);
    expect(box, hasLength(1));
    final b = box.single!;
    expect(b.year, 2026);
    expect(b.month, 9);
    expect(b.grossYuan, 5000);
    expect(b.payslipItems, '岗位工资 5000\n奖金 800');
    expect(b.netYuan, isNull);
    expect(b.incomeTaxYuan, isNull);
    expect(b.shiftPattern, startsWith('四班两倒：白班 / 夜班 / 休息 / 休息'));
    expect(b.shiftHours, 12);
    expect(b.workShifts, 16);
    expect(b.nightShifts, 8);
    expect(b.overtimeNextMonth, isFalse);
    expect(b.comprehensive, isFalse);
    expect(b.overtimeBase, SalaryBriefOvertimeBase.basic);
    final text = buildSalaryAiBriefText(b);
    expect(text, contains('【工资条 · 2026年9月】'));
    expect(text, contains('应发小计：5000 元'));
    expect(text, isNot(contains('个税 App')));
    expect(text, contains('【排班与口径】'));
    expect(text, contains('排班方式：四班两倒：白班 / 夜班 / 休息 / 休息'));
    expect(text, contains('每班时长：12 小时'));
    expect(text, contains('本月：上班 16 个班，其中夜班 8 个'));
    await _dispose(tester);
  });

  testWidgets('改月份走月份选择器；空表单与非法数字拦下不关页', (tester) async {
    // 用一份空的旧资料进页（不触发首次自动带入），保留「空表单」校验路径。
    final box = await _pumpHost(
      tester,
      initialBrief: const SalaryAiBrief(year: 2026, month: 9),
    );

    // 空表单：提示至少填一项，页面还在。
    await _tap(tester, find.byKey(const Key('salary-brief-submit')));
    expect(find.text(L10n.salaryBriefEmpty), findsOneWidget);
    expect(find.byType(SalaryAiBriefScreen), findsOneWidget);
    expect(box, isEmpty);

    // 月份行点开选择器 → 选 8 月（第三组按 8 月重算）。
    await _tap(tester, find.byKey(const Key('salary-brief-month')));
    await tester.tap(find.text(L10n.monthShort(8)));
    await tester.pumpAndSettle();
    expect(find.text(L10n.yearMonth(DateTime(2026, 8))), findsOneWidget);
    expect(await _textOf(tester, 'workShifts'), '15');
    expect(await _textOf(tester, 'nightShifts'), '8');

    // 非法金额。
    await _enter(tester, 'gross', 'abc');
    await _tap(tester, find.byKey(const Key('salary-brief-submit')));
    expect(find.text(L10n.salaryBriefInvalidAmount(L10n.salaryBriefFieldGross)),
        findsOneWidget);
    expect(find.byType(SalaryAiBriefScreen), findsOneWidget);

    // 负数金额也不行。
    await _enter(tester, 'gross', '-5');
    await _tap(tester, find.byKey(const Key('salary-brief-submit')));
    expect(find.text(L10n.salaryBriefInvalidAmount(L10n.salaryBriefFieldGross)),
        findsOneWidget);

    // 班数要整数。
    await _enter(tester, 'gross', '5000');
    await _enter(tester, 'workShifts', '1.5');
    await _tap(tester, find.byKey(const Key('salary-brief-submit')));
    expect(
        find.text(L10n.salaryBriefInvalidCount(
            L10n.salaryBriefFieldWorkShifts)),
        findsOneWidget);
    expect(box, isEmpty);
    await _dispose(tester);
  });

  testWidgets('选填与口径：选填留空不生成，0 是填了的值；口径 chips 带出条件字段', (tester) async {
    final box = await _pumpHost(tester);

    // 工资条：只填应发小计。
    await _enter(tester, 'gross', '9800');
    // 个税 App：专项附加填 0（没有扣除也要写明）。
    await _enter(tester, 'special', '0');
    await _enter(tester, 'priorTax', '900');

    // 排班与口径。
    await _enter(tester, 'pattern', '白夜休休');
    await _enter(tester, 'shiftHours', '12');
    await _enter(tester, 'breakMin', '60');
    await _enter(tester, 'workShifts', '15');
    await _enter(tester, 'nightShifts', '7');
    await _tap(tester, find.byKey(const Key('salary-brief-ot-prev')));
    await _tap(tester, find.byKey(const Key('salary-brief-system-comprehensive')));
    // 综合工时 → 出现月标准口径；选固定小时数 → 出现小时输入框。
    expect(find.byKey(const Key('salary-brief-stdHours')), findsNothing);
    await _tap(tester, find.byKey(const Key('salary-brief-std-fixed')));
    expect(find.byKey(const Key('salary-brief-stdHours')), findsOneWidget);
    await _enter(tester, 'stdHours', '168');
    // 加班基数：自定义 → 出现金额输入框。
    await _tap(tester, find.byKey(const Key('salary-brief-otbase-custom')));
    await _enter(tester, 'otCustom', '5000');
    await _tap(tester, find.byKey(const Key('salary-brief-bonus-variable')));
    await _enter(tester, 'socialBase', '5000');
    await _enter(tester, 'notes', '法定节假日照常上班');

    await _tap(tester, find.byKey(const Key('salary-brief-submit')));
    final b = box.single!;
    expect(b.grossYuan, 9800);
    expect(b.netYuan, isNull);
    expect(b.specialDeductionMonthlyYuan, 0);
    expect(b.priorWithheldTaxYuan, 900);
    expect(b.shiftPattern, '白夜休休');
    expect(b.shiftHours, 12);
    expect(b.breakMinutesPerShift, 60);
    expect(b.workShifts, 15);
    expect(b.nightShifts, 7);
    expect(b.overtimeNextMonth, isTrue);
    expect(b.comprehensive, isTrue);
    expect(b.monthlyStandardMode, MonthlyStandardMode.fixed);
    expect(b.monthlyStandardHours, 168);
    expect(b.overtimeBase, SalaryBriefOvertimeBase.custom);
    expect(b.overtimeBaseCustomYuan, 5000);
    expect(b.bonusPattern, SalaryBriefBonusPattern.variableMonthly);
    expect(b.socialBaseYuan, 5000);
    expect(b.housingFundBaseYuan, isNull);
    expect(b.otherNotes, '法定节假日照常上班');

    final text = buildSalaryAiBriefText(b);
    expect(text, contains('应发小计：9800 元'));
    expect(text, isNot(contains('实发')));
    expect(text, contains('专项附加扣除：0 元/月'));
    expect(text, contains('本年此前已预扣个税：900 元'));
    expect(text, contains('排班方式：白夜休休'));
    expect(text, contains('每班时长：12 小时；每班扣休息：60 分钟'));
    expect(text, contains('本月：上班 15 个班，其中夜班 7 个'));
    expect(text, contains('加班费归属：上月排班'));
    expect(text, contains('工时制度：综合计算工时；月标准口径：固定小时数（168 小时）'));
    expect(text, contains('加班基数：自定义金额（5000 元）'));
    expect(text, contains('奖金发放：每月浮动'));
    expect(text, contains('社保缴费基数：5000 元'));
    expect(text, isNot(contains('公积金缴费基数')));
    await _dispose(tester);
  });

  testWidgets('自动带入：排班方式 / 时长 / 班数 / 口径全来自当前排班与配置',
      (tester) async {
    await _pumpHost(tester, config: _richConfig);
    expect(await _textOf(tester, 'pattern'),
        '四班两倒：白班 / 夜班 / 休息 / 休息（周期 4 天；白班 08:00–20:00、夜班 20:00–08:00）');
    expect(await _textOf(tester, 'shiftHours'), '12');
    expect(await _textOf(tester, 'breakMin'), '60');
    expect(await _textOf(tester, 'workShifts'), '16');
    expect(await _textOf(tester, 'nightShifts'), '8');
    expect(await _textOf(tester, 'stdHours'), '168');
    expect(await _textOf(tester, 'otCustom'), '4500');
    expect(await _textOf(tester, 'socialBase'), '5000');
    expect(await _textOf(tester, 'housingBase'), '5000');
    expect(_selected(tester, 'ot-prev'), isTrue);
    expect(_selected(tester, 'system-comprehensive'), isTrue);
    expect(_selected(tester, 'std-fixed'), isTrue);
    expect(_selected(tester, 'otbase-custom'), isTrue);
    await _dispose(tester);
  });

  testWidgets('切换月份：按所选月份重算排班项；配置口径项保留手改', (tester) async {
    await _pumpHost(tester, config: _richConfig);
    expect(await _textOf(tester, 'workShifts'), '16');
    expect(await _textOf(tester, 'nightShifts'), '8');
    await _enter(tester, 'pattern', '手写排班');
    await _enter(tester, 'breakMin', '30');

    // 7 月：周期对齐后 15 个班、7 个夜班。
    await _tap(tester, find.byKey(const Key('salary-brief-month')));
    await tester.tap(find.text(L10n.monthShort(7)));
    await tester.pumpAndSettle();
    expect(find.text(L10n.yearMonth(DateTime(2026, 7))), findsOneWidget);
    expect(await _textOf(tester, 'pattern'), startsWith('四班两倒：白班 / 夜班'));
    expect(await _textOf(tester, 'shiftHours'), '12');
    expect(await _textOf(tester, 'workShifts'), '15');
    expect(await _textOf(tester, 'nightShifts'), '7');
    expect(await _textOf(tester, 'breakMin'), '30',
        reason: '每班扣休息来自配置、不随月份变，手改保留');
    await _dispose(tester);
  });

  testWidgets('重新带入：覆盖手改的自动项，不动工资条数字与奖金发放',
      (tester) async {
    final box = await _pumpHost(tester, config: _richConfig);
    await _enter(tester, 'gross', '5000');
    await _enter(tester, 'pattern', '手写排班');
    await _enter(tester, 'workShifts', '99');
    await _enter(tester, 'otCustom', '4000');
    await _tap(tester, find.byKey(const Key('salary-brief-system-standard')));
    await _tap(tester, find.byKey(const Key('salary-brief-bonus-variable')));
    expect(_selected(tester, 'system-standard'), isTrue);

    await _tap(tester, find.byKey(const Key('salary-brief-auto-reload')));
    expect(await _textOf(tester, 'pattern'), startsWith('四班两倒：白班 / 夜班'));
    expect(await _textOf(tester, 'workShifts'), '16');
    expect(await _textOf(tester, 'otCustom'), '4500');
    expect(await _textOf(tester, 'stdHours'), '168');
    expect(await _textOf(tester, 'gross'), '5000');
    expect(_selected(tester, 'system-comprehensive'), isTrue);
    expect(_selected(tester, 'bonus-variable'), isTrue);

    await _tap(tester, find.byKey(const Key('salary-brief-submit')));
    final b = box.single!;
    expect(b.shiftPattern, startsWith('四班两倒：白班 / 夜班'));
    expect(b.workShifts, 16);
    expect(b.overtimeBaseCustomYuan, 4500);
    expect(b.comprehensive, isTrue);
    expect(b.bonusPattern, SalaryBriefBonusPattern.variableMonthly);
    expect(b.grossYuan, 5000);
    await _dispose(tester);
  });

  testWidgets('再编辑：initialBrief 回填控件与芯片状态，不改直接生成结果一致', (tester) async {
    const original = SalaryAiBrief(
      year: 2026,
      month: 11,
      grossYuan: 5000,
      netYuan: 4200.5,
      incomeTaxYuan: 20,
      payslipItems: '岗位工资 5000',
      taxAppIncomeYuan: 5000,
      specialDeductionMonthlyYuan: 1500,
      priorWithheldTaxYuan: 100,
      shiftPattern: '白夜休休',
      shiftHours: 8,
      breakMinutesPerShift: 30,
      workShifts: 20,
      nightShifts: 5,
      overtimeNextMonth: false,
      comprehensive: true,
      monthlyStandardMode: MonthlyStandardMode.fixed,
      monthlyStandardHours: 176,
      overtimeBase: SalaryBriefOvertimeBase.custom,
      overtimeBaseCustomYuan: 4500,
      bonusPattern: SalaryBriefBonusPattern.oneOffThisMonth,
      socialBaseYuan: 4500,
      housingFundBaseYuan: 4500,
      templateId: 'standard',
      employmentType: SalaryEmploymentType.dispatch,
      taxMode: SalaryIncomeTaxMode.labor,
      yearEndTaxMode: YearEndBonusTaxMode.separate,
      otherNotes: '备注',
    );
    final box = await _pumpHost(tester, initialBrief: original);
    expect(find.text(L10n.yearMonth(DateTime(2026, 11))), findsOneWidget);
    expect(await _textOf(tester, 'gross'), '5000');
    expect(await _textOf(tester, 'net'), '4200.5');
    expect(await _textOf(tester, 'shiftHours'), '8');
    expect(await _textOf(tester, 'breakMin'), '30');
    expect(await _textOf(tester, 'stdHours'), '176');
    expect(await _textOf(tester, 'otCustom'), '4500');
    expect(await _textOf(tester, 'items'), '岗位工资 5000');
    // 条件字段已按旧资料展开。
    expect(find.byKey(const Key('salary-brief-stdHours')), findsOneWidget);
    expect(find.byKey(const Key('salary-brief-otCustom')), findsOneWidget);
    expect(_selected(tester, 'ot-current'), isTrue);
    expect(_selected(tester, 'system-comprehensive'), isTrue);
    expect(_selected(tester, 'std-fixed'), isTrue);
    expect(_selected(tester, 'otbase-custom'), isTrue);
    expect(_selected(tester, 'bonus-oneoff'), isTrue);

    await _tap(tester, find.byKey(const Key('salary-brief-submit')));
    final b = box.single!;
    expect(b.year, 2026);
    expect(b.month, 11);
    expect(b.grossYuan, 5000);
    expect(b.netYuan, 4200.5);
    expect(b.shiftHours, 8);
    expect(b.breakMinutesPerShift, 30);
    expect(b.monthlyStandardHours, 176);
    expect(b.overtimeBaseCustomYuan, 4500);
    expect(b.overtimeNextMonth, isFalse);
    expect(b.bonusPattern, SalaryBriefBonusPattern.oneOffThisMonth);
    expect(b.templateId, 'standard');
    expect(b.employmentType, SalaryEmploymentType.dispatch);
    expect(b.taxMode, SalaryIncomeTaxMode.labor);
    expect(b.yearEndTaxMode, YearEndBonusTaxMode.separate);
    expect(buildSalaryAiBriefText(b), buildSalaryAiBriefText(original));
    await _dispose(tester);
  });
}
