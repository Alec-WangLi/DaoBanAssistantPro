// app/tool/visual/visual_screens.dart
//
// 「要渲染/审计哪些界面、各出哪些变体」只有一份定义，出图与对比度审计共用。
// 两边各写一份清单的话，迟早会有一边漏掉某屏，而漏掉是不会报错的。

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/glass/glass.dart';
import 'package:shiftassistantpro/core/widgets/christmas_celebration.dart';
import 'package:shiftassistantpro/core/widgets/section_heading.dart';
import 'package:shiftassistantpro/core/widgets/glass_action_button.dart';
import 'package:shiftassistantpro/core/widgets/glass_dialog.dart';
import 'package:shiftassistantpro/core/widgets/glass_sheet_header.dart';
import 'package:shiftassistantpro/core/widgets/glass_sheet_panel.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_pickers.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/custom_alarm_rule.dart';
import 'package:shiftassistantpro/domain/recurring_todo.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/piece_work.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/shift_ref.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/alarm/alarm_ringing_screen.dart';
import 'package:shiftassistantpro/features/alarm/alarm_screen.dart';
import 'package:shiftassistantpro/features/alarm/custom_alarm_dialog.dart';
import 'package:shiftassistantpro/features/backup/backup_screen.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/features/calendar/day_extra_sheet.dart';
import 'package:shiftassistantpro/features/calendar/schedule_editor_screen.dart';
import 'package:shiftassistantpro/features/calendar/schedule_management_screen.dart';
import 'package:shiftassistantpro/features/calendar/shift_color_picker.dart';
import 'package:shiftassistantpro/features/calendar/shift_override_picker.dart';
import 'package:shiftassistantpro/features/calendar/shift_template_picker_screen.dart';
import 'package:shiftassistantpro/features/home/home_shell.dart';
import 'package:shiftassistantpro/features/profile/about_screen.dart';
import 'package:shiftassistantpro/features/profile/about_section.dart';
import 'package:shiftassistantpro/features/profile/app_dialogs.dart';
import 'package:shiftassistantpro/features/profile/appearance_screen.dart';
import 'package:shiftassistantpro/features/profile/donate_sheet.dart';
import 'package:shiftassistantpro/features/profile/help_center_screen.dart';
import 'package:shiftassistantpro/features/profile/help_faq_screen.dart';
import 'package:shiftassistantpro/features/profile/log_screen.dart';
import 'package:shiftassistantpro/features/profile/permission_screen.dart';
import 'package:shiftassistantpro/features/profile/profile_screen.dart';
import 'package:shiftassistantpro/features/profile/supporter_screen.dart';
import 'package:shiftassistantpro/features/schedule/recurring_fields.dart';
import 'package:shiftassistantpro/features/schedule/recurring_panel.dart';
import 'package:shiftassistantpro/features/schedule/recurring_series_editor.dart';
import 'package:shiftassistantpro/domain/salary_ai_assistant.dart';
import 'package:shiftassistantpro/domain/salary_ai_brief.dart';
import 'package:shiftassistantpro/features/salary/salary_ai_brief_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_ai_preview.dart';
import 'package:shiftassistantpro/features/salary/salary_ai_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_settings_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_template_wizard.dart';
import 'package:shiftassistantpro/domain/salary_items.dart';
import 'package:shiftassistantpro/features/schedule/schedule_screen.dart';
import 'package:shiftassistantpro/features/stats/export_sheet.dart';
import 'package:shiftassistantpro/features/stats/stats_screen.dart';

import 'visual_harness.dart';
import 'package:shiftassistantpro/core/clock.dart';

/// 一屏的渲染参数。`build` 是异步的，因为编辑器要先把 id 从库里查出来。
typedef VisualScreen = ({
  String slug,
  String title,
  Future<Widget> Function(AppDatabase db) build,
  bool needsOnboardingPrefs,
});

/// 某些屏需要额外的 prefs。用一张**按 slug 查的小表**，而不是往 [VisualScreen]
/// 记录里加字段 —— 只有两屏要它，为它去改三十条记录不划算。
///
/// 液态档那两屏必须走 prefs（而不是只调 `useLiquidGlassTier()`）：屏幕一
/// `ref.watch(appSettingsProvider)` 就会建 notifier → `_load()` 读 prefs →
/// **把档位标志覆盖回去**。这条坑真踩过 —— v0.10.1 收口时那四张「液态档」图
/// 与各自的标准档**逐字节相同**，等于这一档从没被渲染过。
Map<String, Object> screenExtraPrefs(String slug) => switch (slug) {
      '36_home_shell_liquid' ||
      '37_profile_liquid' ||
      '38_alarm_liquid' ||
      '39_todos_liquid' ||
      '47_ringing_liquid' ||
      '48_calendar_lens' =>
        const <String, Object>{'liquidGlass': true},
      // 支持者已解锁态：SupportSection 在 initState 里读 prefs，靠这一行
      // 让工装拍到「信」而不是「锁」。
      '73_support_unlocked' =>
        const <String, Object>{'supporterUnlocked': true},
      // 附加排班：管理页与日历（多排班）都要求支持者解锁 + 功能开关打开。
      '93_additional_management' || '94_calendar_additional' =>
        const <String, Object>{
          'supporterUnlocked': true,
          'overlaySchedules': true,
        },
      // 圣诞外观已打开态：SupporterScreen 从 AppSettings 读这个键。
      '88_supporter_christmas_on' => const <String, Object>{
          'supporterUnlocked': true,
          'christmasTheme': true,
        },
      // 圣诞档的两屏「全页观感」：日历（雪 + 金边胶囊 + 霜底）与主壳
      // （底栏金边、玻璃卡片只轻染）。场景卡本身在 88 页折线下方，靠
      // `visualScrollDown` 拍。
      '89_calendar_frost' || '90_home_frost' ||
      '96_dialog_frost' || '97_sheet_frost' ||
      '100_dialog_frost_long' || '101_sheet_frost_header' =>
        const <String, Object>{'christmasTheme': true},
      // 外观页的圣诞外观入口（v0.14.29）：只有已解锁支持者才看得到这一节。
      '98_appearance_christmas_entry' => const <String, Object>{
          'supporterUnlocked': true,
          'christmasTheme': true,
        },
      // v0.14.31：圣诞过场 + 闹钟 / 待办 / 我的三页挂件 + 重做的三档贺卡。
      '102_christmas_celebration' ||
      '103_alarm_frost' ||
      '104_todos_frost' ||
      '105_todos_frost_empty' ||
      '106_profile_frost' ||
      '107_supporter_scene_frost' ||
      '110_alarm_frost_empty' =>
        const <String, Object>{'christmasTheme': true},
      '108_supporter_scene_festive' => const <String, Object>{
          'supporterUnlocked': true,
          'christmasTheme': true,
          'christmasLook': 2, // ChristmasLook.festive
        },
      '109_supporter_scene_playful' => const <String, Object>{
          'supporterUnlocked': true,
          'christmasTheme': true,
          'christmasLook': 3, // ChristmasLook.playful
        },
      // 工资计算（v0.15.4）：支持者专属开关 + 配置。
      '111_salary_empty' => const <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
        },
      '112_salary_month' => <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
          'salaryConfig': _salaryVisualConfigJson,
        },
      '113_salary_hourly' => <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
          'salaryConfig': _salaryVisualHourlyJson,
        },
      '114_salary_piece' => <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
          'salaryConfig': _salaryVisualPieceJson,
        },
      '115_salary_settings' => <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
          'salaryConfig': _salaryVisualConfigJson,
        },
      '116_supporter_salary_on' => const <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
        },
      '117_salary_ai' => <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
          'salaryConfig': _salaryVisualConfigJson,
        },
      // v0.15.9：资料填写页 / 本月对账卡 / 年度对账卡（样本全部虚构）。
      '119_salary_ai_brief' => const <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
        },
      '120_salary_reconcile' => <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
          'salaryConfig': _salaryVisualReconcileConfigJson(),
          'salaryMonthlyActuals': _salaryVisualMonthlyActualsJson(),
        },
      '121_salary_year_reconcile' => <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
          'salaryConfig': _salaryVisualConfigJson,
          'salaryMonthlyActuals': _salaryVisualYearMonthlyActualsJson(),
          'salaryAnnualActuals': _salaryVisualYearActualsJson(),
        },
      // v0.15.11：资料填写页首次打开 —— 第三组按当前排班 / 统计 / 设置
      // 自动带入（提示行 + 重新带入按钮 + 自动选中的口径芯片）。
      '122_salary_ai_brief_auto' => <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
          'salaryConfig': _salaryVisualBriefAutoConfigJson(),
        },
      // v0.15.17 批次 2：模板向导（选模板步，预选标准月薪）与模板化设置页
      // （勾项 / 自定义加减项 / 高级折叠）。样本全部虚构。
      '123_salary_template_wizard' || '124_salary_settings_template' =>
        <String, Object>{
          'supporterUnlocked': true,
          'salaryEnabled': true,
          'salaryConfig': _salaryVisualTemplateConfigJson,
        },
      _ => const <String, Object>{},
    };

/// 工资模板化设置样本（v0.15.17 批次 2，123 / 124）：标准月薪模板 +
/// 已勾项 + 自定义加减项 + 公积金基数（全部虚构）。
final String _salaryVisualTemplateConfigJson = jsonEncode(const SalaryConfig(
  mode: SalaryPayMode.monthly,
  name: '张三',
  basicCents: 435000,
  fixedCents: 30000,
  bonusCents: 50000,
  nightAllowanceCents: 3000,
  breakMinutesPerShift: 60,
  overtimeBaseMode: OvertimeBaseMode.basic,
  socialEnabled: true,
  socialBaseMode: SocialBaseMode.manual,
  socialBaseManualCents: 435000,
  taxEnabled: true,
  taxSpecialMonthlyCents: 100000,
  templateId: 'standard',
  shownItems: [
    'fixed',
    'bonus',
    'allowance',
    'night',
    'overtime',
    'leave',
    'social',
    'tax',
    'customAdd',
    'customDeduct',
  ],
  customAddItems: [
    SalaryCustomItem(id: 'c1', label: '岗位工资', amountCents: 60000),
  ],
  customDeductItems: [
    SalaryCustomItem(id: 'c1', label: '住宿费', amountCents: 15000),
  ],
).toJson());

/// 月薪配置样本：基本工资 4350、固定补贴 300、夜班按班 30、社保个税都开。
final String _salaryVisualConfigJson = jsonEncode(const SalaryConfig(
  mode: SalaryPayMode.monthly,
  name: '张三',
  basicCents: 435000,
  fixedCents: 30000,
  nightAllowanceCents: 3000,
  breakMinutesPerShift: 60,
  socialEnabled: true,
  taxEnabled: true,
  taxSpecialMonthlyCents: 100000,
).toJson());

/// 时薪配置样本：30 元/小时，夜班按班 30。
final String _salaryVisualHourlyJson = jsonEncode(const SalaryConfig(
  mode: SalaryPayMode.hourly,
  name: '李四',
  hourlyRateCents: 3000,
  nightAllowanceCents: 3000,
).toJson());

/// 计件配置样本。
final String _salaryVisualPieceJson = jsonEncode(const SalaryConfig(
  mode: SalaryPayMode.piece,
  name: '王五',
).toJson());

/// 本月改动与对账样本（120）：默认奖金 1000、本月覆盖 800、年终奖 2000。
/// 月份键用 `appNow()` 的当月 —— 工装不钉时钟，写死月份在换月后就看不到卡了。
String _salaryVisualReconcileConfigJson() {
  final n = appNow();
  final key = n.year * 100 + n.month;
  return jsonEncode(SalaryConfig(
    mode: SalaryPayMode.monthly,
    name: '张三',
    basicCents: 435000,
    fixedCents: 30000,
    bonusCents: 100000,
    monthlyBonusOverrides: {key: 80000},
    yearEndBonuses: {key: 200000},
    nightAllowanceCents: 3000,
    breakMinutesPerShift: 60,
    socialEnabled: true,
    taxEnabled: true,
    taxSpecialMonthlyCents: 100000,
  ).toJson());
}

/// 月度实际收入样本（120）：当月 ¥6,000（虚构；与估算必然有差额）。
String _salaryVisualMonthlyActualsJson() {
  final n = appNow();
  return jsonEncode({'${n.year * 100 + n.month}': 600000});
}

/// 年度对账样本（121）：当年 1、2 月实际收入各 ¥5,000 / ¥5,200（虚构）。
String _salaryVisualYearMonthlyActualsJson() {
  final y = appNow().year;
  return jsonEncode({'${y * 100 + 1}': 500000, '${y * 100 + 2}': 520000});
}

/// 个税 App 全年收入样本（121）：¥62,000（虚构）。
String _salaryVisualYearActualsJson() =>
    jsonEncode({'${appNow().year}': 6200000});

/// 资料页自动带入样本（122）：综合工时 + 固定 168 小时 + 加班下月归属 +
/// 基本+固定补贴作加班基数 + 社保按手填基数 5000（全部虚构），
/// 让第三组的自动带入项在图上都处于「已选中 / 已填」的样子。
String _salaryVisualBriefAutoConfigJson() => jsonEncode(const SalaryConfig(
      mode: SalaryPayMode.monthly,
      name: '张三',
      basicCents: 435000,
      fixedCents: 30000,
      nightAllowanceCents: 3000,
      breakMinutesPerShift: 60,
      comprehensive: true,
      monthlyStandardMode: MonthlyStandardMode.fixed,
      monthlyStandardMinutes: 168 * 60,
      overtimeNextMonth: true,
      overtimeBaseMode: OvertimeBaseMode.basicPlusFixed,
      socialEnabled: true,
      socialBaseMode: SocialBaseMode.manual,
      socialBaseManualCents: 500000,
      taxEnabled: true,
      taxSpecialMonthlyCents: 100000,
    ).toJson());

/// 给 122 号屏（我的工资资料自动带入）造一套两个工作班次时长一致的排班：
/// 默认视觉库里那套「四班三倒」白 / 中 / 夜班时长各不相同，按规则「每班时长」
/// 会留空 —— 那是正确行为，但这一屏想拍到「已带入 12 小时」的样子。
Future<void> makeUniformTwelveHourCurrent(AppDatabase db) async {
  final repo = AppRepository(db);
  await repo.saveSchedule(
    name: '四班两倒',
    anchorDate: dateOnly(appNow()),
    classes: const [
      ShiftClass(
          name: '白班',
          abbr: '白',
          startMinute: 8 * 60,
          endMinute: 20 * 60,
          color: 0xFF4C8DFF),
      ShiftClass(
          name: '夜班',
          abbr: '夜',
          startMinute: 20 * 60,
          endMinute: 8 * 60,
          isNight: true,
          color: 0xFF7A5CFF),
      ShiftClass(
          name: '休息',
          abbr: '休',
          isRest: true,
          color: 0xFF9AA0B4),
    ],
    cycle: const [0, 1, 2, 2],
    makeCurrent: true,
    teamCount: 4,
    teamNames: L10n.defaultTeamNames(4),
    ourTeamIndex: 0,
    teamOffsets: const [0, 1, 2, 3],
  );
}

/// 「我的工资资料」预填样本（119）：全部为虚构数字，只存在页面内存里。
const SalaryAiBrief _salaryVisualBrief = SalaryAiBrief(
  year: 2026,
  month: 11,
  grossYuan: 9800,
  netYuan: 8200.5,
  incomeTaxYuan: 85.25,
  payslipItems: '岗位工资 5000\n奖金 800\n夜班津贴 400',
  taxAppIncomeYuan: 9800,
  specialDeductionMonthlyYuan: 1500,
  taxOtherDeductionItems: '年金 200\n公务交通 200',
  priorWithheldTaxYuan: 900,
  shiftPattern: '白夜休休',
  shiftHours: 12,
  breakMinutesPerShift: 60,
  workShifts: 15,
  nightShifts: 7,
  overtimeNextMonth: true,
  comprehensive: true,
  monthlyStandardMode: MonthlyStandardMode.statutoryWorkdays,
  overtimeBase: SalaryBriefOvertimeBase.basic,
  bonusPattern: SalaryBriefBonusPattern.variableMonthly,
  socialBaseYuan: 5000,
  housingFundBaseYuan: 5000,
  otherNotes: '法定节假日照常上班\n加班费按季度结算',
);

final List<VisualScreen> visualScreens = [
  (
    slug: '00_home_shell',
    title: '主壳',
    build: (db) async => const HomeShell(),
    // 首启弹「使用帮助」、版本变了弹「更新简介」——不置这两个标记，
    // 弹窗会把整个界面盖住，拍到的就不是壳了。
    needsOnboardingPrefs: true,
  ),
  (
    slug: '01_calendar',
    title: '日历',
    build: (db) async => const CalendarScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // **新加的那几颗色落到日历格子上**（v0.11.6）。单测只量得出「描边对卡底的
    // 对比度」，量不出「一整张日历排在一起好不好认」—— 那件事只有出图看得见。
    slug: '56_calendar_new_colors',
    title: '日历 · 新配色',
    build: (db) async {
      await makeNewPaletteShiftCurrent(db);
      return const CalendarScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    slug: '02_editor',
    title: '排班编辑器',
    build: (db) async =>
        ScheduleEditorScreen(scheduleId: await currentScheduleId(db)),
    needsOnboardingPrefs: false,
  ),
  (
    slug: '03_management',
    title: '排班管理',
    build: (db) async => const ScheduleManagementScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    slug: '04_template_picker',
    title: '倒班方式选择',
    build: (db) async => const ShiftTemplatePickerScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    slug: '05_todos',
    title: '待办事项',
    build: (db) async => const ScheduleScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 「今天有一条重复待办」的待办页：循环标记、标题旁的「重复待办」入口、
    // 以及已完成的历史那一条（带删除线）都在这屏。
    slug: '24_todos_recurring',
    title: '待办 · 含重复项',
    build: (db) async {
      await seedRecurringTodo(db);
      return const ScheduleScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 管理面板是**弹层**（命令式、没有可渲染的 widget），要一层薄壳把它弹出来
    // —— 与「开始使用」「使用帮助」那两张同一套路。
    slug: '25_recurring_panel',
    title: '重复待办 · 管理面板',
    build: (db) async {
      await seedRecurringTodo(db);
      final repo = AppRepository(db);
      // 按班次的两条：一条能匹配（显示「下次」），一条名字已不在当前排班表里
      // （显示缺名提示）。
      await repo.addRecurringTodo(
        title: '夜班带工牌',
        repeat: RecurRepeat.shift,
        startDate: dateOnly(appNow()),
        shiftNames: const ['夜班'],
        timeMinute: 19 * 60,
        advanceRemindMinutes: 60,
      );
      await repo.addRecurringTodo(
        title: '旧班次巡检',
        repeat: RecurRepeat.shift,
        startDate: dateOnly(appNow()),
        shiftNames: const ['旧夜班'],
        timeMinute: 9 * 60,
        advanceRemindMinutes: 0,
      );
      return const _DialogHost(showRecurringTodosDialog);
    },
    needsOnboardingPrefs: false,
  ),
  (
    slug: '06_alarm',
    title: '闹钟',
    build: (db) async => const AlarmScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // v0.14.22 自定义闹钟弹窗：标题输入 + 四段重复条 + 「按班次」chips 与两行口径
    // 说明。这是本轮最挤的一块（320 宽 / 特大字号 / 英文 / 小窗都要看）。
    slug: '91_custom_alarm_dialog',
    title: '自定义闹钟 · 编辑（按班次）',
    build: (db) async => const _CustomAlarmDialogHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 闹钟页自定义闹钟列表：带标题的按班次条目（时间 + 标题 / 规则文案）与
    // 全天空态/缺名提示的行高。自定义那段在首屏之下，靠 visualScrollDown 看。
    slug: '92_alarm_custom_shift',
    title: '闹钟 · 自定义（标题 / 按班次）',
    build: (db) async {
      await makeAlarmShowcase(db, count: 1);
      final repo = AppRepository(db);
      await repo.addCustomAlarm(
        hour: 7,
        minute: 0,
        repeatType: customRepeatShift,
        title: '大休出门',
        shiftNames: const ['休班'],
      );
      await repo.addCustomAlarm(
        hour: 6,
        minute: 30,
        repeatType: customRepeatOnce,
        onceDate: dateOnly(appNow()),
        title: '交班',
      );
      return const AlarmScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    slug: '07_profile',
    title: '我的',
    build: (db) async => const ProfileScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 2026-12-03 从「我的」页搬出来的两页：外观子页与权限明细。
    // 新界面必须进屏单（D8）—— 令牌守门看不出「两张卡摆在一起挤不挤」。
    slug: '86_appearance',
    title: '我的 · 外观设置',
    build: (db) async => const AppearanceScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    slug: '87_permissions',
    title: '我的 · 权限检查',
    build: (db) async => const PermissionScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 响铃屏是推在栈顶的全屏页，平时只有闹钟真响才看得到 —— 正因如此，
    // 它的布局（尤其是底部「上滑关闭」滑块）此前没有任何可重复的看图手段。
    slug: '08_ringing',
    title: '响铃',
    build: (db) async => const AlarmRingingScreen(label: '早班'),
    needsOnboardingPrefs: false,
  ),
  (
    // 响铃页的**液态档**（v0.10.13）：那枚「上滑关闭」从手搓的白圆钮换成了真的玻璃药丸。
    // 单开一屏的理由与 `36_home_shell_liquid` 同一套 —— 液态档**必须走 prefs** 才拍得到，
    // 而这一屏的形状（凸出轨道、折边、竖着走的头大尾轻）正是这一轮改的东西。
    slug: '47_ringing_liquid',
    title: '响铃 · 液态玻璃',
    build: (db) async => const AlarmRingingScreen(label: '早班'),
    needsOnboardingPrefs: false,
  ),
  (
    // 「今天带一条按天覆盖」的日历：格子上该有 4dp 小圆点、信息卡班次行该多一颗
    // 「已调整」胶囊。这两处 v0.8.1 出过设计语言偏差（裸文字 vs 胶囊），三道评审
    // 都没拦住 —— 根因就是它们**从没进过屏单，没人真正看过**。这一条补上那个眼睛。
    slug: '10_calendar_adjusted',
    title: '日历 · 已调整',
    build: (db) async {
      await seedTodayOverride(db);
      return const CalendarScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 「调整班次」是**弹层**不是页面：`showShiftOverridePicker` 命令式弹出、没有
    // 可渲染的 widget，所以要一层薄壳把它弹出来（见 `_OverridePickerHost`）。
    slug: '11_override_picker',
    title: '调整班次',
    build: (db) async {
      await seedTodayOverride(db);
      final schedule = await AppRepository(db).getActiveSchedule();
      if (schedule == null) {
        throw StateError('工装种子库里没有当前方案，「调整班次」弹层无从渲染。');
      }
      final today = dateOnly(appNow());
      // 判据照抄 `calendar_screen.dart` 的 `adjustDays`（单日区间那一支）：
      // 这一天被覆盖过 → 命中的那行打勾，底部多一条「恢复轮转」。
      final hasOverride =
          schedule.dayOverrides.containsKey(dayNumber(today));
      return _OverridePickerHost(
        schedule: schedule,
        from: today,
        to: today,
        currentClass: hasOverride ? schedule.shiftOn(today) : null,
        canRestore: hasOverride,
      );
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 「响铃排在上班前一天」的三处标记（班次编辑的钟点块、闹钟列表行、日历
    // 信息卡）只在零点班这类班次上画得出来，而种子库里的夜班是 20:30 上班
    // （当天）—— 不换一套方案，这三处改了也拍不到。见 `makeMidnightShiftCurrent`。
    slug: '12_calendar_midnight',
    title: '日历 · 零点班（响铃在前一天）',
    build: (db) async {
      await makeMidnightShiftCurrent(db);
      return const CalendarScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    slug: '13_editor_midnight',
    title: '排班编辑器 · 零点班',
    build: (db) async {
      await makeMidnightShiftCurrent(db);
      return ScheduleEditorScreen(scheduleId: await currentScheduleId(db));
    },
    needsOnboardingPrefs: false,
  ),
  (
    slug: '14_alarm_midnight',
    title: '闹钟 · 零点班',
    build: (db) async {
      await makeMidnightShiftCurrent(db);
      return const AlarmScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 撞班提示与「按周期长度均分各组起始日」只在这个状态下画得出来
    // （周期 10 天、各班组仍按 1 天错开），见 `makeCrewClashCurrent`。
    slug: '15_editor_crew_clash',
    title: '排班编辑器 · 班组撞班',
    build: (db) async {
      await makeCrewClashCurrent(db);
      return ScheduleEditorScreen(scheduleId: await currentScheduleId(db));
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 「我的模板」那一组只在库里有模板时才出现（首启的用户看不到空分组），
    // 所以要预置两条才拍得到：分组标题旁的「管理」、卡片上现算出来的
    // 「N 天一轮 · N 个班组」副标题。见 `seedMyTemplates`。
    slug: '16_template_picker_mine',
    title: '倒班方式选择 · 我的模板',
    build: (db) async {
      await seedMyTemplates(db);
      return const ShiftTemplatePickerScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    slug: '20_editor_alarm_one',
    title: '排班编辑器 · 一个闹钟',
    build: (db) async {
      await makeAlarmShowcase(db, count: 1);
      return ScheduleEditorScreen(scheduleId: await currentScheduleId(db));
    },
    needsOnboardingPrefs: false,
  ),
  (
    slug: '21_editor_alarm_three',
    title: '排班编辑器 · 三个闹钟（含命名）',
    build: (db) async {
      await makeAlarmShowcase(db, count: 3);
      return ScheduleEditorScreen(scheduleId: await currentScheduleId(db));
    },
    needsOnboardingPrefs: false,
  ),
  (
    slug: '22_editor_alarm_max',
    title: '排班编辑器 · 闹钟到上限（$maxAlarmsPerShift 个）',
    build: (db) async {
      await makeAlarmShowcase(db, count: maxAlarmsPerShift);
      return ScheduleEditorScreen(scheduleId: await currentScheduleId(db));
    },
    needsOnboardingPrefs: false,
  ),
  (
    slug: '23_alarm_two_per_shift',
    title: '闹钟 · 一个班次两个闹钟（含「前一天」）',
    build: (db) async {
      await makeAlarmShowcase(db, count: 2, nightShift: true);
      return const AlarmScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 三档落点在编辑页的读法：**前一天 / 次日 / 不标**三种同屏。v0.11.1 新加的
    // 界面状态，令牌守门看不出「那一行会不会被日前缀挤掉」——只有出图能看。
    slug: '53_editor_alarm_tri_tier',
    title: '排班编辑器 · 闹钟三档落点（前一天 / 当天 / 次日）',
    build: (db) async {
      await makeTriTierAlarmShowcase(db);
      return ScheduleEditorScreen(scheduleId: await currentScheduleId(db));
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 首启弹的那份（三条），与「我的 → 使用帮助」那份完整说明是**两套内容** ——
    // 2026-09-23 之前首启弹的是后者，等于把说明书当欢迎页。
    slug: '17_getting_started',
    title: '开始使用（首启）',
    build: (db) async => const _DialogHost(showGettingStartedDialog),
    needsOnboardingPrefs: false,
  ),
  (
    // 《使用帮助》自 v0.11.17 起是**整页**（从前是弹窗）：一段整体简介 + 九条
    // 功能简介 + 一个进第二层的入口。它是全 app 最长的一屏之一，窄屏上滚起来
    // 才对 —— 弹窗那个形态早该换了。
    slug: '18_help_center',
    title: '使用帮助',
    build: (db) async => const HelpCenterScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 第二层「遇到问题怎么解决」：31 条按用户的诉求排。
    //
    // 这一屏的风险全在长文案上 —— 答案句子比第一级那九条任何一句都长，
    // 窄屏 + 大字号下会不会被吃掉、英文折行后问题与答案还分不分得开，
    // 单测只量得出「两个 Text 的 top 不同」，看不出「读起来乱不乱」。
    slug: '59_help_faq',
    title: '使用帮助 · 遇到问题',
    build: (db) async => const HelpFaqScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // **版本更新**（更新日志）。它是全 app 内容最长的弹窗（十条版本说明），
    // 也一直是「动作行压在正文上」那条毛病的**最坏样本** —— 而它此前
    // **从没进过屏单**：2026-10-01 用户报「它底下有个类似蒙版的东西挡住了正文」，
    // 单测只看得出几何，看不出「正文被齐刷刷切断」有多难看。这一条补上那只眼睛。
    slug: '34_app_info',
    title: '版本更新（更新日志）',
    build: (db) async => const _DialogHost(showChangelogDialog),
    needsOnboardingPrefs: false,
  ),
  (
    // 多排班表按日期衔接：种子给第二套方案一个时段、边界落在**本月 15 日** ——
    // 于是同一张图上左半月的格子画第一套、右半月的画第二套。这一屏是检验
    // 「按天解析」的唯一一只眼睛（单测只看得到断言，看不到「两半张得一样」）。
    slug: '27_calendar_chained',
    title: '日历 · 排班衔接',
    build: (db) async {
      await seedScheduleChain(db);
      return const CalendarScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 排班时段那一节：**其余时间 + 两段**，三种日期说法各出现一次
    //（「其余时间」/「9月15日 ～ 9月30日」/「10月1日 起」），下面接现有的排班表
    // 列表 —— 一页看完「有哪些班表 + 它们怎么排」，正是这一节并进管理页的理由。
    slug: '30_management_timeline',
    title: '排班管理 · 排班时段',
    build: (db) async {
      await seedScheduleChain(db);
      return const ScheduleManagementScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 整月一天班都没有（其余时间设成「无」、又没有段）。
    //
    // v0.14.12 起**不再叠居中指路**（用户 2026-12-07：「一直显示这段时间没有排班，
    // 而且无法关掉」—— 那层正好压住中间两三行日期）。这一屏现在要看的是：
    // 没有班表时网格仍然是一张完整可用的日历（日期、农历、节假日都在），说明只留
    // 底部信息卡那一行。
    slug: '31_calendar_no_schedule',
    title: '日历 · 其余时间为无',
    build: (db) async {
      await seedNoScheduleAtAll(db);
      return const CalendarScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 只有一套「法定班次」（跟随法定节假日）：整月每天都画得出「上班 / 休息」，
    // **不盖指路**（指路只留给真的没有班表的那种）。
    //
    // 这一屏要看的是：那两个字压在 40dp 的格子里放不放得下、上班与休息的颜色
    // 分不分得开、法定节假日那几天红色标记还看不看得见、以及整月一片「上班」
    // 会不会太吵。2026-09-30 用户反馈的那一整类问题（这种班表被当成「没有排班」）
    // 此前**没有任何一屏拍得出来**。
    slug: '32_calendar_blank_schedule',
    title: '日历 · 法定班次（跟随法定节假日）',
    build: (db) async {
      await seedBlankSchedule(db);
      return const CalendarScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 时段弹层（「添加时段」/ 编辑某一段）。
    //
    // **此前没进过屏单** —— 所以「里面那三个标签比同一页打开它的那行还小一档」
    // 一路没人看见，直到用户 2026-10-01 说「字体是不是好像有点小了」。这条按
    // 「新界面一律补进屏单」那条规矩补上：弹层是命令式的、没有可渲染 widget，
    // 得包一层薄壳把它弹出来。
    slug: '33_span_editor',
    title: '排班管理 · 时段弹层',
    build: (db) async => const _SpanEditorHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 液态玻璃档（「我的 → 外观」里那颗开关，默认关）。要拍它是因为这一档的观感
    // 从来没在**正式代码路径**下被看过（见 `screenExtraPrefs` 的说明）。
    // 它同时也是对比度审计的覆盖对象 —— 那正是这条当初漏掉的地方。
    slug: '36_home_shell_liquid',
    title: '主壳 · 液态玻璃',
    build: (db) async => const HomeShell(),
    needsOnboardingPrefs: true,
  ),
  (
    slug: '37_profile_liquid',
    title: '我的 · 液态玻璃',
    build: (db) async => const ProfileScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 列表行是 `enableBlur: false` 的**平填充**，不是玻璃 —— 液态档**不该**给它们
    // 加边光。上一版加了，闹钟页 / 待办页于是变成「一排描了边的框」（用户
    // 2026-10-01 反馈的「边缘不知道是什么情况，有点丑」）。这两屏是那条判据的
    // 常驻护栏。
    slug: '38_alarm_liquid',
    title: '闹钟 · 液态玻璃',
    build: (db) async => const AlarmScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    slug: '39_todos_liquid',
    title: '待办 · 液态玻璃',
    build: (db) async => const ScheduleScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 日历那枚**选中块**在液态档下的样子（v0.10.15）。加了它之后，「液态档里有透镜」
    // 这件事就不再只属于底栏了 —— `glass_tier_test` 里那条原来拿全页数的用例因此
    // 改成了限定在 `glass-nav-bar` 里（红过一次，改的就是那里）。
    //
    // 静止这一屏只是**基线**：这一轮真正要看的是按住与拖动中那两档，
    // 它们在 `render_screens_test.dart` 里（要真手势，进不了这份屏单）。
    slug: '48_calendar_lens',
    title: '日历 · 液态档选中块',
    build: (db) async => const CalendarScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 按月排班（v0.11.15）：编辑器那一屏拍的是**按月那一支**——顶上的二选一分段器、
    // 「每月第 N 天起」的段列表、以及下面几张卡。段列表在班次卡之下，所以它同时
    // 进了 `visualScrollDown`（不滚只看得到预览条与名称卡）。
    slug: '57_editor_monthly',
    title: '排班编辑器 · 按月',
    build: (db) async {
      await makeMonthlyScheduleCurrent(db);
      return ScheduleEditorScreen(scheduleId: await currentScheduleId(db));
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 选择页最底下那两张「从零开始」的卡（按月排班 / 我自己排）。它们在 20 来个
    // 模板卡之后，首屏拍不到 —— 所以这一屏也是靠 `visualScrollDown` 滚到底。
    slug: '58_template_picker_monthly',
    title: '倒班方式选择 · 按月排班',
    build: (db) async => const ShiftTemplatePickerScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 选项弹层（`showGlassOptionPicker`）——**一个件带六个调用点**：贪睡时长、
    // 待办提醒档位（新建 / 编辑各一处）、编辑器两处、待办两处，所以它的头部一改
    // 六处一起变。而它此前**从没有过可看的图**：命令式弹层（静止帧拍不到），
    // 六个调用点又都藏在「点某一行下拉」之后。按「新界面一律补进屏单」那条规矩
    // 补上这只眼睛（v0.12.0 统一了它内部那份头部）。
    slug: '60_option_picker',
    title: '选项弹层（贪睡时长那种）',
    build: (db) async => const _OptionPickerHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 取色层（`showShiftColorPicker`）。
    //
    // `render_screens_test.dart` 里有**两条手写的** `visualTest` 渲它（浅色 / 深色，
    // 点班次行末那颗色点弹出来、**背后是编辑器现场**），但它们是临时用例、**不在本
    // 清单里** —— 而**对比度审计只扫这份清单**。于是取色层**至今没进过对比度审计**，
    // 正是 AGENTS.md 里 v0.11.7 记下的那句「取色层那两屏没进对比度审计的屏单」。
    // 这一条把它并进共享清单（背后是空棚架，形态与手写那两条不同 —— 那两条要留着，
    // 它们带 `beforeCapture` 交互，替代不了）。
    //
    // ⚠️ **slug 不能取 `57_shift_color_picker`。** 共享清单出的文件名是
    // `'${slug}_${variant.suffix}'`，而手写那条正好也会写出 `57_shift_color_picker_dark.png`
    // —— 两条同屏但现场不同，谁后跑谁覆盖，图会随机变成另一个样子。所以另起一号。
    slug: '61_shift_color_picker',
    title: '取色层（对比度审计）',
    build: (db) async => const _ColorPickerHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // **空态此前从没进过屏单**（41 屏里零覆盖）—— 而它正是 AGENTS.md 记的
    // v0.8.1 那类：「没进屏单 = 没人真正看过」。收了共享件（`EmptyState`）之后
    // 必须补上这只眼睛，否则「那一句话摆在页面里是什么观感」还是只有断言、没有图。
    //
    // 这一屏是闹钟页在**有班表在管、但未来 30 天没有班次闹钟**时的样子（空白表：
    // `hasScheduleOn` 为真、`shiftOn` 为假）—— 库里**不能**是真空的，理由见
    // `seedEmptyStates`。
    slug: '62_alarm_empty',
    title: '闹钟 · 空态',
    build: (db) async {
      await seedEmptyStates(db);
      return const AlarmScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 附加排班（支持者专属）管理页：说明、两个附加排班行（含显示名 / 方案名 /
    // 日期范围）、添加按钮都在同一屏。改名成「主排班 / 附加排班」后首次进屏单。
    slug: '93_additional_management',
    title: '排班管理 · 附加排班',
    build: (db) async {
      await seedAdditionalSchedulesShowcase(db);
      return const ScheduleManagementScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 日历 · 多排班：顶栏筛选（全部 / 主排班 / 兼职 / 学车）与信息卡多轨
    // （主排班 + 两个附加排班 + 临时班次）同屏，检验新叫法与排版。
    slug: '94_calendar_additional',
    title: '日历 · 附加排班与临时班次',
    build: (db) async {
      await seedAdditionalSchedulesShowcase(db);
      return const CalendarScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 闹钟页没有班次闹钟、只有自定义闹钟：验证「空态收起到自然高度、自定义
    // 闹钟提到上半屏」的自适应布局；与 `62_alarm_empty`（两边都空）成对。
    slug: '95_alarm_custom_only',
    title: '闹钟 · 仅自定义闹钟',
    build: (db) async {
      await seedBlankSchedule(db);
      final repo = AppRepository(db);
      await repo.addCustomAlarm(
          hour: 7, minute: 30, repeatType: 1, title: '起床');
      await repo.addCustomAlarm(
          hour: 22, minute: 0, repeatType: 1, title: '睡前吃药');
      return const AlarmScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 待办页在**一条待办都没有**时的空态：那句话**垂直居中**（四处里唯一一处）、
    // 横向留白走共享件。这屏同时是 `05_todos`（有内容）的反面证据。
    slug: '63_todos_empty',
    title: '待办 · 空态',
    build: (db) async {
      await seedEmptyStates(db);
      return const ScheduleScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // **加载态此前从没进过屏单** —— 而把加载态收成共享件（`GlassLoading`）的
    // 那一轮，整整七处调用点**全**长在加载态上，却一张图都没有。这正是上一个任务
    // 刚立的规矩：没进屏单的界面等于没人看过。
    //
    // 工装是**等状态落定之后**才取像的（见 `settleVisual`），正常挂一个页面根本
    // 拍不到加载态 —— 所以要一层「永远不落定」的宿主（`_LoadingHost`）：把这一页
    // 依赖的流 provider 覆写成一条**永不发出、也永不结束**的流，`AsyncValue` 就
    // 永远停在 `isLoading`，那颗圈（`GlassLoading`）被钉在屏幕正中。
    //
    // 取排班管理页是因为它的加载分支**整个 body 就是那颗圈**（外加一条标题栏）——
    // 最干净、最不会与别的正在加载的区块混在一起，一眼就认得出「这是加载态」。
    slug: '64_management_loading',
    title: '排班管理 · 加载态',
    build: (db) async => const _LoadingHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 系列编辑器（v0.12.2）：从「重复待办」面板点进任何一条都开它，不依赖
    // 「当前这一次」在不在。这屏里有三件这一轮新做的东西：可折行的标题框、
    // 每周多选的星期、以及时间 / 提醒 / 联动闹钟那三行。
    slug: '65_recurring_series_editor',
    title: '重复待办 · 系列编辑器',
    build: (db) async {
      final repo = AppRepository(db);
      await repo.addRecurringTodo(
        title: '夜班带工牌',
        repeat: RecurRepeat.shift,
        startDate: dateOnly(appNow()),
        shiftNames: const ['夜班', '中班'],
        timeMinute: 19 * 60,
        advanceRemindMinutes: 60,
      );
      return const _SeriesEditorHost();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 每月多选（v0.12.3）：31 格网格 + 1/15 两天的选中态。
    slug: '66_recurring_monthly_days',
    title: '重复待办 · 每月多选',
    build: (db) async {
      final repo = AppRepository(db);
      await repo.addRecurringTodo(
        title: '灭火器检查',
        repeat: RecurRepeat.monthly,
        startDate: dateOnly(appNow()),
        monthDays: (1 << 0) | (1 << 14),
        timeMinute: 9 * 60,
        advanceRemindMinutes: 0,
      );
      return const _SeriesEditorHost();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 班组设置**展开态**（v0.12.4）：这一节从 v0.6 加进来到现在**从没进过屏单**
    // —— 默认折叠，唯一会滚到附近的 `15_editor_crew_clash` 拍到的也是收起态。
    // 「输入框在、但没人知道它在」正是用户 2026-10-26 反馈的根因。
    slug: '67_editor_crew_expanded',
    title: '排班编辑器 · 班组设置展开',
    build: (db) async => ScheduleEditorScreen(
      scheduleId: await currentScheduleId(db),
      initialCrewExpanded: true,
    ),
    needsOnboardingPrefs: false,
  ),
  (
    // 「关于」整页：作者、官网、仓库、反馈、隐私。
    slug: '68_about',
    title: '关于',
    build: (db) async => const AboutScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 打赏弹层：金额四档 + 支付宝 / 微信两个入口。
    slug: '69_donate',
    title: '打赏弹层',
    build: (db) async => const _DonateSheetHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 「我的」页底部的两张卡：关于入口 + 支持入口。整页屏单只拍得到首屏，
    // 这两节在权限卡下面，单独拍一张。
    slug: '70_profile_about_cards',
    title: '我的 · 关于与支持',
    build: (db) async => const _ProfileAboutCardsHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 打赏的二维码弹窗：白底卡片 + 金额 + 下一步说明。
    slug: '71_donate_qr',
    title: '打赏 · 二维码弹窗',
    build: (db) async => const _DonateQrHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 支持者专属：第一封来信 + 专属外观（圣诞开关，默认关）。
    slug: '72_supporter',
    title: '支持者专属',
    build: (db) async => const SupporterScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 同一页的「圣诞外观已打开」态：开关翻面、副标题换成「已打开」。
    // 场景卡在这页折线下方，另由 `visualScrollDown` 拍一张滚下去的。
    slug: '88_supporter_christmas_on',
    title: '支持者专属 · 圣诞外观已打开',
    build: (db) async => const SupporterScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 圣诞档（A · 极夜霜光）的日历：霜底、雪、金边胶囊。中性档的对照就是
    // 01_calendar —— 一开一关两张图并排看，才知道这档到底改了什么。
    slug: '89_calendar_frost',
    title: '日历 · 圣诞外观',
    build: (db) async => const CalendarScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 圣诞档的主壳：底栏金边是整页最大的那块玻璃，也是「节日信号」的主锚点。
    slug: '90_home_frost',
    title: '主壳 · 圣诞外观',
    build: (db) async => const HomeShell(),
    needsOnboardingPrefs: true,
  ),
  (
    // 圣诞档弹窗（v0.14.29）：GlassDialog 右上角的冬青霜果挂件。走真正的
    // `showGlassDialog` 入口，关闭钮一起入镜 —— 挂件压不压得到它看一眼就知道。
    slug: '96_dialog_frost',
    title: '弹窗 · 圣诞外观',
    build: (db) async => const _FrostDialogHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 圣诞档底部弹层（v0.14.29）：GlassSheetPanel 把手行右侧的小松枝金铃。
    // 复用贪睡时长选择器（它就走 GlassSheetPanel），挂件与把手的距离一并入镜。
    slug: '97_sheet_frost',
    title: '底部弹层 · 圣诞外观',
    build: (db) async => const _OptionPickerHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 圣诞档长正文弹窗（v0.14.30）：整圈 dialogTrim 在「正文撑满、动作行浮在
    // 底部」时，顶雪檐 / 底雪线 / 左下礼盒与滚动正文之间的距离。
    slug: '100_dialog_frost_long',
    title: '弹窗 · 圣诞外观 · 长正文',
    build: (db) async => const _DialogHost(showChangelogDialog),
    needsOnboardingPrefs: false,
  ),
  (
    // 圣诞档带副标题的底部弹层（v0.14.30）：整圈 sheetTrim 与 GlassSheetHeader
    // 标题 + 副标题、把手、底部留白的距离。
    slug: '101_sheet_frost_header',
    title: '底部弹层 · 圣诞外观 · 标题头',
    build: (db) async => const _HeaderSheetHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 外观页的圣诞外观入口（v0.14.29）：已解锁支持者才看得到这一节，开着时
    // 副标题是「已打开…」。工装日期在 12 月 → 拍到的是季内文案。
    slug: '98_appearance_christmas_entry',
    title: '外观 · 圣诞外观入口',
    build: (db) async => const AppearanceScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 切圣诞外观那一刻的过场（v0.14.31；v0.14.32 加圣诞夜景舞台与金胶囊上挂）。
    // 取 0.46 这一帧：两棵圣诞树 / 小松树 / 礼盒 / 雪人都已到位，前三发正爆开，
    // 贺卡与正上方的「12·25」胶囊完全显形，整幅舞台尚未开始淡出（0.84 起）。
    slug: '102_christmas_celebration',
    title: '圣诞过场 · 夜景舞台、烟花与圣诞快乐',
    build: (db) async => const _CelebrationHost(progress: 0.46),
    needsOnboardingPrefs: true,
  ),
  (
    // 闹钟页 · 圣诞档（v0.14.31）：页顶雪檐、标题右上角簇、下一次响铃金铃。
    slug: '103_alarm_frost',
    title: '闹钟 · 圣诞外观',
    build: (db) async => const AlarmScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 闹钟页空态 · 圣诞档（v0.14.31）：空态上方那枚花环（整页空态只挂一枚）。
    slug: '110_alarm_frost_empty',
    title: '闹钟 · 圣诞外观 · 空态',
    build: (db) async {
      await seedEmptyStates(db);
      return const AlarmScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 待办页 · 圣诞档（v0.14.31）：雪檐、重复待办胶囊雪帽、FAB 圣诞帽。
    slug: '104_todos_frost',
    title: '待办 · 圣诞外观',
    build: (db) async => const ScheduleScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 待办页空态 · 圣诞档（v0.14.31）：整页空态花环 + FAB 圣诞帽。
    slug: '105_todos_frost_empty',
    title: '待办 · 圣诞外观 · 空态',
    build: (db) async {
      await seedEmptyStates(db);
      return const ScheduleScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 我的页 · 圣诞档（v0.14.31）：雪檐、标题右上角簇、「外观」卡环带。
    slug: '106_profile_frost',
    title: '我的 · 圣诞外观',
    build: (db) async => const ProfileScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 支持者页贺卡 · frost（v0.14.31 重做 264dp 夜景卡）。贺卡在折线下方，靠
    // `visualScrollDown` 拍滚下去后的样子；三档各出浅深两张并排看。
    slug: '107_supporter_scene_frost',
    title: '支持者专属 · 圣诞贺卡（霜夜）',
    build: (db) async => const SupporterScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    slug: '108_supporter_scene_festive',
    title: '支持者专属 · 圣诞贺卡（松绿）',
    build: (db) async => const SupporterScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    slug: '109_supporter_scene_playful',
    title: '支持者专属 · 圣诞贺卡（莓红）',
    build: (db) async => const SupporterScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 「我的 → 支持」的已解锁态（默认那张 70 是锁定态）。
    slug: '73_support_unlocked',
    title: '我的 · 支持者已解锁',
    build: (db) async => const _SupportUnlockedHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 统计页月视图 + 今天有一条请假 / 一条加班：主数字、四格指标、班次分布。
    slug: '74_stats_month',
    title: '统计 · 月',
    build: (db) async {
      await seedTodayDayExtra(db);
      return const StatsScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 年视图：12 个月的下钻行是另一套布局，没有交互钩子拍不到。
    slug: '75_stats_year',
    title: '统计 · 年',
    build: (db) async {
      await seedTodayDayExtra(db);
      return const StatsScreen(initialYearMode: true);
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 空白表（跟随法定节假日）：工时不可算，但请假 / 加班照常显示。
    slug: '76_stats_blank',
    title: '统计 · 法定班次',
    build: (db) async {
      await seedBlankSchedule(db);
      return const StatsScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 请假 / 加班时长弹层：类型条（内置 + 自定义）+ 备注 + 动作行。
    slug: '77_day_extra_sheet',
    title: '请假 / 加班时长',
    build: (db) async => const _DayExtraSheetHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 统计导出弹层：自定义区间 + 字段勾选。窄窗里字段 chip 会折很多行，
    // 这正是需要眼睛看着的那一档。
    slug: '78_stats_export',
    title: '统计 · 导出',
    build: (db) async => const _StatsExportHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 日历 + 今天的请假（年假）与加班（带备注）：格子里「假」变成「年」、
    // 信息卡多一行备注。定高模型要真的装得下这两行。
    slug: '79_calendar_day_extra',
    title: '日历 · 请假类型与备注',
    build: (db) async {
      await seedTodayDayExtra(db);
      return const CalendarScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 统计页的年份弹层（v0.13.19）：年视图点年份弹出来的滚轮。
    // 命令式弹层没有静态入口，只能用一个首帧后弹出的宿主拍它。
    slug: '80_stats_year_picker',
    title: '统计 · 年份选择',
    build: (db) async => const _StatsYearPickerHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 日期选择弹层（v0.13.23 / issue #7）：翻月箭头取色、标题可点跳月、
    // 固定 6 行高 —— 三条验收点都在这一个件里，深色那张就是「箭头看得见吗」的眼睛。
    slug: '81_date_picker',
    title: '日期 · 选择器',
    build: (db) async => const _DatePickerHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 数据备份（v0.14.0）：导出 / 导入两枚动作卡 + 说明。这一页属于「不敢误触」
    // 的那类 —— 动作卡的层级、说明文字的密度、窄窗里的折行，只有出图看得见。
    slug: '82_backup',
    title: '数据备份',
    build: (db) async => const BackupScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 运行日志（v0.14.0）：筛选条 + 等宽日志行 + 复制诊断包。长列表在窄窗与
    // 放大字号下的换行行为，单测量不出来。
    slug: '83_log',
    title: '运行日志',
    build: (db) async => const LogScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 重复规则：那 31 格月网格（1 / 14 / 28 选中）。它不是 `*_screen.dart`，
    // `visual_coverage_test` 管不到，只出图能看见 —— 而它正是 v0.14.1 修 AA
    // 违规那一处（见 `recurring_month_grid_ink_test`）。
    slug: '84_recurring_rule',
    title: '待办 · 重复规则',
    build: (db) async => const _RecurringRuleHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 时间 / 提醒 / 联动闹钟三行：提醒设了才出「联动闹钟」那一行。
    slug: '85_event_timing',
    title: '待办 · 时间与提醒',
    build: (db) async => const _EventTimingHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 工资计算 · 未配置（v0.15.4）：空状态引导卡。
    slug: '111_salary_empty',
    title: '工资 · 未配置',
    build: (db) async => const SalaryScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 工资计算 · 月薪：大数字、明细、工时、计薪记录、口径卡。
    slug: '112_salary_month',
    title: '工资 · 月薪',
    build: (db) async {
      await seedTodayDayExtra(db);
      return const SalaryScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 工资计算 · 时薪：计薪记录卡（补记工时的行）。
    slug: '113_salary_hourly',
    title: '工资 · 时薪',
    build: (db) async {
      await seedTodayDayExtra(db);
      return const SalaryScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 工资计算 · 计件：工序 chips + 件数步进 + 记录列表。
    slug: '114_salary_piece',
    title: '工资 · 计件',
    build: (db) async {
      await seedSalaryPieceSample(db);
      return const SalaryScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 工资设置页（v0.15.4）：分组表单。
    slug: '115_salary_settings',
    title: '工资 · 设置',
    build: (db) async => const SalarySettingsScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 支持者页 · 工资计算开关已打开：开关卡 + 「打开工资计算 ›」入口行。
    slug: '116_supporter_salary_on',
    title: '支持者专属 · 工资计算已开',
    build: (db) async => const SupporterScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // AI 填写助手（v0.15.7）：说明 / 隐私提示 / 复制提示词 / 粘贴框 / 解析预览。
    slug: '117_salary_ai',
    title: '工资 · AI 填写助手',
    build: (db) async => const SalaryAiAssistantScreen(
        initialConfig:
            SalaryConfig(basicCents: 435000, fixedCents: 30000)),
    needsOnboardingPrefs: false,
  ),
  (
    // AI 解析预览（v0.15.8）：勾选行 / 红字提醒 / 未变字段折叠 / 说明折叠 / 无效行。
    slug: '118_salary_ai_preview',
    title: '工资 · AI 解析预览',
    build: (db) async => const _SalaryAiPreviewHost(),
    needsOnboardingPrefs: false,
  ),
  (
    // 工资 · 我的工资资料填写页（v0.15.9）：三组表单，虚构示例预填（只在内存）。
    slug: '119_salary_ai_brief',
    title: '工资 · 我的工资资料',
    build: (db) async =>
        const SalaryAiBriefScreen(initialBrief: _salaryVisualBrief),
    needsOnboardingPrefs: false,
  ),
  (
    // 工资 · 本月变动与对账（v0.15.9）：奖金覆盖 + 年终奖 + 有差额的对账行。
    slug: '120_salary_reconcile',
    title: '工资 · 本月变动与对账',
    build: (db) async => const SalaryScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 工资 · 年度对账（v0.15.9）：年视图的年度对账卡（已录月份 / 全年收入）。
    slug: '121_salary_year_reconcile',
    title: '工资 · 年度对账',
    build: (db) async => const SalaryScreen(initialYearMode: true),
    needsOnboardingPrefs: false,
  ),
  (
    // 工资 · 我的工资资料（v0.15.11）：首次打开，第三组由当前排班 / 统计 /
    // 工资设置自动带入（含提示行与「重新带入」胶囊）。
    slug: '122_salary_ai_brief_auto',
    title: '工资 · 我的工资资料（自动带入）',
    build: (db) async {
      await makeUniformTwelveHourCurrent(db);
      return const SalaryAiBriefScreen();
    },
    needsOnboardingPrefs: false,
  ),
  (
    // 工资 · 模板向导（v0.15.17 批次 2）：选模板第一步（标准月薪预选）。
    slug: '123_salary_template_wizard',
    title: '工资 · 模板向导',
    build: (db) async => const SalaryTemplateWizardScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 工资 · 设置（模板布局）：模板卡 / 核心字段 / 勾项卡 / 自定义加减项 /
    // 高级折叠。
    slug: '124_salary_settings_template',
    title: '工资 · 设置（模板）',
    build: (db) async => const SalarySettingsScreen(),
    needsOnboardingPrefs: false,
  ),
  (
    // 有备注的那天（v0.14.14）：格卡左上角 4dp 深蓝点 + 信息卡备注行。
    // 单开一屏的理由与 `10_calendar_adjusted` 同一套 —— 新标记必须进屏单，
    // 令牌守门看不出「一颗点画在哪儿、和另一颗点打不打架」。
    slug: '86_calendar_note_mark',
    title: '日历 · 备注角标',
    build: (db) async {
      await seedTodayNote(db);
      return const CalendarScreen();
    },
    needsOnboardingPrefs: false,
  ),
];

/// 给「今天」记两笔计件（两条工序）—— 计件视图与设置页的工序表出图样本。
Future<void> seedSalaryPieceSample(AppDatabase db) async {
  final repo = AppRepository(db);
  final today = dayNumber(dateOnly(appNow()));
  final p1 = await repo.savePieceProcess(const PieceProcess(
      name: '车缝', unitPriceCents: 250, order: 0));
  final p2 = await repo.savePieceProcess(const PieceProcess(
      name: '包装', unitPriceCents: 100, order: 1));
  await repo.addPieceEntry(PieceEntry(
      processId: p1,
      day: today,
      processName: '车缝',
      unitPriceCents: 250,
      count: 42,
      note: 'A 线'));
  await repo.addPieceEntry(PieceEntry(
      processId: p2,
      day: today,
      processName: '包装',
      unitPriceCents: 100,
      count: 30));
}

/// 「请假 / 加班时长」弹层的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// 与 `_OverridePickerHost` 同一套路：`showDayExtraSheet` 是命令式的，首帧后
/// 把它弹出来，`build` 只交一个空 `Scaffold`。
/// 重复规则（每月档）的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// `RecurringRulePicker` 不是 `*_screen.dart`，`visual_coverage_test` 管不到它；
/// 它又只在待办弹窗里出现，出图清单里一直没有它 —— 于是「每月那 31 格」的观感
/// 从上线起没人看过，v0.14.1 修的 AA 违规就长在那里。
/// AI 解析预览的宿主（v0.15.8）—— 只为工装存在，用虚构回复直接渲染预览卡。
/// 预览本身只在解析之后才出现在 AI 页里，117 那屏拍不到它。
class _SalaryAiPreviewHost extends StatefulWidget {
  const _SalaryAiPreviewHost();

  @override
  State<_SalaryAiPreviewHost> createState() => _SalaryAiPreviewHostState();
}

class _SalaryAiPreviewHostState extends State<_SalaryAiPreviewHost> {
  late final SalaryAiImportResult _result = parseSalaryAiReply(
    '说明：假设岗位工资归入 basic；本月按 8 个夜班折算每班夜班津贴\n'
    'basic=5000\n'
    'fixed=800\n'
    'night=0\n'
    'comprehensive=true\n'
    'monthStandardMode=statutoryWorkdays\n'
    'taxSpecial=1500\n'
    'socialEnabled=true\n'
    'unknownField=1\n',
    base: const SalaryConfig(
      basicCents: 435000,
      fixedCents: 30000,
      nightAllowanceCents: 5000,
      socialEnabled: true,
      taxEnabled: true,
    ),
  );

  late final Set<String> _selected = _result.changes
      .map((c) => c.key)
      .where((k) => k != 'fixed')
      .toSet();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: SalaryAiPreview(
            result: _result,
            selectedKeys: _selected,
            onToggle: (k) => setState(() {
              if (!_selected.add(k)) _selected.remove(k);
            }),
            onApply: () {},
          ),
        ),
      ),
    );
  }
}

class _RecurringRuleHost extends StatelessWidget {
  const _RecurringRuleHost();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: RecurringRulePicker(
            // 1 号 / 14 号 / 28 号选中 —— 三个位置各取一格，看得出是「多选」。
            value: const RecurRuleValue(
              repeat: RecurRepeat.monthly,
              monthDays: (1 << 0) | (1 << 13) | (1 << 27),
            ),
            shiftChoices: const <ShiftChoice>[],
            fallbackDay: DateTime(2026, 11, 26),
            fallbackShiftName: null,
            onChanged: (_) {},
          ),
        ),
      ),
    );
  }
}

/// 时间 / 提醒 / 联动闹钟三行的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// 三行里「联动闹钟」只在提醒不是「不设」时才出现，静态读代码看不出那一行
/// 会不会把卡片撑开；给它一个「提醒已设 + 闹钟开着」的取值，出图就看得到。
class _EventTimingHost extends StatelessWidget {
  const _EventTimingHost();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: EventTimingPicker(
            timeMinute: 8 * 60,
            advance: 10,
            alarm: true,
            onChanged: (_, __, ___) {},
          ),
        ),
      ),
    );
  }
}

class _DayExtraSheetHost extends StatefulWidget {
  const _DayExtraSheetHost();

  @override
  State<_DayExtraSheetHost> createState() => _DayExtraSheetHostState();
}

class _DayExtraSheetHostState extends State<_DayExtraSheetHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final today = dateOnly(appNow());
      showDayExtraSheet(
        context,
        kind: DayExtraKind.leave,
        from: today,
        to: today,
        dayCount: 1,
        fullDayMinutes: 720,
        initialLeaveKind: 'annual',
        initialNote: '上午去医院',
        customLeaveTypes: const ['育儿假'],
      );
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 统计导出弹层的宿主 —— 只为工装存在。
class _StatsExportHost extends StatefulWidget {
  const _StatsExportHost();

  @override
  State<_StatsExportHost> createState() => _StatsExportHostState();
}

class _StatsExportHostState extends State<_StatsExportHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final today = dateOnly(appNow());
      showStatsExportSheet(
        context,
        chain: null,
        extras: const {},
        from: DateTime(today.year, today.month, 1),
        to: DateTime(today.year, today.month + 1, 0),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 统计年份选择弹层的宿主 —— 只为工装存在。
class _StatsYearPickerHost extends StatefulWidget {  const _StatsYearPickerHost();

  @override
  State<_StatsYearPickerHost> createState() => _StatsYearPickerHostState();
}

class _StatsYearPickerHostState extends State<_StatsYearPickerHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showGlassYearPicker(context, initialYear: appNow().year);
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 日期选择弹层的宿主 —— 只为工装存在。
///
/// 用**固定日期**（2026-11-15）而不是 `DateTime.now()`：出图要可复现，
/// 而 11 月正好是 6 行的月份，能看见「固定 6 行」那一档。
class _DatePickerHost extends StatefulWidget {
  const _DatePickerHost();

  @override
  State<_DatePickerHost> createState() => _DatePickerHostState();
}

class _DatePickerHostState extends State<_DatePickerHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showGlassDatePicker(context, initialDate: DateTime(2026, 11, 15));
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 「添加时段」弹层的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// 与 `_DialogHost` 同一个套路，差别只在它是 `ConsumerStatefulWidget`：
/// `showSpanEditor` 要一个 `WidgetRef`。
class _SpanEditorHost extends ConsumerStatefulWidget {  const _SpanEditorHost();

  @override
  ConsumerState<_SpanEditorHost> createState() => _SpanEditorHostState();
}

class _SpanEditorHostState extends ConsumerState<_SpanEditorHost> {
  @override
  void initState() {
    super.initState();
    // 必须等首帧：`showDialog` 要用 `context` 的 `Overlay`。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showSpanEditor(context, ref);
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 系列编辑器的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// `showRecurringSeriesEditor` 收的是一个 `RecurringTodo`（面板里本来就有那一行），
/// 工装这边先从库里读一条出来。
class _SeriesEditorHost extends ConsumerStatefulWidget {
  const _SeriesEditorHost();

  @override
  ConsumerState<_SeriesEditorHost> createState() => _SeriesEditorHostState();
}

class _SeriesEditorHostState extends ConsumerState<_SeriesEditorHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final series = await ref.read(appRepositoryProvider).listRecurringTodos();
      if (!mounted || series.isEmpty) return;
      await showRecurringSeriesEditor(context, series.first);
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 「调整班次」选择层的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// `showShiftOverridePicker` 是命令式的：调一下就弹、返回一个 Future，没有可以
/// 直接放进 `home:` 的 widget。所以这层薄壳在首帧后把弹层弹出来，`build` 只交一个
/// 空的 `Scaffold` 让弹层浮在它上面。参数原样透传，判据的算法留在调用处（照
/// `adjustDays`），壳本身不做决定。
class _OverridePickerHost extends StatefulWidget {
  const _OverridePickerHost({
    required this.schedule,
    required this.from,
    required this.to,
    this.currentClass,
    this.canRestore = false,
  });

  final ShiftSchedule schedule;
  final DateTime from;
  final DateTime to;
  final ShiftClass? currentClass;
  final bool canRestore;

  @override
  State<_OverridePickerHost> createState() => _OverridePickerHostState();
}

class _OverridePickerHostState extends State<_OverridePickerHost> {
  @override
  void initState() {
    super.initState();
    // 必须等首帧：`showModalBottomSheet` 要用 `context` 的 `Overlay`，而
    // `initState` 里 context 还没挂进树。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showShiftOverridePicker(
        context,
        schedule: widget.schedule,
        from: widget.from,
        to: widget.to,
        currentClass: widget.currentClass,
        canRestore: widget.canRestore,
      );
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 「选项弹层」的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// `showGlassOptionPicker` 与别处一样是命令式的：调一下就弹、返回一个 Future，
/// 没有可以直接放进 `home:` 的 widget。这一层薄壳在首帧后把它弹出来，`build` 只交
/// 一个空 `Scaffold` 让弹层浮在它上面（与 `_OverridePickerHost` 同一套路）。
/// 取贪睡时长那一档当样本：标题 + 六个选项 + 当前项打勾，正是那六个调用点的形态。
class _OptionPickerHost extends StatefulWidget {
  const _OptionPickerHost();

  @override
  State<_OptionPickerHost> createState() => _OptionPickerHostState();
}

class _OptionPickerHostState extends State<_OptionPickerHost> {
  @override
  void initState() {
    super.initState();
    // 必须等首帧：`showModalBottomSheet` 要用 `context` 的 `Overlay`，而
    // `initState` 里 context 还没挂进树。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showGlassOptionPicker<int>(
        context,
        title: L10n.snoozeDuration,
        options: L10n.snoozeOptions,
        labelOf: L10n.snoozeOptionLabel,
        selected: L10n.snoozeOptions[1],
      );
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 带标题头 + 副标题的弹层宿主（v0.14.30）—— **只为工装存在，不进 `lib/`**。
///
/// 与 `_OptionPickerHost` 同一套路（首帧后调命令式的 `showGlassSheet`），面板是
/// `GlassSheetPanel` + `GlassSheetHeader(title, subtitle)`：让整圈 `sheetTrim`
/// 与把手 / 标题 / 副标题 / 内容的距离一起入镜。
class _HeaderSheetHost extends StatefulWidget {
  const _HeaderSheetHost();

  @override
  State<_HeaderSheetHost> createState() => _HeaderSheetHostState();
}

class _HeaderSheetHostState extends State<_HeaderSheetHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showGlassSheet<void>(
        context: context,
        builder: (BuildContext sheetContext) => GlassSheetPanel(
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassSheetHeader(
                  title: L10n.snoozeDuration,
                  subtitle: L10n.deleteScheduleContent('四班两倒'),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
                        AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.spaceLg),
                    child: Text(
                      L10n.deleteScheduleContent('四班两倒'),
                      style: AppTokens.rowSecondary.copyWith(height: 1.55),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 取色层的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// 与 `_OptionPickerHost` 同一套路：`showShiftColorPicker` 是命令式的，没有可以
/// 直接放进 `home:` 的 widget。首帧后把它弹出来，`build` 只交一个空 `Scaffold`。
class _ColorPickerHost extends StatefulWidget {
  const _ColorPickerHost();

  @override
  State<_ColorPickerHost> createState() => _ColorPickerHostState();
}

class _ColorPickerHostState extends State<_ColorPickerHost> {
  @override
  void initState() {
    super.initState();
    // 必须等首帧：`showModalBottomSheet` 要用 `context` 的 `Overlay`，而
    // `initState` 里 context 还没挂进树。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showShiftColorPicker(context, current: 0xFF4C8DFF, sampleLabel: '早');
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 命令式弹窗的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// 「开始使用」「使用帮助」都是 `showXxxDialog(context)` 这种命令式 API：调一下
/// 就弹、返回一个 Future，没有可以放进 `home:` 的 widget。这层薄壳在首帧后把它
/// 弹出来，`build` 只交一个空 `Scaffold` 让弹窗浮在上面（与 `_OverridePickerHost`
/// 同一套路）。
class _DialogHost extends StatefulWidget {
  const _DialogHost(this.show);

  final void Function(BuildContext context) show;

  @override
  State<_DialogHost> createState() => _DialogHostState();
}

class _DialogHostState extends State<_DialogHost> {
  @override
  void initState() {
    super.initState();
    // 必须等首帧：`showDialog` 要用 `context` 的 `Overlay`，而 `initState` 里
    // context 还没挂进树。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.show(context);
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 自定义闹钟弹窗（按班次档）的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// `showCustomAlarmDialog` 是命令式的；给一份已存的按班次闹钟，弹窗会回填标题、
/// 选中的班次 chip 与规则文案，正是这一轮新增的那一档的真实形态。
class _CustomAlarmDialogHost extends StatefulWidget {
  const _CustomAlarmDialogHost();

  @override
  State<_CustomAlarmDialogHost> createState() => _CustomAlarmDialogHostState();
}

class _CustomAlarmDialogHostState extends State<_CustomAlarmDialogHost> {
  static final _choices = <ShiftChoice>[
    ShiftChoice.fromClass(
        const ShiftClass(name: '白班', abbr: '白', color: 0xFF7A5CFF)),
    ShiftChoice.fromClass(
        const ShiftClass(name: '大休', abbr: '休', isRest: true, color: 0xFF9AA0B4)),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showCustomAlarmDialog(
        context,
        alarm: const CustomAlarm(
          id: 1,
          hour: 7,
          minute: 0,
          repeatType: customRepeatShift,
          weekdays: 0,
          title: '大休出门',
          shiftNames: '["大休"]',
          enabled: true,
        ),
        shiftChoices: _choices,
        fallbackShiftName: '白班',
      );
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// 「加载态」的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// 工装是**等状态落定之后**才取像的（`settleVisual` 逐帧推进到稳定），正常挂一个
/// 页面根本拍不到加载态。所以这层薄壳用一层**内嵌的 `ProviderScope`** 把这一页
/// 依赖的那条流覆写成**永不发出、也永不结束**的流（`Stream.multi` 的回调什么都不做）
/// —— `StreamProvider` 的 `AsyncValue` 因此永远停在 `AsyncLoading`，页面的 loading
/// 分支（`GlassLoading`）被钉在屏幕上。
///
/// 内嵌 `ProviderScope` 会**遮蔽**外层那个（`renderScreen` 传进来的
/// `databaseProvider` 覆盖）—— 只影响这棵子树，别的 provider 照旧走真库。与
/// `_ColorPickerHost` 那种「只为弹层而生的薄壳」同一路子。
class _LoadingHost extends StatelessWidget {
  const _LoadingHost();

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: <Override>[
        // `Stream.multi` 的建流回调什么都不做 ⇒ 既不 emit、也不 close ⇒
        // 订阅者永远收不到事件，`AsyncValue` 停在 `AsyncLoading`。不用
        // `Stream.empty()`：那条**会立刻结束**，落不进 loading 分支。
        schedulesProvider.overrideWith(
          (ref) => Stream<List<ShiftScheduleRow>>.multi((_) {}),
        ),
      ],
      child: const ScheduleManagementScreen(),
    );
  }
}

/// 每个界面要出的变体。
///
/// 英文那张不是凑数：文案漏翻、英文顶到边、日期格式在英文下串成
/// 「2026 9」这类问题，只有在英文界面上才看得见。
///
/// 横屏与小窗两张同样不是凑数：它们的尺寸正是用户反馈「几乎无法使用」的
/// 那两种形态 —— 工装过去只拍 420×900，所以那些缺陷一张图都拍不到。
///
/// 小窗的尺寸必须是**量出来的**，不能估。v0.6.4 在这里填了 360×360，
/// 而小米小窗在参考机（Redmi K90 Pro Max，1200×2608 @480dpi）上实际给
/// 应用的是 200×400 逻辑像素：
///
/// ```
/// adb shell dumpsys activity com.daoban.shiftassistantpro
///   → mCurrentConfig={… sw200dp w200dp h400dp 480dpi … mWindowingMode=freeform}
/// ```
///
/// 系统随后把它放大 1.43 倍显示，所以肉眼看不出它有这么小 —— 光看屏幕
/// 估尺寸必然估大（360 是 200 的 1.8 倍，足够把溢出全藏起来）。
final List<
    ({
      String suffix,
      String label,
      Brightness brightness,
      String language,
      Size size,
    })> visualVariants = [
  (
    suffix: 'light',
    label: '浅色',
    brightness: Brightness.light,
    language: 'zh',
    size: kVisualSize,
  ),
  (
    suffix: 'dark',
    label: '深色',
    brightness: Brightness.dark,
    language: 'zh',
    size: kVisualSize,
  ),
  (
    suffix: 'en',
    label: '英文',
    brightness: Brightness.light,
    language: 'en',
    size: kVisualSize,
  ),
  (
    suffix: 'landscape',
    label: '横屏 900×420',
    brightness: Brightness.light,
    language: 'zh',
    size: kLandscape900Size,
  ),
  (
    suffix: 'small',
    label: '小窗 200×400',
    brightness: Brightness.light,
    language: 'zh',
    size: kSmallWindowSize,
  ),
];

/// 要额外出一张「向下滚动后」的屏：slug → 往下拖多少逻辑像素。
///
/// 此前工装只拍第一屏，**首屏之下的内容从来没被拍过**。代价很实：「我的」页的
/// 权限卡恰好卡在折线下方，于是那行名不副实的文案（「后台弹出界面」其实是
/// Android 的「显示悬浮窗」）活了三个版本没人看见 —— 图里压根没有它。
///
/// 只列**确实有下半屏内容**的屏：没列的屏拖了也是同一张图，白出一份；
/// 顺带逼着加新屏的人想一下「这屏下面还有东西吗」。
const Map<String, double> visualScrollDown = {
  // 《使用帮助》整页：九条功能简介之后才是那颗进第二层的入口，而首屏只露得出
  // 前三条。**这一条不加的话，本轮新加的那个入口在任何一张图上都看不到。**
  '18_help_center': 3000,
  '07_profile': 420, // 权限摘要 + 关于与支持
  '06_alarm': 360, // 自定义闹钟那一段
  '92_alarm_custom_shift': 360, // 自定义闹钟（带标题 / 按班次）那段
  '03_management': 280, // 排班列表
  '13_editor_midnight': 900, // 零点班那张班次卡（响铃时间块与它的说明在这下面）
  // 闹钟列表在那张班次卡更下面：滚过头会钳到页尾（周期表那段），所以只滚到
  // 露得出「添加闹钟」/到上限那行说明就够 —— 三个屏各自差一行多点的高度。
  '20_editor_alarm_one': 420,
  '21_editor_alarm_three': 520,
  '22_editor_alarm_max': 620,
  // 三档那张的「前一天」那一档在**第二个班次卡**（夜班）上，首屏只露得出中班
  // 那张卡 —— 不滚就看不到三档里的第一档。
  '53_editor_alarm_tri_tier': 760,
  // 撞班提示挂在「周期设置」卡的末尾，10 行周期表的下面；给足量让它滚到底，
  // 靠到底后的钳位保证那张卡的下半段（提示 + 均分按钮）在画面里。
  '15_editor_crew_clash': 2400,
  // 按月那一支：班次卡下面才是段列表（顶上两张卡占掉一屏），再往下是班组卡。
  '57_editor_monthly': 1500,
  // 支持者页打开圣诞外观后，场景卡在开关下面、超出首屏 —— 不滚这张卡等于
  // 从没被拍过（v0.14.15 时的 88 号图就只有开关那一块）。
  // v0.14.31：贺卡重做为 264dp 夜景卡，三档各出一屏并排看。
  '88_supporter_christmas_on': 640,
  '107_supporter_scene_frost': 640,
  '108_supporter_scene_festive': 640,
  '109_supporter_scene_playful': 640,
  // 选择页那两张「从零开始」的卡在 20 来个模板之后，滚到底才看得到。
  '58_template_picker_monthly': 4000,
  // 班组卡在周期表下面；滚到底靠钳位把展开的四行露出来。
  '67_editor_crew_expanded': 2400,
  // 统计页的图表、年月列表与「统计口径」都在首屏之下：不滚就只能看到一张
  // 大数字卡。环图/柱图是这一版的主视觉，必须真的被眼睛看过（2026-11-23）。
  '74_stats_month': 900,
  '75_stats_year': 1400,
  // 工资页（v0.15.4）：月薪明细 / 工时 / 计薪记录 / 覆盖 / 口径卡都在首屏之下。
  '112_salary_month': 700,
  '113_salary_hourly': 700,
  '114_salary_piece': 500,
  // 支持者页的工资开关卡在来信与圣诞外观之间；入口行在开关下方。
  '116_supporter_salary_on': 320,
  // 资料填写页（v0.15.9）：底部「生成资料」按钮要在图里看得到。
  '119_salary_ai_brief': 2000,
  // v0.15.11 自动带入屏：第三组的提示行 / 重新带入按钮 / 选中芯片在首屏之下。
  '122_salary_ai_brief_auto': 1250,
  // 模板向导（选模板）与模板化设置页（勾项 / 快加 / 自定义列表在首屏之下）。
  '123_salary_template_wizard': 420,
  '124_salary_settings_template': 760,
};

/// 打赏弹层的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// 弹层是命令式的（`showGlassSheet`），没有可渲染的 widget；这里把同一份
/// `DonateSheet` 装进 `GlassPanel` 拍一张静态图。视觉上的弹层外壳（遮罩、圆角、
/// 贴底）由真正的 `showDonateSheet` 负责，工装只验内容本身。
class _DonateSheetHost extends StatelessWidget {
  const _DonateSheetHost();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.all(AppTokens.spaceMd),
            child: GlassPanel(solid: true, child: DonateSheet()),
          ),
        ),
      ),
    );
  }
}

/// 「我的」页底部那一张卡（关于 + 支持并卡）的宿主 —— **只为工装存在**。
///
/// 整页屏单只拍得到首屏，而这一节在权限卡下面；这里把它原样装进一个短列表，
/// 专拍这一卡的排版与文案。2026-12-03 起两节共用一张卡与一个标题。
class _ProfileAboutCardsHost extends StatelessWidget {
  const _ProfileAboutCardsHost();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
              AppTokens.spaceMd, AppTokens.spaceLg, AppTokens.space2xl),
          children: [
            SectionHeading(L10n.sectionAboutSupport),
            GlassTile(
              translucentFill: false,
              padding: EdgeInsets.zero,
              child: const Column(
                children: [
                  AboutSection(bare: true),
                  Divider(height: 1),
                  SupportSection(bare: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 打赏二维码弹窗的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// 不通过 `showGlassDialog` 弹出来：路由的入场动画与异步图片解码都要等，
/// 工装截图时容易拍到空白。这里直接把同一个 `DonateQrDialog` 放进居中容器，
/// 拍到的就是弹窗本身的内容。
class _DonateQrHost extends StatelessWidget {
  const _DonateQrHost();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(AppTokens.spaceLg),
          child: DonateQrDialog(
            kind: DonatePayKind.wechat,
            amount: 10,
          ),
        ),
      ),
    );
  }
}

/// 圣诞档弹窗的宿主 —— **只为工装存在，不进 `lib/`**。
///
/// `GlassDialog` 右上角的冬青霜果挂在弹窗件自己身上，随便哪个走
/// `showGlassDialog` 的弹窗都看得到；这里用最常见的「删除确认」弹窗当样本。
class _FrostDialogHost extends StatelessWidget {
  const _FrostDialogHost();

  @override
  Widget build(BuildContext context) {
    return _DialogHost((BuildContext ctx) {
      showGlassDialog<void>(
        context: ctx,
        builder: (BuildContext dialogContext) => GlassDialog(
          title: L10n.deleteScheduleTitle,
          showClose: true,
          content: Text(
            L10n.deleteScheduleContent('四班两倒'),
            style: AppTokens.rowSecondary.copyWith(height: 1.55),
          ),
          actions: [
            GlassActionButton(
              onPressed: () => Navigator.pop(dialogContext),
              label: L10n.cancel,
            ),
            const SizedBox(width: 8),
            GlassActionButton(
              variant: GlassActionVariant.danger,
              onPressed: () => Navigator.pop(dialogContext),
              label: L10n.delete,
            ),
          ],
        ),
      );
    });
  }
}

/// 「我的 → 支持」已解锁态的宿主 —— **只为工装存在，不进 `lib/`**。
class _SupportUnlockedHost extends StatelessWidget {
  const _SupportUnlockedHost();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
              AppTokens.spaceMd, AppTokens.spaceLg, AppTokens.space2xl),
          children: [
            SectionHeading(L10n.sectionSupport),
            const SupportSection(),
          ],
        ),
      ),
    );
  }
}

/// 圣诞过场（v0.14.31）：主壳之上叠一层指定进度的过场画面（只取固定帧，不跑动画）。
class _CelebrationHost extends StatelessWidget {
  const _CelebrationHost({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const HomeShell(),
          ChristmasCelebrationView(progress: progress),
        ],
      );
}
