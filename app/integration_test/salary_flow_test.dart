// app/integration_test/salary_flow_test.dart
//
// 工资核心链路（真实模拟器 / 真实 DB / 真实 prefs 写入）：
//   预置 supporterUnlocked=true、salaryEnabled=true、salaryConfig=''（空配置）
//   → 冷启动日历 → 顶栏「统计」→ 统计页工资入口卡（stats-salary-entry）
//   → 工资页空态 → 模板向导 3 步（标准月薪 → 填基本工资 8000 → 社保个税开关
//     关→开 → 预览应发 / 到手）→ 保存回工资页出数字（与预览一致）
//   → 工资设置（模板布局）勾项取消 / 恢复 + 展开高级设置 → 保存 → 回工资页
//   → 读 prefs 核对配置落盘。
// 只断言流程走通与界面数字一致（金额是虚构输入），不测税率口径（由
// `flutter test` 的 salary_* 套件守）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_choice_chip.dart';
import 'package:shiftassistantpro/core/widgets/glass_switch.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/features/home/home_shell.dart';
import 'package:shiftassistantpro/features/salary/salary_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_settings_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_template_wizard.dart';
import 'package:shiftassistantpro/features/stats/stats_screen.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('工资模板向导 → 工资页出数 → 模板设置勾项并保存', (tester) async {
    final session = await launchApp(prefs: const <String, Object>{
      'supporterUnlocked': true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: '',
    });

    await pumpUntil(
      tester,
      '主壳、日历首屏与网格',
      () =>
          find.byType(HomeShell).evaluate().isNotEmpty &&
          find.byType(CalendarScreen).evaluate().isNotEmpty &&
          find.byKey(const Key('calendar-grid')).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 10);
    session.expectNoErrors(tester, '冷启动到日历');

    // 日历顶栏「统计」入口 → 统计页。
    final statsButton = find.byTooltip(L10n.statistics);
    await waitFor(tester, '日历顶栏「统计」入口', statsButton);
    await tester.tap(statsButton.first);
    await waitFor(tester, '统计页', find.byType(StatsScreen));
    await pumpFrames(tester, frames: 10);

    // 工资入口卡：只有 supporterUnlocked && salaryEnabled 生效后才渲染。
    final statsList = find
        .descendant(of: find.byType(StatsScreen), matching: find.byType(ListView))
        .first;
    final entryCard = find.byKey(const Key('stats-salary-entry'));
    await pumpUntil(
      tester,
      '统计页工资入口卡（支持者 + 工资开关生效）',
      () => entryCard.evaluate().isNotEmpty,
    );
    session.expectNoErrors(tester, '打开统计页');
    await revealAndTap(tester, entryCard, scrollable: statsList);

    // 工资页空态 → 模板向导。
    final salaryList = find
        .descendant(of: find.byType(SalaryScreen), matching: find.byType(ListView))
        .first;
    await pumpUntil(
      tester,
      '工资页空态（模板入口）',
      () =>
          find.byType(SalaryScreen).evaluate().isNotEmpty &&
          find.byKey(const Key('salary-template-start')).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 10);
    session.expectNoErrors(tester, '打开工资页');
    await revealAndTap(tester, find.byKey(const Key('salary-template-start')),
        scrollable: salaryList);

    final wizardList = find
        .descendant(
            of: find.byType(SalaryTemplateWizardScreen),
            matching: find.byType(ListView))
        .first;
    await pumpUntil(
      tester,
      '模板向导第 1 步',
      () =>
          find.byType(SalaryTemplateWizardScreen).evaluate().isNotEmpty &&
          find
              .byKey(const Key('salary-wizard-template-standard'))
              .evaluate()
              .isNotEmpty,
    );
    await pumpFrames(tester, frames: 10);

    // 第 1 步：选「标准月薪」→ 下一步。
    await revealAndTap(
        tester, find.byKey(const Key('salary-wizard-template-standard')),
        scrollable: wizardList);
    await revealAndTap(tester, find.byKey(const Key('salary-wizard-next')),
        scrollable: wizardList);
    await waitFor(tester, '向导第 2 步（填核心）',
        find.byKey(const Key('salary-wizard-basic')));
    await pumpFrames(tester, frames: 8);

    // 第 2 步：填基本工资 8000；社保个税开关关 → 开。
    final basic = find.byKey(const Key('salary-wizard-basic'));
    await reveal(tester, basic, scrollable: wizardList);
    await tester.enterText(basic, '8000');
    await dismissKeyboard(tester);
    final socialTax = find.byKey(const Key('salary-wizard-social-tax'));
    await reveal(tester, socialTax, scrollable: wizardList);
    expect(tester.widget<GlassSwitch>(socialTax).value, isTrue);
    await tester.tap(socialTax);
    await pumpFrames(tester, frames: 4);
    expect(tester.widget<GlassSwitch>(socialTax).value, isFalse,
        reason: '关掉社保个税开关后应变为未开启');
    await tester.tap(socialTax);
    await pumpFrames(tester, frames: 4);
    expect(tester.widget<GlassSwitch>(socialTax).value, isTrue,
        reason: '再点一下应恢复开启');
    session.expectNoErrors(tester, '向导第 2 步');
    await revealAndTap(tester, find.byKey(const Key('salary-wizard-next')),
        scrollable: wizardList);

    // 第 3 步：本月预览（应发 / 到手）。
    final previewGrossFinder = find.byKey(const Key('salary-wizard-preview-gross'));
    await waitFor(tester, '向导第 3 步预览', previewGrossFinder);
    await pumpFrames(tester, frames: 8);
    final previewGross = tester.widget<Text>(previewGrossFinder).data!;
    expect(previewGross, contains('¥'), reason: '预览应发应是金额，不是占位符');
    final previewNetFinder = find.byKey(const Key('salary-wizard-preview-net'));
    await reveal(tester, previewNetFinder, scrollable: wizardList);
    final previewNet = tester.widget<Text>(previewNetFinder).data!;
    expect(previewNet, contains('¥'), reason: '开启社保个税后应有到手预览');
    session.expectNoErrors(tester, '向导第 3 步');

    // 保存 → 回工资页。
    await revealAndTap(tester, find.byKey(const Key('salary-wizard-save')),
        scrollable: wizardList);
    await pumpUntil(
      tester,
      '保存后回到工资页并出数',
      () =>
          find.byType(SalaryTemplateWizardScreen).evaluate().isEmpty &&
          find.byType(SalaryScreen).evaluate().isNotEmpty &&
          find.byKey(const Key('salary-gross')).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 10);
    session.expectNoErrors(tester, '向导保存回工资页');
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        previewGross);
    expect(tester.widget<Text>(find.byKey(const Key('salary-net'))).data,
        previewNet);

    // 明细卡：应发行 / 到手行。
    await reveal(tester, find.byKey(const Key('salary-gross-row')),
        scrollable: salaryList);
    expect(find.byKey(const Key('salary-gross-row')), findsOneWidget);
    expect(find.byKey(const Key('salary-net-row')), findsOneWidget);

    // 打开工资设置页（模板布局）。
    await tester.tap(find.byKey(const Key('salary-settings-button')));
    await pumpUntil(
      tester,
      '工资设置页（模板布局）',
      () =>
          find.byType(SalarySettingsScreen).evaluate().isNotEmpty &&
          find.byKey(const Key('salary-template-card')).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 10);
    session.expectNoErrors(tester, '打开工资设置页');

    final settingsList = find
        .descendant(
            of: find.byType(SalarySettingsScreen),
            matching: find.byType(ListView))
        .first;
    // 勾项：取消「固定补贴」→ 再勾回（状态真的翻转）。
    final fixedItem = find.byKey(const Key('salary-item-fixed'));
    await reveal(tester, fixedItem, scrollable: settingsList);
    final itemWasSelected = tester.widget<GlassChoiceChip>(fixedItem).selected;
    await tester.tap(fixedItem);
    await pumpFrames(tester, frames: 6);
    expect(tester.widget<GlassChoiceChip>(fixedItem).selected, !itemWasSelected,
        reason: '点勾项后选中态应翻转');
    await tester.tap(fixedItem);
    await pumpFrames(tester, frames: 6);
    expect(tester.widget<GlassChoiceChip>(fixedItem).selected, itemWasSelected,
        reason: '再点一下应恢复原选中态');

    // 高级设置默认折叠 → 展开。
    final advancedToggle = find.byKey(const Key('salary-advanced-toggle'));
    await reveal(tester, advancedToggle, scrollable: settingsList);
    await tester.tap(advancedToggle);
    await pumpFrames(tester, frames: 6);
    session.expectNoErrors(tester, '模板设置页交互');

    // 保存 → 回工资页；prefs 配置与工资页数字一致。
    await revealAndTap(tester, find.byKey(const Key('salary-save-button')),
        scrollable: settingsList);
    await pumpUntil(
      tester,
      '设置保存后回到工资页',
      () =>
          find.byType(SalarySettingsScreen).evaluate().isEmpty &&
          find.byType(SalaryScreen).evaluate().isNotEmpty,
    );
    await pumpFrames(tester, frames: 10);
    session.expectNoErrors(tester, '模板设置保存');

    final sp = await SharedPreferences.getInstance();
    final cfg = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(cfg.templateId, 'standard');
    expect(cfg.basicCents, 800000);
    expect(cfg.socialEnabled, isTrue);
    expect(cfg.taxEnabled, isTrue);

    await reveal(tester, find.byKey(const Key('salary-gross')),
        scrollable: salaryList, dy: 240);
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        previewGross);
    session.expectNoErrors(tester, '工资链路收尾');
  });
}
