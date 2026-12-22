// app/test/salary_ai_brief_screen_test.dart
//
// 「填写我的工资资料」页（v0.15.9）：默认上一个自然月、可改月份、留空项不
// 生成、非法输入拦下、口径 chips（综合工时 / 月标准 / 加班基数 / 奖金发放）、
// 生成后把内存里的 SalaryAiBrief 交回上一页、再编辑回填。
// 全部数字为虚构示例，不含任何真实工资信息。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_choice_chip.dart';
import 'package:shiftassistantpro/domain/salary_ai_brief.dart';
import 'package:shiftassistantpro/domain/salary_config.dart'
    show MonthlyStandardMode;
import 'package:shiftassistantpro/features/salary/salary_ai_brief_screen.dart';

import 'support/fixed_clock.dart';
import 'support/plugin_channels.dart';

/// 打开资料填写页，返回一个存放 `Navigator.pop` 结果的盒子。
Future<List<SalaryAiBrief?>> _pumpHost(WidgetTester tester,
    {SalaryAiBrief? initialBrief}) async {
  stubPluginChannels();
  tester.view.physicalSize = const Size(420, 3600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final box = <SalaryAiBrief?>[];
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            key: const Key('open-brief'),
            onPressed: () async {
              final r = await Navigator.of(context).push<SalaryAiBrief>(
                MaterialPageRoute(
                  builder: (_) =>
                      SalaryAiBriefScreen(initialBrief: initialBrief),
                ),
              );
              box.add(r);
            },
            child: const Text('open'),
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

  testWidgets('默认上一个自然月；填应发小计与明细生成资料并返回', (tester) async {
    final box = await _pumpHost(tester);
    expect(find.text(L10n.salaryBriefPrivacy), findsOneWidget);
    expect(find.text(L10n.salaryBriefGroupPayslip), findsOneWidget);
    expect(find.text(L10n.salaryBriefGroupTaxApp), findsOneWidget);
    expect(find.text(L10n.salaryBriefGroupSchedule), findsOneWidget);
    // 锚点 2026-10-15 → 上一个自然月是 2026 年 9 月。
    expect(find.text(L10n.yearMonth(DateTime(2026, 9))), findsOneWidget);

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
    final text = buildSalaryAiBriefText(b);
    expect(text, contains('【工资条 · 2026年9月】'));
    expect(text, contains('应发小计：5000 元'));
    expect(text, isNot(contains('个税 App')));
    expect(text, isNot(contains('排班与口径')));
    await _dispose(tester);
  });

  testWidgets('改月份走月份选择器；空表单与非法数字拦下不关页', (tester) async {
    final box = await _pumpHost(tester);

    // 月份行点开选择器 → 选 8 月。
    await _tap(tester, find.byKey(const Key('salary-brief-month')));
    await tester.tap(find.text(L10n.monthShort(8)));
    await tester.pumpAndSettle();
    expect(find.text(L10n.yearMonth(DateTime(2026, 8))), findsOneWidget);

    // 空表单：提示至少填一项，页面还在。
    await _tap(tester, find.byKey(const Key('salary-brief-submit')));
    expect(find.text(L10n.salaryBriefEmpty), findsOneWidget);
    expect(find.byType(SalaryAiBriefScreen), findsOneWidget);
    expect(box, isEmpty);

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
      otherNotes: '备注',
    );
    final box = await _pumpHost(tester, initialBrief: original);
    expect(find.text(L10n.yearMonth(DateTime(2026, 11))), findsOneWidget);
    String textOf(String key) => tester
        .widget<TextField>(find.byKey(Key('salary-brief-$key')))
        .controller!
        .text;
    expect(textOf('gross'), '5000');
    expect(textOf('net'), '4200.5');
    expect(textOf('shiftHours'), '8');
    expect(textOf('breakMin'), '30');
    expect(textOf('stdHours'), '176');
    expect(textOf('otCustom'), '4500');
    expect(textOf('items'), '岗位工资 5000');
    // 条件字段已按旧资料展开。
    expect(find.byKey(const Key('salary-brief-stdHours')), findsOneWidget);
    expect(find.byKey(const Key('salary-brief-otCustom')), findsOneWidget);
    bool selected(String key) =>
        tester.widget<GlassChoiceChip>(find.byKey(Key('salary-brief-$key'))).selected;
    expect(selected('ot-current'), isTrue);
    expect(selected('system-comprehensive'), isTrue);
    expect(selected('std-fixed'), isTrue);
    expect(selected('otbase-custom'), isTrue);
    expect(selected('bonus-oneoff'), isTrue);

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
    expect(buildSalaryAiBriefText(b), buildSalaryAiBriefText(original));
    await _dispose(tester);
  });
}
