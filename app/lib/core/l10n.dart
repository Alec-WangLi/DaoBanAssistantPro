import 'package:characters/characters.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:intl/intl.dart';

import '../domain/day_extra.dart';
import '../domain/salary_model.dart' show formatYuan;

/// 一段双语文案的持有者。
///
/// 用在**数据层需要持有文案**的地方（倒班方式模板）：模板是编译期常量，
/// 定义时不能调 `L10n.t`，只能先把两种语言都存下来、读取时再按当前语言取。
///
/// 英文缺省时**不回退中文** —— 悄悄回退会让漏翻在英文界面上伪装成正常
/// 内容，而缺失本该被测试抓出来。
class L10nText {
  const L10nText(this.zh, this.en);

  final String zh;
  final String en;

  String get value => L10n.isEn ? en : zh;
}

/// 极简多语言：全局 [locale]（'zh' / 'en'），静态 getter 返回对应文案。
class L10n {
  L10n._();

  static String locale = 'zh';
  static bool get isEn => locale == 'en';

  static String t(String zh, String en) => isEn ? en : zh;

  /// 品牌名。**这是唯一一处**：`app.dart` 的标题、关于页与 Android 的
  /// `android:label` 三处共享同一个显示名（Android 那份在 strings.xml 里，
  /// 跟随系统语言，属于平台资源，不经过这里）。
  static String get appName => t('倒班助手Pro', 'Shift Assistant Pro');

  // ── 日期格式化器的记忆化 ────────────────────────────────────────────────
  //
  // `DateFormat(pattern, locale)` 每次构造都要把模式串**解析一遍**，而下面那几处
  // 是「每次重建都要调」的：日历一屏就有月标题、完整日期、每一格；`monthShort`
  // 还在「本月统计」那一行里按班次种类循环。
  //
  // 键 = `语言|模式`。**没有上界** —— 模式全是这个文件里的常量，一共就那几条，
  // 而语言只有两种（与 `lunar_info.dart` 那个按天缓存不同，那个的键是无限的）。
  static final Map<String, DateFormat> _dfCache = <String, DateFormat>{};

  static DateFormat _df(String pattern, String loc) =>
      _dfCache.putIfAbsent('$loc|$pattern', () => DateFormat(pattern, loc));

  @visibleForTesting
  static int debugDateFormatCacheSize() => _dfCache.length;

  @visibleForTesting
  static void debugDateFormatCacheClear() => _dfCache.clear();

  // 底部导航
  static String get navCalendar => t('日历', 'Calendar');
  static String get navAlarm => t('闹钟', 'Alarm');
  static String get navTodo => t('待办', 'Todo');
  static String get navProfile => t('我的', 'Me');

  // 页面标题
  static String get titleAlarm => t('闹钟', 'Alarm');
  static String get titleTodo => t('待办事项', 'Todo List');
  static String get titleProfile => t('我的', 'Me');

  // 「我的」页分区
  static String get sectionAppearance => t('外观', 'Appearance');
  static String get sectionDesktop => t('桌面', 'Home screen');
  static String get sectionSchedule => t('排班', 'Schedule');
  // 排班与桌面各只有一个入口，合在一张卡、共用这一个标题（2026-12-03）。
  static String get sectionScheduleDesktop =>
      t('排班与桌面', 'Schedule & home screen');
  static String get sectionAlarm => t('闹钟', 'Alarm');
  static String get sectionData => t('数据', 'Data');
  static String get sectionPermission => t('权限', 'Permissions');
  static String get sectionAbout => t('关于', 'About');
  static String get sectionSupport => t('支持', 'Support');
  // 「关于」与「支持」并成一张卡、共用这一个标题（2026-12-03）。
  static String get sectionAboutSupport => t('关于与支持', 'About & support');

  /// 「我的」页外观卡里那一行入口：语言 / 字号 / 液态玻璃 / 触觉搬进了子页。
  /// 标题取四个字（200dp 小窗下 ListTile 的标题区只有 ~88dp，「更多外观设置」
  /// 会折成三行）；细节写在副标题里。
  static String get moreAppearance => t('外观设置', 'Appearance');
  static String get moreAppearanceSubtitle =>
      t('语言、字号、液态玻璃与触觉', 'Language, text size, glass and haptics');
  static String get appearanceTextTitle => t('语言与字号', 'Language & text size');
  static String get appearanceMaterialTitle => t('材质与触觉', 'Glass & haptics');

  // 按天改班（换班 / 请假覆盖）
  static String get adjustShift => t('调整班次', 'Adjust shift');
  /// 信息卡上那个「这天被单独调过」的徽章。
  ///
  /// 用「已调班」而不是「已调整」：「调整」太泛 —— 调整什么？用户看不出这是
  /// 「这天跟轮转表不一样」。「调班」是倒班的人真会说的词，而且**同时覆盖请假
  /// 与换班**两个场景（请假那天也是「把班调走了」）。换成「已换班」会把请假排除
  /// 掉，换成「手动设置」又太长、塞不进那个小胶囊。字数与原「已调整」一样，
  /// 所以信息卡那一行的排布一像素都不用动。
  static String get adjusted => t('已调班', 'Shift changed');
  static String get restoreRotation => t('恢复轮转', 'Restore rotation');

  /// 应用后的提示：「已把 3 天改为大休」。
  static String adjustedDays(int n, String shift) =>
      t('已把 $n 天改为$shift', 'Changed $n day(s) to $shift');

  /// 清除覆盖后的提示。
  static String restoredRotation(int n) =>
      t('已把 $n 天恢复为轮转', 'Restored $n day(s) to rotation');

  /// 选择层标题：单日只写日期，多日写「起 – 止 · N 天」。
  ///
  /// 「N 天」由调用方算（本文件不能依赖 `domain/shift_rotation.dart` 的
  /// `daysBetween` —— 那边 import 了本文件，会成环）。
  static String overrideRangeTitle(String fromLabel, String toLabel, int days) =>
      days <= 1
          ? fromLabel
          : t('$fromLabel – $toLabel · $days 天',
              '$fromLabel – $toLabel · $days days');

  /// 编辑器顶部提示：预览不叠覆盖。
  static String previewHasOverrides(int n) => t(
      '本方案有 $n 天单独调整，预览只显示轮转规则',
      'This schedule has $n adjusted day(s); the preview shows rotation only');

  // 权限卡
  static String get permChecking => t('正在检测权限…', 'Checking permissions…');
  static String get permGroupBasic => t('基础提醒', 'Core alerts');
  static String get permGroupFullscreen => t('弹出响铃界面', 'Pop up the alarm screen');
  static String get permGroupBackground => t('后台与开机', 'Background & boot');
  static String get permNotif => t('通知权限', 'Notifications');
  static String get permNotifOff => t('未开启时收不到任何提醒', 'No alerts at all when off');
  static String get permExact => t('闹钟和提醒权限', 'Alarms & reminders');
  static String get permExactOff => t('未开启时闹钟可能不准时', 'Alarms may be delayed when off');
  static String get permAutoStart => t('自启动', 'Auto-start');
  static String get permAutoStartHint => t(
      '小米 / HyperOS 等机型：不开则重启后闹钟要等下次打开 App 才恢复',
      'MIUI/HyperOS and similar: off means alarms return only after the next app launch');
  static String get goCheck => t('去查看', 'Check');
  static String get permOverlay => t('显示悬浮窗', 'Display over other apps');
  static String get permOverlayHint => t(
      '不开，App 退到后台后弹不出响铃界面',
      'Off: the alarm screen cannot pop up from the background');
  static String get permFsi => t('全屏通知', 'Full-screen notifications');
  static String get permFsiHint => t('否则只弹一条通知，不弹全屏响铃', 'Otherwise only a notification shows');
  static String get permMiuiPopup =>
      t('后台弹出界面（小米）', 'Background pop-up (MIUI)');
  static String get permMiuiPopupHint => t(
      '不开，退到后台后闹钟只响、不弹界面',
      'Off: the alarm rings without popping up once the app is in the background');
  static String get permMiuiLockScreen =>
      t('锁屏显示（小米）', 'Show on Lock screen (MIUI)');
  static String get permMiuiLockScreenHint => t(
      '不开，锁屏时闹钟只响、不弹界面',
      'Off: the alarm rings without popping up while the phone is locked');
  static String get permBattery => t('电池优化', 'Battery optimization');
  static String get permBatteryHint => t('设为「不限制」，否则后台可能不响', 'Set "Unrestricted", or alarms may not fire');
  // 三星 / One UI 的「睡眠应用」「深度休眠应用」会把 App 的闹钟**一起取消**，
  // 症状正是「几天偶尔漏一次」。系统不提供查询接口，所以这一行永远是「去查看」。
  static String get permSamsungSleep =>
      t('休眠应用（三星）', 'Sleeping apps (Samsung)');
  static String get permSamsungSleepHint => t(
      '电池 → 后台使用限制：把本 App 从「睡眠应用」和「深度休眠应用」里去掉，否则闹钟会被系统取消',
      'Battery → Background usage limits: remove this app from "Sleeping apps" and "Deep sleeping apps", or the system cancels its alarms');
  // 一加 / OPPO（ColorOS / OxygenOS）的「自启动」关掉时，进程起不来 —— 系统
  // 连闹钟广播都不投递，症状是「某条闹钟没响、日志里连 onReceive 都没有」
  // （2026-11-25 一加 PLK110 用户）。同样没有查询接口，所以也是「去查看」。
  static String get permColorOsStartup =>
      t('自启动 / 后台运行（一加 · OPPO）', 'Auto-launch (OnePlus / OPPO)');
  static String get permColorOsStartupHint => t(
      '把本 App 的「允许自启动」「允许后台运行」都打开；关掉时系统可能压根不把闹钟广播递过来',
      'Turn on both "Allow auto-launch" and "Allow background activity"; otherwise the system may never deliver the alarm broadcast');
  static String get enabled => t('已开启', 'Enabled');
  static String get goEnable => t('去开启', 'Enable');
  static String get goSettings => t('去设置', 'Settings');

  /// 「我的」页那一行权限摘要的标题。页面里的整页标题沿用
  /// [sectionPermission]（「权限」），这里说清是「检查」。
  static String get permSummaryTitle => t('权限检查', 'Permission check');

  /// 摘要行副标题。三种情况各说各的：
  /// · 全开 → 「全部已开启」；
  /// · 有能读到的项关着 → 「N 项待开启」；
  /// · 还有读不到状态的厂商项 → 「M 项建议检查」（不谎称它们「待开启」）。
  static String permSummaryLine(int pending, int advisory) {
    if (pending == 0 && advisory == 0) {
      return t('全部已开启', 'All granted');
    }
    if (pending > 0 && advisory > 0) {
      return t('$pending 项待开启 · $advisory 项建议检查',
          '$pending to enable · $advisory to review');
    }
    if (pending > 0) return t('$pending 项待开启', '$pending to enable');
    return t('$advisory 项建议检查', '$advisory to review');
  }

  // 常用按钮
  static String get save => t('保存', 'Save');
  static String get cancel => t('取消', 'Cancel');
  static String get ok => t('知道了', 'Got it');
  static String get add => t('添加', 'Add');
  static String get delete => t('删除', 'Delete');
  static String get copy => t('复制', 'Copy');
  static String get clear => t('清空', 'Clear');
  static String get clearColor => t('清除颜色', 'Clear color');
  static String get clearDate => t('清除日期', 'Clear date');
  static String get decreaseCycleDays => t('减少周期天数', 'Fewer cycle days');
  static String get increaseCycleDays => t('增加周期天数', 'More cycle days');
  static String get decreaseTeams => t('减少班组', 'Fewer teams');
  static String get increaseTeams => t('增加班组', 'More teams');
  static String get close => t('关闭', 'Close');
  static String get back => t('返回', 'Back');
  static String get newAlarm => t('新建闹钟', 'New alarm');
  static String get testAlarm => t('测试闹钟（10 秒后响）', 'Test alarm (rings in 10s)');
  static String get testAlarmShort => t('测试闹钟', 'Test alarm');
  static String get selectTime => t('选择时间', 'Select time');
  static String get selectDate => t('选择日期', 'Select date');
  static String get confirm => t('确定', 'OK');

  // 外观
  static String get themeMode => t('主题模式', 'Theme');
  static String get followSystem => t('跟随系统', 'System');
  static String get light => t('浅色', 'Light');
  static String get dark => t('深色', 'Dark');
  static String get accentColor => t('主色调', 'Accent color');
  static String get language => t('语言', 'Language');
  static String get fontSize => t('字体大小', 'Text size');
  static String get fontSmall => t('小', 'Small');
  static String get fontStandard => t('标准', 'Standard');
  static String get fontLarge => t('大', 'Large');
  static String get fontExtraLarge => t('特大', 'XL');

  // 「我的」页其他
  static String get scheduleManagement => t('排班管理', 'Schedule management');
  static String get scheduleManagementSubtitle => t(
      '新建 / 编辑多套排班表，设置各自的生效时段',
      'Create and edit several schedules, each with its own active period');

  /// 「我的 → 桌面」那一行（打开的是小组件说明弹层）。
  static String get widgetEntrySubtitle => t(
      '添加方法与常见问题见《使用帮助》；小米机型在二级分类里',
      'How to add it and common questions are in the usage guide; Xiaomi hides it one level down');
  static String get ringtone => t('闹钟铃声', 'Alarm ringtone');
  static String get ringtoneSubtitle => t('选择内置、系统或自己的铃声，或「仅震动」', 'Choose a built-in, system or your own ringtone — or vibrate only');
  static String get snoozeDuration => t('贪睡时长', 'Snooze length');
  static String snoozeDurationSubtitle(int minutes) => t(
      '「再睡一会」之后隔 $minutes 分钟重新响铃',
      'A snooze rings again $minutes min later');
  static String get clearReset => t('清空重置', 'Clear & reset');
  static String get clearResetSubtitle => t(
      '排班、日程、闹钟与模板全清掉，回到刚安装的样子',
      'Clear schedules, events, alarms and templates — back to a fresh install');
  static String get dataBackup => t('数据备份', 'Data backup');
  static String get dataBackupSubtitle => t(
      '导出排班、待办与设置；重装或换机后导入',
      'Export schedules, todos and settings; import after a reinstall or on a new phone');
  static String get backupIntro => t(
      '备份文件包含：排班与班次、按天改班、日程与待办、模板、自定义闹钟、外观设置，以及你保存的铃声。',
      'The backup contains schedules and shifts, per-day overrides, events and todos, templates, custom alarms, appearance settings and any saved ringtone.');
  static String get backupExport => t('导出备份', 'Export backup');
  static String get backupExportSubtitle => t(
      '保存为 .dshbackup 文件，可放到网盘或电脑',
      'Save a .dshbackup file to your cloud drive or computer');
  static String get backupImport => t('导入备份', 'Import backup');
  static String get backupImportSubtitle => t(
      '从 .dshbackup 文件恢复，会覆盖当前数据',
      'Restore from a .dshbackup file; current data will be replaced');
  static String get backupExporting => t('正在生成备份…', 'Creating backup…');
  static String get backupImporting => t('正在读取备份…', 'Reading backup…');
  static String get backupSaved => t('备份已保存', 'Backup saved');
  static String get backupCanceled => t('已取消', 'Canceled');
  static String get backupConfirmTitle => t('导入这份备份？', 'Import this backup?');
  static String backupConfirmContent(String version, String time) => t(
      '备份来自 v$version，导出时间 $time。\n导入会覆盖当前所有排班、待办、模板、闹钟与设置，且无法撤销。',
      'The backup is from v$version, exported $time.\nImporting replaces all current schedules, todos, templates, alarms and settings. This cannot be undone.');
  static String get backupConfirmAction => t('导入', 'Import');
  static String get backupInvalid =>
      t('这不是有效的备份文件', 'This is not a valid backup file');
  static String get backupTooNew => t('备份来自更新版本的 App，请先升级',
      'The backup comes from a newer version — update the app first');
  static String get backupTooLarge =>
      t('备份文件太大，无法导入', 'The backup file is too large to import');
  static String get backupFailed =>
      t('备份失败，请重试', 'Backup failed, please try again');
  static String get backupRestartTitle => t('导入完成', 'Import complete');
  static String get backupRestartContent => t(
      'App 需要重启一次才能应用导入的数据。现在重启？',
      'The app needs to restart once to apply the imported data. Restart now?');
  static String get backupRestartNow => t('立即重启', 'Restart now');
  static String get backupLater => t('稍后', 'Later');
  static String get backupRestartManually => t('已暂存；下次打开 App 时生效',
      'Saved; it will take effect the next time you open the app');
  static String get backupHint => t(
      '建议在每次大改排班后导出一份，并保存到手机之外（网盘 / 电脑）。',
      'Export after big schedule changes and keep a copy off the phone (cloud drive / computer).');
  static String get version => t('版本', 'Version');
  static String get changelog => t('版本更新', "What's new");
  static String get changelogSubtitle =>
      t('这一版改了什么，含最近十版', 'What changed in this version, plus the last ten');
  static String get checkUpdate => t('检查更新', 'Check for update');
  static String get checkUpdateSubtitle => t(
      '检查最新正式版 / 测试版；国内可直连官网下载',
      'Check the latest stable / beta build — direct download from the official site');
  static String get alreadyLatest => t('已是最新', 'Up to date');
  // 三条通道（官网清单 → 仓库清单 → GitHub API）都失败才会走到这句。
  // 不要再写成「连不上 GitHub」：下载直链可能来自官网，失败原因也可能只是断网。
  static String get updateCheckFailed => t(
      '检查更新失败：官网与 GitHub 都连不上。请检查网络后重试；也可以直接到官网下载最新版。',
      'Update check failed: neither the official site nor GitHub responded. Check your network and try again — or download the latest version from the official site.');
  static String get stableChannel => t('正式版', 'Stable');
  static String get testChannel => t('测试版', 'Beta');
  // 渠道没有发布时的占位。不要复用 `none`（「不设」，说的是「这个可选字段留空」）——
  // 摆在「测试版」后面会读成「App 决定不给你测试版」，而意思是「当前没有」。
  static String get channelNone => t('暂无', 'None yet');
  static String get legalHoliday => t('法定节假日', 'Legal holiday');
  static String get currentVersionHint => t('你手机上安装的版本', 'The version installed on this device');
  static String get stableChannelHint => t('稳定版本，推荐日常使用', 'Stable build, recommended for daily use');
  static String get testChannelHint => t('抢先体验新功能，可能有小问题', 'Early access to new features, may have minor issues');
  static String get download => t('去下载', 'Download');
  static String get downloadingUpdate => t('正在下载新版本', 'Downloading update');
  static String get downloadFailed => t(
      '下载失败：网络中断或下载地址没有响应，请检查网络后重试。',
      'Download failed: the connection dropped or the server did not respond. Check your network and try again.');
  static String get jumpToMonth => t('跳转月份', 'Jump to month');

  /// 只挑年份的弹层标题（统计页年视图，v0.13.19）。
  static String get jumpToYear => t('跳转年份', 'Jump to year');
  static String get usageGuide => t('使用帮助', 'Usage guide');
  static String get usageGuideSubtitle => t(
      '每个功能在哪、怎么用；遇到问题也能进来查',
      'Where each feature lives, how to use it — and what to do when something looks wrong');
  static String get viewLog => t('查看日志', 'View log');
  static String get viewLogSubtitle =>
      t('反馈问题时把这里的内容复制过去', 'Copy this when reporting a problem');
  static String get confirmResetTitle => t('确认清空重置？', 'Clear & reset?');
  static String get confirmResetContent => t(
      '软件会回到刚安装的样子，清掉：\n'
      '· 排班表、日程与待办\n'
      '· 自定义闹钟、你的模板\n'
      '· 你保存的铃声\n'
      '外观设置（主题 / 主色调 / 语言 / 液态玻璃 / 触觉）也一并回到默认。\n'
      '此操作不可撤销。',
      'The app goes back to a fresh install. This clears:\n'
      '· schedules, events and todos\n'
      '· custom alarms and your templates\n'
      '· any ringtone you saved\n'
      'Appearance settings (theme, accent colour, language, liquid glass, '
          'haptics) return to their defaults too.\n'
      'This cannot be undone.');
  static String get confirmResetAction => t('确认清空', 'Clear');
  static String get resetDone => t('已恢复到刚安装的样子', 'Back to a fresh install');
  static String get log => t('日志', 'Log');
  static String get noLog => t('（暂无日志）', '(no log)');
  static String get logCopied => t('日志已复制到剪贴板', 'Log copied to clipboard');

  // ── 日志页（v0.13.20） ──
  static String get logSearchHint => t('搜索日志…', 'Search log…');
  static String logLineCount(int total, int shown) => shown == total
      ? t('共 $total 行', '$total lines')
      : t('共 $total 行 · 命中 $shown 行', '$total lines · $shown match');
  static String get logExportBundle => t('导出诊断包', 'Export diagnostics');
  static String get logExportPrivacy => t(
      '诊断包含：日志、设备与权限信息、已排闹钟清单、未来 7 天计划。\n'
      '日志里可能含你写的待办标题与班次备注 —— 分享前确认发给谁。',
      'The bundle contains logs, device & permission info, the scheduled '
          'alarm list and the next 7 days of plan.\n'
          'Logs may contain todo titles and shift notes you wrote — check who '
          'you are sending it to.');
  static String get logExported => t('诊断包已导出', 'Diagnostics exported');
  static String get logExportFailed => t('导出失败：', 'Export failed: ');
  static String get logClearConfirm => t(
      '清空后全部日志（含按天归档的 7 天）都会删除，无法恢复。',
      'This deletes every log file, including the 7 days of archives. '
          'It cannot be undone.');
  static String get export => t('导出', 'Export');
  static String get builtinRingtone => t('内置铃声（默认）', 'Built-in (default)');
  static String get builtinRingtoneSubtitle => t('叮咚数字闹钟声', 'Ding-dong digital alarm');
  static String get vibrateOnlyRingtone => t('仅震动', 'Vibrate only');
  static String get vibrateOnlyRingtoneSubtitle =>
      t('只震动，不发出声音', 'Vibrates without making a sound');
  static String get fadeInRingtone => t('渐响', 'Fade in');
  static String get fadeInRingtoneSubtitle => t(
      '20 秒内从无声慢慢升到设定音量',
      'Ramps from silent up to your volume over 20 seconds');
  static String get setVibrateOnlyRingtone =>
      t('已设为「仅震动」，下次响铃生效', 'Set to "Vibrate only", takes effect next alarm');
  static String get preview => t('试听', 'Preview');
  static String get noRingtones => t('没有读取到系统铃声，请选择内置铃声', 'No system ringtones found, choose the built-in one');
  static String get setBuiltinRingtone => t('已设为内置铃声', 'Set to built-in ringtone');
  static String get ringtoneSet => t('铃声已设置，下次响铃生效', 'Ringtone set, takes effect next alarm');
  static String get myRingtone => t('我的铃声', 'My ringtone');
  static String get pickRingtoneFromFile => t('从文件中选择…', 'Choose from files…');
  static String get pickRingtonePrivacy => t(
      '选中的音频会被复制到应用内部。不会上传，也不会读取其他文件。',
      'The audio you pick is copied into the app. Nothing is uploaded, and no other file is read.');
  static String get systemRingtones => t('系统铃声', 'System ringtones');
  static String get removeRingtone => t('移除', 'Remove');
  static String get ringtoneFileRemoved => t('已移除自选铃声', 'Custom ringtone removed');
  static String get ringtoneTooLarge => t(
      '这个文件太大了（上限 32 MB），换一个小一点的音频',
      'That file is too large (32 MB max), pick a smaller one');
  static String get ringtoneCopyFailed =>
      t('没能读取这个文件，换一个试试', "Couldn't read that file, try another one");
  // 选择器自己没把文件交回来（不是用户取消）。要指名「换个文件管理器」——
  // 这一条几乎只出现在第三方 / 非系统文件管理器上，重试同一个入口没有用。
  static String get ringtoneNoUri => t(
      '文件管理器没有把选中的文件交回来，换一个文件管理器再试',
      'The file manager did not hand the file back. Try a different file manager.');

  // 法定节假日数据（自动更新 + 手动兜底）
  static String get holidayDataTitle =>
      t('更新法定节假日数据', 'Update public holiday data');
  static String holidayDataCovered(int year) =>
      t('已覆盖至 $year 年', 'Covers through $year');
  static String get holidayDataEmpty => t('暂无数据', 'No data yet');
  static String get holidayDataUpdating => t('正在更新…', 'Updating…');
  static String get holidayDataUpdated =>
      t('节假日数据已更新', 'Holiday data updated');
  static String get holidayDataAlreadyNewest =>
      t('已是最新数据', 'Already up to date');
  static String get holidayDataFailed =>
      t('连不上服务器，稍后再试', 'Cannot reach the server, try again later');

  // 「关于」页
  static String get aboutTitle => t('关于', 'About');
  static String get aboutApp => t('关于倒班助手Pro', 'About Shift Assistant Pro');
  static String aboutAppSubtitle(String version) => t(
      'v$version · 作者、官网与开源地址',
      'v$version · Author, website and source');
  static String get aboutTagline => t(
      '为倒班的人做的排班日历、班次闹钟与待办日程',
      'Shift calendar, alarms and todos, built for shift workers');
  static String get aboutDeveloper => t('开发者', 'Developer');
  static String get aboutDeveloperName => 'Alexander Wang';
  static String get aboutLicense => t('开源许可', 'License');
  static String get aboutLicenseValue => 'MIT';
  static String get aboutWebsite => t('官方网站', 'Website');
  static String get aboutRepository => t('开源仓库', 'Source code');
  static String get aboutIssues => t('问题反馈', 'Feedback');
  static String get aboutIssuesValue => 'GitHub Issues';
  static String get aboutCoolapk => '酷安';
  static String get aboutCoolapkValue => t(
      '打开作者主页，可私信或评论', 'Open the author profile to message or comment');
  static String get aboutXiaohongshu => '小红书';
  static String get aboutXiaohongshuValue => t(
      '打开作者主页，可私信或评论', 'Open the author profile to message or comment');
  static String get aboutFeedbackOpenFailed => t(
      '没能打开这个 App，请确认已安装', 'Could not open the app - please check it is installed');
  static String get aboutPrivacyTitle => t('隐私', 'Privacy');
  static String get aboutPrivacyBody => t(
      '无账号、无广告、无后端。排班、待办与设置只存在这台手机上，不会上传。',
      'No account, no ads, no server. Schedules, todos and settings live on this phone only and are never uploaded.');
  static String get aboutOpenFailed => t(
      '没能打开链接，请检查是否安装了浏览器',
      'Could not open the link — check that a browser is installed');

  // 打赏
  static String get supportDeveloper => t('请我喝杯奶茶', 'Buy me a milk tea');
  static String get supportDeveloperSubtitle => t(
      '没有广告，也不收订阅费；觉得好用可以支持一下',
      'No ads, no subscription — chip in if it helps');
  static String get donateTitle => t('请我喝杯奶茶', 'Buy me a milk tea');
  static String get donateIntro => t(
      '倒班助手Pro 没有广告，也没有订阅。它帮到你的话，可以请作者喝杯奶茶。',
      'Shift Assistant Pro has no ads and no subscription. If it helps, you can buy the author a milk tea.');
  static String get donateAmount => t('金额', 'Amount');
  static String donateAmountLabel(int yuan) => '¥$yuan';
  static String get donateCustom => t('自定义', 'Custom');
  static String get donateCustomTitle => t('自定义金额', 'Custom amount');
  static String get donateCustomHint => t('输入金额（元）', 'Amount in yuan');
  static String get donateCustomInvalid =>
      t('请输入 1–2000 之间的整数金额', 'Enter a whole amount between 1 and 2000');
  static String get donateAlipay => t('支付宝', 'Alipay');
  static String get donateWechat => t('微信', 'WeChat');
  static String get donateAlipayHint => t(
      '点一下直接打开支付宝收款页；没装支付宝时会显示二维码',
      'Opens the Alipay payment page; if Alipay is not installed, the QR code is shown');
  static String get donateWechatHint => t(
      '点一下把收款码存到相册，再用微信「扫一扫」里的「相册」识别',
      'Saves the QR code to your gallery — then pick it from Albums in WeChat Scan');
  static String get donateScanTitle => t('扫码支持', 'Scan to support');
  static String get donateScanAlipay => t(
      '用支付宝「扫一扫」，或截图后从相册识别',
      'Scan it in Alipay, or screenshot it and pick it from Albums');
  static String get donateScanWechat => t(
      '截图后用微信「扫一扫」里的「相册」识别，或让另一台设备扫',
      'Screenshot it, then pick it from Albums in WeChat Scan, or scan with another device');
  // 2027-01-02 起点「微信」先把收款码存进系统相册（MediaStore），成功时用这条
  // 代替上面的截图文案；保存失败仍回落到 donateScanWechat。
  static String get donateScanWechatSaved => t(
      '已保存到相册：打开微信 →「扫一扫」→「相册」，选择刚才那张二维码付款',
      'Saved to your gallery: open WeChat → Scan → Albums and pick the QR code');
  static String get donateOpenWechat => t('打开微信', 'Open WeChat');
  static String get donateOpenWechatFailed => t(
      '没能打开微信，请手动打开微信，在「扫一扫 → 相册」选刚保存的二维码',
      'Could not open WeChat — open WeChat and pick the saved QR code from Scan → Albums');
  static String get donateSaveWechatFailed => t(
      '没能保存到相册，请截图后用「相册」识别',
      'Could not save to the gallery — screenshot it and pick it from Albums');
  static String donateAmountHint(int yuan) =>
      t('付款时填 ¥$yuan', 'Enter ¥$yuan when paying');
  static String get donateQrMissing => t('二维码还没配置', 'QR code not configured');
  static String get donateOpenAlipay => t('打开支付宝', 'Open Alipay');
  static String get donateOpenFailed => t(
      '没能打开支付宝，请用支付宝扫下面的二维码',
      'Could not open Alipay — scan the QR code below instead');

  // 支持者专属（打赏后自报解锁）
  static String get supporterOnly => t('支持者专属', 'For supporters');
  static String get supportUnlockHint => t(
      '打赏后解锁 · 一封来信与支持者功能',
      'Unlocks after a tip — a letter and supporter features');
  static String get supportUnlockedHint => t(
      '一封来信 · 圣诞外观 · 附加排班 · 工资计算',
      'A letter · Christmas look · Additional schedules · Pay calculator');
  static String get donatePaidUnlock => t('我已完成支付', "I've paid");
  static String get donateUnlockTitle => t('已完成支付？', 'Payment complete?');
  static String get donateUnlockContent => t(
      '打赏是自愿的，未支付也不影响使用。确认你已完成支付，就能解锁支持者专属内容。',
      'Tips are optional — everything essential works whether or not you tip. Confirm you have paid to unlock the supporter content.');
  static String get donateUnlockCancel => t('还没有', 'Not yet');
  static String get donateUnlockConfirm => t('已完成', 'Done');
  static String get donateUnlocked =>
      t('已解锁支持者专属内容', 'Supporter content unlocked');
  static String get donateUnlockFailed =>
      t('没能保存解锁状态，请重试', 'Could not save the unlock — try again');
  static String get supporterTitle => t('支持者专属', 'For supporters');
  static String get supporterLetterTitle =>
      t('第一封支持者来信', 'The first letter');
  static String get supporterLetterBody => t(
      '谢谢你愿意为这个 App 花一杯奶茶的钱。\n\n'
      '倒班助手Pro 没有广告，没有会员，也没有后台。它只是把倒班的人每天要算的那几件事 —— 今天什么班、几点该起、交班要记住什么 —— 老老实实做好。\n\n'
      '你的支持不会解锁必需的功能：排班、闹钟、待办，这些永远对所有人开放。支持者这边会多一点装饰和可选的进阶功能 —— 比如下面这套节日外观，附加排班（同一天再套用其他排班表），以及按排班、请假加班与节假日估算工资的「工资计算」。\n\n'
      '作为第一件，下面放了一套圣诞外观 —— 打开后，日历、导航和玻璃都会换上节日配色。附加排班是另一项支持者专属功能：打开后可在排班管理里给主排班加上最多 3 个附加排班，同一天各自显示班次、各自提醒。工资计算是第三项：在「支持者功能」里打开后，可从统计页顶部或本页进入，支持月薪 / 时薪 / 日薪 / 计件，口径全部可调，还能导出 CSV。以后还会有更新手记、提前体验的新版本。\n\n'
      '—— Alec',
      'Thank you for spending the price of a milk tea on this app.\n\n'
      'Shift Assistant Pro has no ads, no membership and no server. It just does the few things a shift worker needs to work out every day — which shift today, when to get up, what to hand over — as plainly as it can.\n\n'
      'Your support does not unlock essential features: scheduling, alarms and todos stay open to everyone. Supporters get a little extra decoration and optional extras — like the festive look below, additional schedules (another schedule that also applies on the same day), and a pay calculator that estimates monthly, hourly, daily and piecework pay from your schedule, leave, overtime and holidays.\n\n'
      'The first one is a Christmas look below — turn it on and the calendar, navigation and glass take on festive colours. Additional schedules are another supporter feature: turn it on to add up to 3 schedules alongside your main schedule in Schedule management, each showing its shifts and ringing its own alarms. The pay calculator is a third one: turn it on under Supporter features and open it from the top of Statistics or from this page; all rules are adjustable and it exports CSV. More notes and early builds will follow.\n\n'
      '— Alec');
  static String get supporterLooksTitle => t('专属外观', 'Supporter looks');

  // ── 支持者专属功能：附加排班 ──
  static String get supporterFeaturesTitle =>
      t('支持者功能', 'Supporter features');
  static String get supporterOverlaySchedulesTitle =>
      t('附加排班', 'Additional schedules');
  static String get supporterOverlaySchedulesHintOff => t(
      '打开后可在「排班管理」里添加附加排班，也可给某天临时加一班：同一天生效多套班次，各自展示并各自提醒闹钟。',
      'Turn on to add additional schedules in Schedule management or add a one-off shift to a day — multiple shifts on the same day, each shown and each with its own alarms.');
  static String get supporterOverlaySchedulesHintOn => t(
      '已打开，可到「我的 → 排班管理 → 附加排班」添加。',
      'On — add them under Profile → Schedule management → Additional schedules.');

  // ── 附加排班管理 ──
  static String get overlaySchedulesTitle => t('附加排班', 'Additional schedules');
  static String get overlaySchedulesHint => t(
      '主排班之外，同一天还要按另一套排班表上班或上课时，在这里加一个附加排班。各自显示班次、各自提醒闹钟，最多 3 个。',
      'Add another schedule that also applies on the same day as your main schedule — a part-time job or classes, say. Each shows its own shifts and rings its own alarms. Up to 3.');
  static String get overlayAdd => t('添加附加排班', 'Add additional schedule');
  static String get overlayLimitReached =>
      t('最多添加 3 个附加排班', 'Up to 3 additional schedules');
  static String get overlayDuplicate =>
      t('这套排班表已经添加为附加排班了', 'That schedule is already an additional schedule');
  static String get overlayMoveUp => t('上移', 'Move up');
  static String get overlayMoveDown => t('下移', 'Move down');
  static String get overlayNoSchedules =>
      t('还没有排班表，先添加一套排班表', 'No schedules yet — add a schedule first');
  static String get overlayDisabled => t('已停用', 'Off');
  static String get overlayEditorAddTitle =>
      t('添加附加排班', 'Add additional schedule');
  static String get overlayEditorEditTitle =>
      t('编辑附加排班', 'Edit additional schedule');
  static String get overlayScheduleLabel => t('排班表', 'Schedule');
  static String get overlayLabelField => t('显示名称', 'Display name');
  static String get overlayLabelHint =>
      t('留空用排班表名', 'Blank uses schedule name');
  static String get overlayColorLabel => t('显示颜色', 'Display colour');
  static String get overlayColorFollowShift =>
      t('跟随班次颜色', 'Follow shift colours');
  static String get deleteOverlayTitle =>
      t('删除附加排班？', 'Delete additional schedule?');
  static String get overlayRangeInvalid => t(
      '结束日期不能早于开始日期', 'End date cannot be earlier than start date');
  static String get overlayNotActiveRange => t(
      '所选日期里，这条附加排班并非每天生效，不能批量调整',
      'This additional schedule is not active on every selected day');
  static String get overlaySameAsPrimary => t(
      '所选日期里，附加排班和主排班是同一套，无需调整',
      'The additional schedule is the same as the main schedule on these days');

  // ── 手动临时加一班 ──
  static String get manualLaneLabel => t('临时', 'Extra');
  static String get manualShiftAdd => t('临时加一班', 'Add one-off shift');
  static String get manualShiftEdit =>
      t('编辑临时班次', 'Edit one-off shift');
  static String get manualShiftName => t('班次名称', 'Shift name');
  static String get manualShiftNameHint =>
      t('如：临时支援', 'e.g. Cover shift');
  static String get manualShiftAbbr => t('格子简称', 'Cell label');
  static String get manualShiftAbbrHint =>
      t('留空自动取首字', 'Blank uses first character');
  static String get manualShiftColor => t('临时班次颜色', 'One-off colour');
  static String get manualShiftNeedsName =>
      t('请先填写班次名称', 'Enter a shift name first');
  static String manualShiftSaved(String name) => t(
      '已保存临时班次「$name」', 'Saved one-off shift "$name"');
  static String get deleteManualShiftTitle =>
      t('删除临时班次？', 'Remove one-off shift?');
  static String deleteManualShiftContent(String name) => t(
      '「$name」会从这一天移除，主排班与附加排班不受影响。',
      '“$name” will be removed from this day. Main and additional schedules are untouched.');
  static String get manualShiftDeleted =>
      t('已删除临时班次', 'One-off shift removed');
  static String get manualAlarmStart => t('开始提醒', 'Start reminder');
  static String get manualAlarmEnd => t('结束提醒', 'End reminder');
  static String get manualAlarmHint => t(
      '提醒开关可在闹钟页按天单独设置',
      'You can toggle this day on the alarm page');

  // ── 日历排班显示筛选 / 跨排班批量调整 ──
  static String get laneFilterTitle => t('显示哪个排班', 'Show schedule');
  static String get laneFilterAll => t('全部', 'All');
  static String get laneFilterPrimary => t('主排班', 'Main');
  static String get lanePickTitle => t('调整哪个排班？', 'Adjust which schedule?');
  static String get lanePickPrimary => t('主排班', 'Main schedule');
  static String deleteOverlayContent(String name) => t(
      '「$name」的附加排班会被删除，主排班不受影响。',
      'The additional schedule “$name” will be removed. The main schedule is untouched.');
  static String get supporterChristmasTitle =>
      t('圣诞外观', 'Christmas look');
  static String get supporterChristmasHintOff => t(
      '打开后，整个应用换上圣诞配色。',
      'Turn on to dress the whole app in Christmas colours.');
  static String get supporterChristmasHintOn => t(
      '已打开，整个应用都是节日外观。',
      'On — the whole app is in the Christmas look.');
  static String get supporterChristmasAfterSeason => t(
      '圣诞季已过，可随时关闭。',
      'Christmas is over — you can turn it off anytime.');

  // 待办（日程）
  static String get noEvents => t('还没有待办事项，点右下角添加', 'No todos yet, tap + to add');

  /// 待办页底部那个折叠区的标题：「已完成 N 条」。
  ///
  /// 中英语序不同（中文把数字夹在中间、英文是「N completed」），整串交给 [t]，
  /// 别拼前缀 —— 直接拼会在英文界面下露出中文语序。
  static String archivedTodos(int n) => t('已完成 $n 条', '$n completed');

  /// 勾掉一条待办之后那条提示条上的话，以及它的动作。
  ///
  /// 为什么要有这一条：用户 2026-10-11 的原话是「刚勾错想马上改回来」。那条待办
  /// 确实还留在主列表里、再点一下勾也能取消，但它**淡到 35% 不透明度、还带删除线**，
  /// 读起来是「已经处理完、别碰了」—— 一个写着「撤销」的提示条才看得出来。
  static String get todoCheckedOff => t('已划掉', 'Marked done');
  static String get undo => t('撤销', 'Undo');
  static String get addEvent => t('添加待办事项', 'Add todo');
  static String get editEvent => t('编辑待办事项', 'Edit todo');
  static String get title => t('标题', 'Title');
  static String get date => t('日期', 'Date');
  static String get timeOptional => t('时间（可选）', 'Time (optional)');
  static String get advanceRemindOptional => t('提醒（可选）', 'Remind (optional)');
  static String get none => t('不设', 'None');

  // 重复待办
  static String get repeatNone => t('不重复', 'Never');
  static String get repeatDaily => t('每天', 'Every day');
  static String get repeatWeekly => t('每周', 'Every week');
  static String get repeatMonthly => t('每月', 'Every month');
  static String get repeatShift => t('按班次', 'By shift');
  static String everyWeekOn(List<int> days) {
    final names = days.map(ruleWeekday).join(isEn ? ', ' : '、');
    return isEn ? 'Every $names' : '每周$names';
  }

  /// 重复规则里的星期简写：中文一个字（「三」），英文三个字母（「Wed」）。
  ///
  /// **它与 `weekday(i)`（「周三」/「Wed」）是两套，不能混用** —— 规则要拼成
  /// 「每周一、三、五」，拿「周一」去拼会得到「每周周一、周三、周五」。
  /// 简写之所以不写成 `weekday(i).substring(1)`：那是在切本地化字符串，换个语言
  /// 就塌了，而这里本来就该是一份独立的文案。
  static String ruleWeekday(int i) => isEn
      ? const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][i]
      : const ['一', '二', '三', '四', '五', '六', '日'][i];
  static String everyMonthOnDay(int d) => t('每月 $d 号', 'Day $d of every month');

  /// 每月多选几天（升序）。
  static String everyMonthOnDays(List<int> days) {
    final joined = days.join(isEn ? ', ' : '、');
    return isEn
        ? 'Day $joined of every month'
        : '每月 $joined 号';
  }

  /// 每月多选网格下方那句口径说明。
  static String get monthDaysHint => t(
      '小月没有的日期会落在当月最后一天；同一天只出现一次',
      'Days that do not exist in a month fall on its last day; never twice in a day');

  /// 「按班次」一档的匹配口径（精确到排班 · 班次）。
  static String get shiftRuleHint => t(
      '按「排班 · 班次」精确匹配；旧规则里的纯班次名仍按同名匹配全部排班',
      'Matched by schedule + shift; legacy name-only rules still match that shift in every schedule');

  static String shiftRuleLegacy(String name) =>
      t('$name（全部排班）', '$name (any schedule)');

  static String get shiftAnchorHint => t(
      '提醒落在班次值班时间里时按那天的班次算（跨午夜的班次会落在次日）',
      "A reminder moment inside the shift's working window follows that shift — cross-midnight shifts land on the next day");

  static String get shiftRuleNoSchedule => t(
      '还没有排班表，先把班排上再来选班次',
      'No schedule yet — set one up first');

  static String shiftRuleMissing(List<String> names) => t(
      '当前排班表里没有「${names.join('、')}」',
      'Not in the current schedule: "${names.join(', ')}"');

  static String everyShift(List<String> names) => t(
      '每次${names.join('、')}',
      'On ${names.join(', ')}');

  static String get ruleNeedsShift => t('先选一个班次', 'Pick at least one shift');
  static String get ruleNeedsWeekday =>
      t('先选星期几', 'Pick at least one day of the week');
  static String get ruleNeedsMonthDay => t('先选一天', 'Pick at least one day');
  static String get repeats => t('重复', 'Repeats');
  static String get startsOn => t('从这天起', 'Starts on');
  static String get skipThisOccurrence => t('只这一次不要了', 'Skip this one');
  static String get deleteWholeSeries => t('删除整个重复', 'Delete the whole repeat');
  static String get deleteRecurringTitle => t('这条待办是重复的', 'This todo repeats');
  static String get deleteCustomAlarmTitle =>
      t('删除这条闹钟？', 'Delete this alarm?');
  static String deleteCustomAlarmContent(String name, String time) => t(
      '「$time $name」会被永久删除，响铃也随之取消，无法恢复。',
      '"$time $name" will be deleted for good and will no longer ring. This cannot be undone.');
  static String deleteRecurringContent(String name) => t(
      '「$name」会自己按周期出现。你可以只跳过这一次，也可以让它以后都不再出现。',
      '"$name" comes back on its own. You can skip just this one, or stop it for good.');

  /// 「重复待办」管理面板的入口与标题。
  static String get recurring => t('重复待办', 'Repeating');
  static String get recurringEmpty => t(
      '还没有重复待办。新建待办时把「重复」选上，它就会自己按期出现。',
      'No repeating todos yet. Pick a repeat when adding one and it comes back on its own.');
  static String nextTime(String d) => t('下次 $d', 'Next $d');

  /// 系列编辑器的标题（从管理面板点进来，编的是规则本身，不是某一次）。
  static String get editRecurring => t('编辑重复待办', 'Edit repeating todo');
  static String deleteSeriesContent(String name, int n) => n == 0
      ? t('「$name」以后不会再自己出现了。', '"$name" will no longer come back on its own.')
      : t('「$name」以后不会再自己出现了，已经出现的 $n 条（含已完成的历史）也会一起删掉。',
          '"$name" will no longer come back, and its $n existing entries (including completed history) will be deleted.');

  /// 提醒正文用的规则描述：`每周三 · 09:00`。
  ///
  /// **不带日期是有意的**：重复待办的同一条提醒会跨很多次，写死日期第二次就是
  /// 错的（一次性待办那边相反，正文写的是完整日期，见 `eventReminderBody`）。
  static String ruleWithTime(String rule, String time) =>
      time.isEmpty ? rule : '$rule · $time';

  /// 「不设」在选择器里的取值。
  ///
  /// 用 -1 而不是 null：选择器靠「返回 null = 用户取消 / 点外面关掉」来判断，
  /// 选项本身不能再是 null，否则「选不设」和「直接关掉」分不开。
  static const int remindNone = -1;

  /// 提醒档位：-1 = 不设，0 = 准时（事件当时提醒），其余为提前的分钟数。
  ///
  /// 「准时」是特意留的一档：只有「不设 / 提前 15 分钟」两档时，不想提前、
  /// 只想在事件当时被叫一下的人只能选「不设」，等于没有提醒。
  static const List<int> remindOptions = [remindNone, 0, 5, 15, 30, 60, 1440];

  /// 提醒档位的显示文案。[v] 取 [remindOptions] 里的值。
  static String remindOptionLabel(int v) {
    if (v < 0) return none;
    if (v == 0) return t('准时', 'On time');
    if (v % 1440 == 0) {
      final d = v ~/ 1440;
      return isEn ? '$d d ahead' : '提前$d天';
    }
    if (v % 60 == 0) {
      final h = v ~/ 60;
      return isEn ? '$h h ahead' : '提前$h小时';
    }
    return isEn ? '$v min ahead' : '提前$v分钟';
  }

  /// 没设时间的待办在通知里显示的时间段。
  static String get allDay => t('全天', 'All day');

  /// 待办编辑里的「联动闹钟」开关。
  static String get linkAlarm => t('联动闹钟', 'Ring as alarm');
  static String get linkAlarmHint => t(
      '到点全屏响铃（像班次闹钟那样）；关掉则只弹一条通知',
      'Rings full-screen like a shift alarm; off means a notification only');

  /// 信息卡日期行上的待办提示：只说有几项，不列内容。
  static String todoCount(int n) =>
      isEn ? (n == 1 ? '1 todo' : '$n todos') : '$n 项待办';

  /// 待办提醒的通知通道名（在系统「通知」设置里显示给用户的那个名字）。
  static String get todoReminderChannel => t('待办提醒', 'Todo reminders');

  // 闹钟
  static String get customAlarms => t('自定义闹钟', 'Custom alarms');
  static String get noCustomAlarms => t('还没有自定义闹钟，点下方「新建闹钟」添加。', 'No custom alarms yet, tap "New alarm" below.');

  /// 横屏双排时的同一句空态：「新建闹钟」被收进了标题行右上角，不再是「下方」。
  ///
  /// 单列版式仍用 [noCustomAlarms] —— 那里按钮条确实在屏幕底部。
  static String get noCustomAlarmsCorner => t(
      '还没有自定义闹钟，点右上角「新建闹钟」添加。',
      'No custom alarms yet, tap "New alarm" at the top right.');
  static String get upcoming30 => t('未来 30 天班次闹钟', 'Shift alarms in next 30 days');
  static String get noUpcoming30 => t('近 30 天无班次闹钟', 'No shift alarms in next 30 days');
  static String get testAlarmScheduled => t('已排定测试闹钟，10 秒后响铃', 'Test alarm set, rings in 10s');
  static String get testAlarmFailed => t('测试闹钟排定失败：', 'Test alarm failed: ');

  /// 自定义闹钟在「下一次响铃」摘要里的名字（与原生那批请求里的 label 同一个词）。
  static String get customAlarmTitle => t('自定义闹钟', 'Custom alarm');

  /// 自定义闹钟标题输入框的提示语（可选字段，空着回落 [customAlarmTitle]）。
  static String get alarmTitleHint =>
      t('可选，如「起床」', 'Optional');

  /// 距下一次响铃还有多久。
  ///
  /// 分档只看**人读起来要不要精确**：一分钟内说「马上」，一小时内说分钟，
  /// 一天内说小时+分，再远只说天+小时 —— 秒数对闹钟没有意义。
  static String alarmCountdown(Duration d) {
    final int mins = d.inMinutes;
    if (mins <= 0) return t('马上响', 'any moment');
    if (mins < 60) return t('还有 $mins 分钟', 'in $mins min');
    final int hours = d.inHours;
    final int remMin = mins - hours * 60;
    if (hours < 24) {
      return remMin == 0
          ? t('还有 $hours 小时', 'in $hours h')
          : t('还有 $hours 小时 $remMin 分', 'in $hours h $remMin min');
    }
    final int days = d.inDays;
    final int remHours = hours - days * 24;
    return remHours == 0
        ? t('还有 $days 天', 'in $days d')
        : t('还有 $days 天 $remHours 小时', 'in $days d $remHours h');
  }

  /// 摘要里的日期写法：今天 / 明天 / 11月26日。
  ///
  /// 不 import `domain/shift_rotation.dart` 的 `daysBetween`：那个文件反过来要
  /// 用本文件（`defaultSchedule` 的文案），引入就成环了。这里就地按纯日期算。
  static String alarmDayLabel(DateTime when, DateTime now) {
    final int diff = DateTime.utc(when.year, when.month, when.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
    if (diff == 0) return today;
    if (diff == 1) return t('明天', 'tomorrow');
    return monthDay(when);
  }

  /// 摘要整行：「下一次响铃 · 今天 15:00 · 白班 巡视 · 还有 1 小时 12 分」。
  static String nextAlarmLine(
          String day, String clock, String label, String countdown) =>
      t('下一次响铃 · $day $clock · $label · $countdown',
          'Next alarm · $day $clock · $label · $countdown');
  static String get editAlarm => t('编辑闹钟', 'Edit alarm');
  static String get time => t('时间', 'Time');
  static String get once => t('一次性', 'Once');
  static String get daily => t('每天', 'Daily');
  static String get weekly => t('每周', 'Weekly');
  static String weekday(int i) {
    const zh = ['一', '二', '三', '四', '五', '六', '日'];
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return isEn ? en[i] : '周${zh[i]}';
  }

  // 排班编辑
  static String get editSchedule => t('编辑排班', 'Edit schedule');
  static String get scheduleNotFound => t('该排班不存在，可能已被删除', 'Schedule not found, may have been deleted');
  static String get saveAndReschedule => t('保存并重排闹钟', 'Save & reschedule alarms');
  static String get scheduleName => t('方案名称', 'Schedule name');
  static String get teamSettings => t('班组设置', 'Teams');
  static String get teamName => t('班组名', 'Team name');
  static String get today => t('今天', 'Today');
  static String get myTeam => t('我的班', 'My team');
  static String get setAsMine => t('设为我', 'Set as mine');
  static String get teamHint => t('为每个班组选一个「周期起始日」——那天它从周期第 1 天开始；「设为我」选中你所在的班。', 'Give each team a "cycle start date" — on that day it begins at cycle day 1; "Set as mine" marks your team.');

  /// 撞班提示：周期长度与各组起始日的间隔对不上时，同一天会出现两个班组上同一个班
  /// （见 `crewClashes`）。天数与班组名由调用方算好 —— 这里只负责语序。
  static String crewClashHint(int days, String teamA, String teamB) => t(
      '有 $days 天两个班组上同一个班（$teamA与$teamB）—— 各组的周期起始日与周期长度对不上',
      'Two teams share the same shift on $days day(s) — $teamA and $teamB');

  /// 撞班提示下面那个动作：按「均分」规则重排各组的周期起始日。
  static String get evenCrewStarts =>
      t('按周期长度均分各组起始日', 'Spread team start dates evenly');

  /// 按月模式下的撞班提示：**不带天数**。
  ///
  /// 四年扫描按当日号数去重得到的是**各种月长的并集**，那个数字说不清是「哪个月
  /// 里的几天」（spec §5.2）—— 报出来会是个偏大的假数。按月模式的撞班本来就是
  /// 「班组数比段数还多」这类配置错误，说清**是谁撞谁**就够了。
  static String crewClashHintMonthly(String teamA, String teamB) => t(
      '有班组会在同一天上同一个班（$teamA与$teamB）—— 班组数与切法的段数对不上',
      'Two teams share the same shift on the same day — $teamA and $teamB');

  /// 按月模式下的均分动作：按段数把各组「入场的那一段」摊开。
  static String get evenCrewSegments =>
      t('按段数均分各组入场', 'Spread team entry segments evenly');

  /// 按月模式下班组那一行：「从第 N 段开始」（N 是段序，1 起）。
  static String crewSegmentStart(int n) =>
      t('从第 $n 段开始', 'Starts at segment $n');

  /// 按月模式下的班组说明（换掉了讲「周期起始日」的那一句）。
  static String get monthlyCrewHint => t(
      '各班组按段错开 —— 都在每月同一天换班，只是换到不同的班次上。',
      'Teams offset by segment — all swap shifts on the same day of the month, just to different shifts.');

  static String get rest => t('休息', 'Rest');

  /// 「休息」按天覆盖（哨兵 -1）的内置休班简称（与内置休班「休」一致）。
  static String get restShort => t('休', 'R');
  static String get work => t('工作', 'Work');
  static String get workday => t('上班', 'Workday');
  static String get followHoliday => t('跟随法定节假日（无班次）', 'Follow legal holidays (no shifts)');
  static String get followHolidayHint => t('法定节假日休息，其余按上班', 'Rest on legal holidays, work otherwise');
  static String get holidayScheduleName => t('法定班次', 'Legal-holiday schedule');

  // ── 方案「生效时段」（多排班表按日期衔接） ──
  //
  // 三种「空」各有各的说法，别合并：两端都空 = 不在时间线上（**非当前**那套要
  // 说成「未参与衔接」、当前那套说成「其余日子」），只有起点 = 一直持续，
  // 只有终点 = 不限起点。
  //
  // ⚠️ `effectiveFromDate` / `effectiveUntilDate` / `effectiveRangeSpan` 这三个是
  // **两个标签函数**（`effectiveRangeLabel` 与 `spanRangeLabel`）共用的日期组合，
  // 别当成上面那批「编辑器专属」的一起删掉。
  static String effectiveFromDate(String d) => t('$d 起', 'From $d');
  static String effectiveUntilDate(String d) => t('到 $d', 'Until $d');
  static String effectiveRangeSpan(String a, String b) => t('$a ～ $b', '$a – $b');
  // ── 排班时段（时间线） ──
  static String get scheduleTimeline => t('排班时段', 'Schedule timeline');

  /// 排班管理页另一节的标题。
  ///
  /// 两节各有一个标题（「排班时段」在上、「排班表」在下）：用户 2026-09-30 反馈
  /// 「有点乱，应该分成两个功能区……现在它们连在一起」。
  static String get schedulesSection => t('排班表', 'Schedules');

  static String get remainingTime => t('其余时间', 'Other dates');
  static String get remainingNone => t('无', 'None');
  static String get remainingHint => t('没被时段覆盖的日子，用「其余时间」那一套。',
      'Dates not covered by a period use the one under "Other dates".');

  /// 时间线上**一段都没有**时那一行的说法（行标签 + 两种说明）。
  ///
  /// 「其余时间」得真有「其余」才立得住：只有一套班表、一个段都没有时，那句
  /// 「其余时间 · 五班三倒」会被读成「这是默认的意思吗？」（用户原话：
  /// 「那其实是默认一直都是五班三倒吗？可能让用户看着有点费劲」）。所以那一种
  /// 情形整行换成「全部日子」，说明也改成直说。
  ///
  /// 两种说明分「有兜底班表」与「没有」两版：后者的下一步是**挑一套**，不只是
  /// 「加一段时段」。
  static String get allDates => t('全部日子', 'All dates');
  static String get allDatesHint => t(
      '还没分段 —— 所有日子都用这套班表。要按日期换班表，就加一段。',
      'No periods yet — every date uses this one. Add a period to switch by date.');
  static String get allDatesNoneHint => t(
      '还没分段 —— 这些天没有排班。挑一套班表，或者加一段时段。',
      'No periods yet — these dates have no schedule. Pick one, or add a period.');

  /// 排班表列表里的身份标签：**一个段都没有**时，那套就是「正在使用」
  /// （说「其余时间」等于用「其余」指代「全部」，正是上面那个误解的来源）。
  static String get inUseNow => t('正在使用', 'In use');

  static String get addSpan => t('添加时段', 'Add a period');
  static String get setRemainingNone => t('设为无', 'Set to none');
  static String get manageTimeline => t('管理排班时段', 'Manage the timeline');
  static String spanConflicts(String name, String range) => t(
      '与「$name」的 $range 重叠了 —— 一天只能有一套排班，改开一点或先改那一段。',
      'Overlaps “$name” ($range) — a day can only have one schedule. Adjust the dates or edit that period first.');
  static String get unusedSchedule => t('未使用', 'Unused');
  static String get unusedHint =>
      t('未使用 —— 去上面的「排班时段」把它排进去', 'Unused — put it on the timeline above');
  static String get onTimeline => t('已排入时段', 'On the timeline');

  // 段本身的两端（弹层里的两行）。
  static String get spanFrom => t('从', 'From');
  static String get spanTo => t('到', 'To');
  static String get spanUnbounded => t('不限', 'Any time');
  static String get spanForever => t('一直持续', 'Ongoing');
  /// 段的两端都留空 = 这套方案一直用（不与任何别的段重叠时才有意义）。
  static String get spanAlways => t('一直', 'Always');

  static String spansTwoSchedules(String name, String d) => t(
      '这段跨了两套排班的生效边界（$d 起换成「$name」），请分开调整。',
      'This range spans a schedule boundary (switches to “$name” on $d); adjust them separately.');

  /// 打开「跟随法定节假日」会清空班次定义，保存时连带丢掉引用它们的按天覆盖
  /// （`saveSchedule` 的悬空清理）。会真的丢东西时先问一次 —— 切回来恢复的默认
  /// 班次是**全新的 id**，那些覆盖接不回去。
  static String get followHolidayConfirmTitle =>
      t('清空班次定义？', 'Clear shift definitions?');
  static String followHolidayDropsOverrides(int n) => t(
      '本方案有 $n 天单独调整过。切到「跟随法定节假日」会清空班次定义，保存后这些天的调整会一并消失，且无法恢复。',
      'This schedule has $n individually adjusted day(s). Switching to "follow legal holidays" clears every shift definition, so after saving those adjustments are gone for good.');
  static String get shiftName => t('名称', 'Name');
  static String get start => t('开始', 'Start');
  static String get end => t('结束', 'End');
  static String get crossesMidnight => t('（结束早于开始，或晚于 24:00 = 跨午夜）', '(ends before start, or past 24:00 = crosses midnight)');
  static String get linkedAlarm => t('联动闹钟', 'Linked alarm');

  /// 班次编辑器里的「夜班」标记 —— 统计页的夜班天数只认它。
  static String get nightShift => t('夜班', 'Night shift');

  /// 「夜班」开关下面那行说明。**它只影响统计** —— 不参与轮转、不影响闹钟。
  static String get nightShiftHint => t(
      '只算进统计页的「夜班天数」，不影响轮转与闹钟',
      'Counts towards night days in Statistics only — no effect on rotation or alarms');
  static String get alarmTime => t('响铃', 'Alarm');

  /// 联动闹钟的触发锚点：固定钟点 / 上班时刻 / 下班时刻。
  ///
  /// 分段器只有 3 格，窄屏（200dp 小窗）里容不下长标签 —— 用两字短词，
  /// 实际响铃钟点显示在上面的时间块里。
  static String get alarmAnchorFixed => t('固定', 'Fixed');
  static String get alarmAnchorStart => t('上班', 'Start');
  static String get alarmAnchorEnd => t('下班', 'End');

  static String get addAlarm => t('添加闹钟', 'Add alarm');

  /// 闹钟名输入框的标签与提示。
  ///
  /// 标签只写「名称」两个字的理由（2026-09-21 出图时看到的）：写全「名称（可选）」
  /// 在 120 宽的框里会被截成「名称（可…」，而**加宽这个框又会把左边时间块挤窄**
  /// —— 那里最长的值是「前一天 22:00」（v0.8.9 专门做出来的一档），被截更糟。
  /// 「可选」那半句挪进 hint：点进去（或填了字）就看得见。
  static String get alarmNameOptional => t('名称', 'Name');
  static String get alarmNameHint => t('如「午休」', 'e.g. "Nap"');

  /// 每个班次几个闹钟的上限。
  ///
  /// 数字与 `domain/shift_rotation.dart` 的 `maxAlarmsPerShift` 必须一致（那边是
  /// 权威定义）。本文件**有意不 import 它**：`l10n.dart` 只依赖 intl 这件性质
  /// （纯 Dart、能被 `dart test` 直接跑）比少写一个数字值钱。
  static String get alarmLimitReached =>
      t('每个班次最多 10 个闹钟', 'Up to 10 alarms per shift');

  /// 联动闹钟的响铃标题。[label] 是这条闹钟自己的名字（可空）。
  ///
  /// 从前这里是 `'${shift.name}提醒'` 拼裸中文 —— 英文界面下会露出中文。
  /// 名字为空的判定连空白一起算：用户在输入框里敲了个空格不该变成「白班 · 」。
  static String shiftAlarmTitle(String shiftName, String? label) {
    final name = label?.trim();
    if (name == null || name.isEmpty) {
      return t('$shiftName提醒', '$shiftName alarm');
    }
    return '$shiftName · $name';
  }

  /// 叠加轨的班次闹钟标题：带上方案 / 叠加的展示名，和主轨区分开。
  static String overlayShiftAlarmTitle(
      String sourceLabel, String shiftName, String? label) {
    final base = shiftAlarmTitle(shiftName, label);
    final src = sourceLabel.trim();
    return src.isEmpty ? base : '$src · $base';
  }

  /// 响铃时间落在上班**前一天**时的钟点写法（班次编辑的选择块 / 日历信息卡）。
  ///
  /// 中英语序不同（中文把「前一天」放前面、英文放括号里），所以整串交给 [t]
  /// 而不是拼接前缀 —— 直接拼会在英文界面下露出中文语序。
  static String clockPrevDay(String time) =>
      t('前一天 $time', '$time (day before)');

  /// 响铃落在上班前一天时的标记（闹钟列表行的时间下面那行小字）。
  static String get prevDay => t('前一天', 'day before');

  /// 响铃时间落在班次**次日**时的钟点写法（16:30–次日 00:30 的班中 / 下班后闹钟）。
  ///
  /// 与 [clockPrevDay] 同一条语序理由：整串交给 [t]，不拼前缀。
  static String clockNextDay(String time) => t('次日 $time', '$time (next day)');

  /// 响铃落在班次次日时的标记（闹钟列表行的时间下面那行小字）。
  ///
  /// **与 [nextDay] 是两个键，别合并**：那个是「结束时间落在次日」的**前缀**
  /// （英文带尾空格、直接接钟点，见 `timeRange` 与结束时间那块 chip）。
  static String get nextDayMarker => t('次日', 'next day');

  /// 班次编辑里响铃时间下面那行小字（三档通用）：有闹钟不落在班次当天时，
  /// 拿**第一条非当天**的举例说清它落在哪天。
  ///
  /// [labeledTime] 已经是带日前缀的整串（`前一天 23:00` / `次日 00:15`），
  /// 所以这里不再自己拼 —— 拼了中英语序会打架（同 [clockPrevDay] 那条）。
  static String alarmDayHint(String start, String labeledTime) => t(
      '上班 $start，有一条闹钟排在$labeledTime',
      'Shift starts $start — one alarm rings $labeledTime');

  /// 没填上班时间时的那行小字：判断不了，闹钟按当天算。
  static String get alarmNoStartHint =>
      t('未填上班时间，闹钟按当天算', 'No start time — the alarm rings that day');

  static String get notSet => t('未设置', 'Not set');
  static String get schedule => t('排班', 'Schedule');
  static String dayN(int n) => isEn ? 'Day $n' : '第 $n 天';

  /// 第 [i] 个班组的默认名（[i] 从 0 起）。
  ///
  /// 唯一来源：编辑器的班组步进器与「新建排班」的创建路径都调它，
  /// 免得两处各写一份、英文界面下漏出中文。
  static String defaultTeamName(int i) {
    if (isEn) return 'Team ${i + 1}';
    const names = ['一', '二', '三', '四', '五', '六', '七', '八'];
    return i < names.length ? '${names[i]}班' : '${i + 1}班';
  }

  /// [n] 个班组的完整默认名列表。
  ///
  /// 创建方案时必须传完整长度：多班组模板（五班三倒、六班三倒…）只带 4 个
  /// 默认名，靠数据库出口补位的话就得到了一份绕过本地化的名字。
  static List<String> defaultTeamNames(int n) =>
      List.generate(n, defaultTeamName);

  // 编辑器
  static String get shiftClasses => t('班次设置', 'Shift types');
  static String get shiftClassesHint =>
      t('先把你的班次各定义一次，下面周期里直接引用', 'Define each shift once, then reuse it in the cycle');
  static String get addShiftClass => t('添加班次', 'Add shift');
  static String get deleteShiftClassInUse =>
      t('周期里还有 {n} 天在用这个班次，先把它们改成别的', 'Still used by {n} day(s) in the cycle');
  static String get deleteShiftClassTitle =>
      t('删除这个班次？', 'Delete this shift?');
  static String deleteShiftClassContent(String name) => isEn
      ? 'Delete "$name"? This cannot be undone.'
      : '将删除「$name」，此操作不可撤销。';

  /// 删班次定义时的追加警告：这个班次还被 [n] 天单独覆盖着。
  ///
  /// `saveSchedule` 的悬空清理会连带删掉引用它的覆盖行（spec §4.2），而重加
  /// 一个班次是**新 id**，那些覆盖接不回来 —— 所以删之前必须把天数说清楚，
  /// 不能只提时间 / 颜色 / 闹钟。
  static String deleteShiftClassOverridesLost(int n) => t(
      '还有 $n 天单独改成了这个班次，删除后这些天的调整也会一并消失。',
      'It is also the shift for $n individually adjusted day(s); those adjustments will be removed too.');
  static String get cycleSection => t('周期设置', 'Cycle');
  static String get cycleLengthUnit => t('天', 'days');
  static String get myCycleStart => t('我这组从这个周期开始', 'My crew starts this cycle on');
  static String get crewCycleStart => t('周期起始日', 'Cycle start date');
  // 英文用 'Abbr' 而不是 'Short'：这个标签浮在 60pt 宽的窄输入框上，
  // 'Short'（5 字）会被裁成「Sh…」，'Abbr'（4 字）放得下且更准确。
  static String get abbrLabel => t('简称', 'Abbr');

  /// 「班组设置」折叠时的副标题：把当前班组名亮出来，并明说可以改名。
  ///
  /// 这一条是从真机反馈倒推出来的：改名的输入框**本来就有**，但那一节默认折叠、
  /// 标题从前写着「可选，用于查看其他班组」，用户和作者都没发现名字能改。
  /// 「点开可改名」不能只藏在展开之后。
  static String teamSettingsHint(String names) =>
      t('$names · 点开可改名', '$names · tap to rename');

  /// 折叠副标题装不下完整班组名时的降级串（8 个长名字在两行里放不下）。
  ///
  /// 本仓的降级顺序是「折行 > 按宽缩小 > 换短串」—— 这里换短串，因为把
  /// 8 个自定义名字缩到 6px 就等于没写。
  static String teamSettingsShortHint(int n) => t(
      '$n 个班组 · 点开可改名',
      n == 1 ? '1 crew · tap to rename' : '$n crews · tap to rename');

  // ── 按月排班 ────────────────────────────────────────────────────────────
  //
  // 「一套方案二选一：按周期轮换（连续周期）还是按月（每月 1 号归零）」。
  // 措辞上**不用「排班方式」那类大词**：这一处切换的只是「日子怎么数」。
  static String get scheduleModeCycle => t('按周期', 'By cycle');
  static String get scheduleModeMonthly => t('按月', 'By month');

  /// 按月那张卡的小标题（周期那张卡对应的是 [cycleSection]）。
  static String get monthlySection => t('按月切法', 'Monthly split');

  /// 按月切法有几段。
  ///
  /// **单位是「段」，不是 [cycleLengthUnit] 那个「天」** —— 用「天」会写出
  /// 「3 天」这种说不通的数（独立审查抓的：那是这个功能的**主面板**上的数字）。
  static String monthlySegmentCount(int n) =>
      t('$n 段', n == 1 ? '1 segment' : '$n segments');

  /// 段列表左边那一列：「每月第 N 天起」。
  static String monthlyFromDay(int n) => t('每月第 $n 天起', 'From day $n');

  static String get monthlyAddSegment => t('添加一段', 'Add a segment');

  static String get monthlyDeleteSegmentTitle => t('删掉这一段', 'Remove this segment');

  /// 删一段 = **并进上一段**（唯一能保持「不空档」的删法），所以要把这件事说出来。
  static String monthlyDeleteSegmentContent(int day) => t(
      '从每月第 $day 天起的这一段会并进上一段 —— 那些天改用上一段的班次。',
      'From day $day on will be merged into the previous segment and take its shift.');

  /// 「结束时间落在次日」的前缀（中文直接接钟点，英文要留空格）。
  ///
  /// 只作前缀用；成串的「开始 – 结束」走 [timeRange]，那里中英语序不同。
  static String get nextDay => t('次日', 'next day ');

  /// 「开始 – 结束」；跨午夜时中文插「次日」、英文在括号里注明。
  ///
  /// 中英两种语序不同，所以整串交给 [t] 而不是拼接前缀 ——
  /// 直接拼 `'次日'` 会在英文界面下露出中文。
  static String timeRange(String start, String end, bool crossesMidnight) =>
      crossesMidnight
          ? t('$start – 次日$end', '$start – $end (next day)')
          : '$start – $end';
  static String get newShiftName => t('新班次', 'New shift');
  static String get shiftColor => t('班次颜色', 'Shift color');

  /// 自我取色那一层里的三句。
  ///
  /// `shiftColorHex` 是那个输入框的标签；`shiftColorPreview` 标在那两颗真的日历小样
  /// 上面；`shiftColorCustomHint` 只在敲进去的值解析不出来时出现 —— 它**举一个例子**
  /// 而不是只说「格式不对」，因为「十六进制」这个词对多数人不构成提示。
  static String get shiftColorHex => t('颜色值', 'Hex');
  static String get shiftColorPreview => t('在日历上的样子', 'On a calendar cell');
  static String get shiftColorCustomHint =>
      t('颜色值格式不对，例如 #4C8DFF', 'Not a color — try #4C8DFF');
  static String get previewNext14 => t('未来 14 天', 'Next 14 days');

  // 排班管理
  static String get current => t('当前', 'current');
  static String get addSchedule => t('新增排班', 'New schedule');
  static String get deleteScheduleTitle => t('删除排班？', 'Delete schedule?');
  static String deleteScheduleContent(String name) => isEn
      ? 'Delete "$name"? This cannot be undone.'
      : '将删除「$name」，此操作不可撤销。';
  static String get newSchedule => t('新排班', 'New schedule');
  static String teamCountN(int n) => isEn ? '$n teams' : '$n 个班组';

  // 选择倒班方式
  static String get pickShiftPattern => t('选择你的倒班方式', 'Pick your shift pattern');
  static String get pickShiftPatternHint =>
      t('选一个和你班表最像的，建好之后还能随时改', 'Pick the closest one — you can tweak it anytime');
  static String get searchPattern => t('搜索倒班方式', 'Search shifts');
  // 英文原标题是 `Start from scratch`，但这条路并不给空白 —— 它塞一套默认
  // 四班两倒进去（见 `createScheduleFromTemplatePicker` 里 `?? d.cycle` 那一串），
  // 中文副标题「从默认四班两倒开始」才是实情。标题跟副标题不能自相矛盾。
  static String get customPattern => t('我自己排', 'Build my own');

  /// 倒班方式列表的分组标题。
  ///
  /// 分组在数据层是**语言无关键**（`ShiftTemplate.groupKey`），这里映射到
  /// 当前语言的显示名。键与显示名都必须与 `shiftTemplateGroups` 对得上 ——
  /// 对不上的键会走 `_ => key` 原样露出，英文界面上就会冒出一个 `h12`。
  ///
  /// 模板自身的标题/副标题**不在这里** —— 那是内容文案，跟着模板数据走，
  /// 见 `domain/shift_templates.dart`。
  static String templateGroup(String key) => switch (key) {
        'h12' => t('12 小时制', '12-hour shifts'),
        'h8' => t('8 小时制', '8-hour shifts'),
        'h6' => t('6 小时制', '6-hour shifts'),
        'duty' => t('值班制', '24-hour duty'),
        'office' => t('常白', 'Day shift only'),
        _ => key,
      };
  static String get customPatternHint => t('从默认四班两倒开始，边看边改', 'Start from the default and edit as you go');

  /// 选择页那张「按月排班」的卡 —— 与「我自己排」平级，都是「从零开始」那一类。
  static String get monthlyPattern => t('按月排班', 'Monthly roster');
  static String get monthlyPatternHint =>
      t('每个月重复一套切法', 'The same split repeats every month');

  /// 选择页最后那一组的组名，装「按月排班」与「我自己排」两张卡。
  ///
  /// **这两张卡原来没有组名**，是裸挂在分组循环后面的 —— 而最后一个分组是
  /// 「常白」，于是它们看起来就归在常白里（用户 2026-10-13 真机反馈：「它把倒班
  /// 方式归类到了长白班那里，这是不对的吧？」）。它们本来也不是内置的轮转方式，
  /// 而是两条**从零开始**的路。
  static String get fromScratchGroup => t('从零开始', 'Start from scratch');

  static String get noPatternMatch => t('没找到匹配的倒班方式', 'No matching pattern');

  /// 搜索落空时的下一句。
  ///
  /// **必须有这一句**：搜索框的提示语教用户「按行话名去搜」（`searchPattern`
  /// 举的例子就是真别名「上24休48」），所以照做的人完全可能搜不到 —— 内置模板
  /// 只有 20 种，班表有几百种。从前这里只有 `noPatternMatch` 一行，是个死胡同：
  /// 搜索框承诺「我们有，你找找」，撞空之后又不告诉他「我们其实没有，选个最像的
  /// 进去改」。2026-09-23 的「上12休24」反馈就是这么卡住的。
  static String get noPatternMatchHint => t(
      '换个说法再搜，或者从下面挑一个最接近的 —— 建好之后时间、几天一轮都能改',
      'Try another name, or start from the closest one below — times and cycle length are editable afterwards');
  /// 模板卡片底部那行「每天在岗 N 个班组」。
  ///
  /// 中英语序不同（中文把数量放中间、英文放句首），整串交给 [t] ——
  /// 拿「每天在岗」+ 数字 + 「个班组」拼出来的英文是「on duty 2 crews」。
  static String crewsOnDutyCount(int n) =>
      isEn ? '$n crews on duty' : '每天在岗 $n 个班组';

  // 「我的模板」（用户自己存的模板）
  static String get myTemplates => t('我的模板', 'My templates');
  static String get manageTemplates => t('管理', 'Manage');
  static String get saveAsTemplate => t('存为模板', 'Save as template');
  static String get templateName => t('模板名称', 'Template name');
  static String get renameTemplate => t('重命名模板', 'Rename template');
  static String get deleteTemplateTitle => t('删除模板？', 'Delete template?');
  static String deleteTemplateContent(String name) => isEn
      ? 'Delete "$name"? This cannot be undone.'
      : '将删除「$name」，此操作不可撤销。';
  /// 存完模板的提示条。**要写上哪儿找**：用户存完的第一反应就是去找它，
  /// 而「我的模板」那一组在新建排班的选择页里，不在「我的」页。
  static String templateSaved(String name) => t(
      '已存为模板「$name」—— 新建排班时可选', 'Saved as template "$name" — pick it when creating a schedule');
  /// 空白表（跟随法定节假日）没有班次与周期，没东西可存。
  static String get templateNeedsPattern =>
      t('这套是空白表（跟随法定节假日），没有班次可存', 'Nothing to save — this schedule has no shifts');
  /// 「我的模板」卡片上的副标题：周期天数 + 班组数。
  ///
  /// 内置模板的副标题（「五班三倒 · 10 天一轮」）是作者手写的，用户存的那些
  /// 没有这句文案，只能按结构现算 —— 所以中英语序同样整串交给 [t]。
  static String savedTemplateSubtitle(int days, int teams) => t(
      '$days 天一轮 · $teams 个班组', '$days-day cycle · $teams teams');

  /// 按月模板的副标题 —— 它的「轮换长度」不是一个天数，而是**每月切几段**。
  /// 沿用 [savedTemplateSubtitle] 会写出「0 天一轮」（月方案的周期本来就是空的）。
  static String savedTemplateSubtitleMonthly(int segments, int teams) => t(
      '每月 $segments 段 · $teams 个班组',
      '$segments segments a month · $teams teams');

  /// 组合模板卡片：在原有副标题后补上「含 N 个附加排班」。
  static String savedTemplateWithOverlays(String base, int count) => t(
      '$base · 含 $count 个附加排班',
      count == 1
          ? '$base · 1 additional schedule'
          : '$base · $count additional schedules');

  /// 套用组合模板会把附加排班顶超上限时的提示。
  static String savedTemplateOverlayLimit(
          int max, int existing, int need) =>
      t(
          '附加排班最多 $max 个：现有 $existing 个，这套模板还需 $need 个 —— 请先到「排班管理 → 附加排班」删掉不需要的再试',
          'Up to $max additional schedules: $existing already added and this template needs $need more — remove some under Schedule management → Additional schedules and try again');

  /// 排班管理页里按月方案那一行的尾巴。
  ///
  /// **替掉基准日**：按月不用它（每月 1 号恒等于第一段），印出来就是个不生效的值。
  static String scheduleMonthlySummary(int segments) =>
      t('每月 $segments 段', '$segments segments a month');

  // 日历
  static String get prevMonth => t('上个月', 'Previous month');
  static String get nextMonth => t('下个月', 'Next month');
  /// 信息卡里那行「这天没排班」。**指路要指对地方** —— 时段现在在
  /// 「我的 → 排班管理 → 排班时段」，不再是「我的」页上直接编辑排班。
  static String get noSchedule => t('这段时间没有排班（去「排班时段」加一段）',
      'No schedule for these dates (add a period under "Schedule timeline")');
  static String get restNoAlarm => t('休息日 · 不响闹钟', 'Rest day · no alarm');
  static String get alarmOff => t('闹钟：未开启', 'Alarm: off');
  static String alarmAt(String time) => isEn ? 'Alarm $time' : '闹钟 $time';

  /// 信息卡上「首条闹钟 + 一共几条」。
  ///
  /// 那一行是 `maxLines: 1` + 省略号、卡片又是定高的，把每条时刻都铺开会把
  /// 后面的内容挤掉（还会顶高卡片、连带把日历网格挤矮）。
  static String alarmFirstOfMany(String time, int total) => t(
      '闹钟 $time 等 $total 个', 'Alarm $time (+${total - 1})');
  static String get otherCrews => t('其他班组', 'Other crews');

  /// 「本月统计」那一行的前缀，后面接 `早12 · 午8 · 夜8 · 休6`（班次简称
  /// 直接取 `ShiftClass.shortLabel`，日历格子里已经在用那一套，中英文各自成立）。
  ///
  /// v0.14.7 起 App 底栏信息卡不再画这一行（统计页接管），只剩**桌面小组件的
  /// 今日卡**在用 —— 别因为它「界面上没了」就把这个串删掉。
  static String get monthTally => t('本月', 'This month');
  static String get savedAndRescheduled => t('已保存并重排闹钟', 'Saved & alarms rescheduled');
  static String switchedTo(String name) => isEn ? 'Switched to $name' : '已切换到 $name';

  // ── 日级请假 / 加班 ──
  static String get leave => t('请假', 'Leave');
  static String get overtime => t('加班', 'Overtime');
  static String get leaveHint =>
      t('整天请假会同时取消这天的班次闹钟', 'A full-day leave also cancels that day\'s shift alarm');
  static String get overtimeHint =>
      t('加班时长叠加在当天工时上', 'Overtime is added on top of the day\'s hours');
  static String get fullDay => t('整天', 'Full day');
  static String get halfDay => t('半天', 'Half day');
  static String get dayExtraExisting => t('已有记录', 'Existing record');

  // ── 请假类型 / 备注（v0.13.17） ──

  /// 请假类型那一行的标题。
  static String get leaveKindTitle => t('请假类型', 'Leave type');

  /// 类型可以不选 —— 这句说明为什么可以空着。
  static String get leaveKindHint =>
      t('可不选；选了以后回看时能分清是什么假', 'Optional — pick one so you can tell later');

  static String get leaveKindAdd => t('＋ 自定义', '+ Custom');
  static String get leaveKindAddTitle => t('自定义请假类型', 'Custom leave type');
  static String get leaveKindNameHint => t('最多 8 个字', 'Max 8 characters');
  static String get leaveKindDeleteTitle => t('删除这个类型？', 'Delete this type?');
  static String get leaveKindDeleteBody => t(
      '已有记录会保留原来的名字，只是不再出现在选择列表里。',
      'Existing records keep the name; it only disappears from the picker.');
  static String get leaveKindLongPressHint =>
      t('长按自定义类型可删除', 'Long-press a custom type to delete');

  /// 类型键 → 显示名。内置走双语，自定义取记录里存的名字，空值返回 null。
  static String? leaveKindLabel(String? key) {
    if (key == null || key.isEmpty) return null;
    final custom = customLeaveKindName(key);
    if (custom != null) return custom;
    return switch (key) {
      'annual' => t('年假', 'Annual leave'),
      'personal' => t('事假', 'Personal leave'),
      'sick' => t('病假', 'Sick leave'),
      'compensatory' => t('调休', 'Time off in lieu'),
      'other' => t('其他', 'Other'),
      // 以后新增的内置键：读得懂就显示原文，也不让统计页崩掉。
      _ => key,
    };
  }

  /// 日历格子里用的首字：年 / 事 / 病 / 调 / 其 /（自定义类型首字）。
  static String leaveKindShort(String? key) {
    final label = leaveKindLabel(key);
    if (label == null || label.isEmpty) return t('假', 'L');
    return label.characters.first;
  }

  /// 日历格子农历行前面的短标签（不带尾随空格）：
  /// 调休上班日中文是「班」、英文用 W（workday）；加班中文「加」、英文 OT。
  /// 与 `calendar_screen.dart` 的格子富文本、`guideCalDesc` 的帮助文案同一处出处。
  static String get cellMakeupTag => t('班', 'W');
  static String get cellOvertimeTag => t('加', 'OT');

  /// 取色弹层里两颗日历小样的占位字（没传班次简称时用）。
  static String get colorSampleDefault => t('班', 'S');

  static String get note => t('备注', 'Note');
  static String get noteHint =>
      t('例如：家里有事、去医院', 'e.g. family matter');


  /// 分钟数 → 「4小时30分」/「4h 30m」；整小时不写「0分」。
  static String durationText(int minutes) {
    final m = minutes < 0 ? 0 : minutes;
    final h = m ~/ 60, r = m % 60;
    if (h == 0 && r == 0) return isEn ? '0h' : '0小时';
    if (h == 0) return isEn ? '${r}m' : '$r分';
    if (r == 0) return isEn ? '${h}h' : '$h小时';
    return isEn ? '${h}h ${r}m' : '$h小时$r分';
  }

  /// 年假说明（弹层选中年假时显示）。
  static String get annualLeaveHint => t(
      '年假按整天计，每个选中日期 1 天（24 小时）；跨天夜班请同时选中班次开始日与次日',
      'Annual leave is counted in full days — 1 day (24 h) per selected date; for overnight shifts, select both the start day and the next day');

  /// 年假天数文本：「N 天」/「N day(s)」。
  static String annualLeaveDaysText(int days) =>
      isEn ? '$days ${days == 1 ? 'day' : 'days'}' : '$days 天';

  /// 信息卡上的请假片段：年假按天（「年假 N 天」），其他假别仍按分钟。
  static String extraLeaveLine(int minutes, {String? kind, int? days}) {
    final name = leaveKindLabel(kind) ?? leave;
    if (isAnnualLeaveKind(kind) && minutes > 0) {
      final d = (days != null && days > 0)
          ? days
          : annualLeaveDaysFromMinutes(minutes);
      return '$name ${annualLeaveDaysText(d)}';
    }
    return '$name ${durationText(minutes)}';
  }

  static String extraOvertimeLine(int minutes) =>
      isEn ? 'Overtime ${durationText(minutes)}' : '加班 ${durationText(minutes)}';

  /// 「请假 4小时 · 加班 2小时」—— 只列有值的那几项。
  static String? dayExtraLine(int leaveMinutes, int overtimeMinutes,
      {String? leaveKind}) {
    final parts = <String>[
      if (leaveMinutes > 0) extraLeaveLine(leaveMinutes, kind: leaveKind),
      if (overtimeMinutes > 0) extraOvertimeLine(overtimeMinutes),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// 信息卡上的备注行：「请假备注：xxx · 加班备注：yyy」。两条都空时返回 null。
  static String? dayExtraNoteLine(String? leaveNote, String? overtimeNote) {
    final parts = <String>[
      if (leaveNote != null && leaveNote.isNotEmpty)
        isEn ? 'Leave note: $leaveNote' : '请假备注：$leaveNote',
      if (overtimeNote != null && overtimeNote.isNotEmpty)
        isEn ? 'Overtime note: $overtimeNote' : '加班备注：$overtimeNote',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// 「调整班次」弹层里那行备注框的标签。
  static String get shiftNoteLabel => t('备注（可选）', 'Note (optional)');

  /// 备注框的占位提示 —— 说清楚这行是干嘛用的，别让人以为要写理由。
  ///
  /// 英文必须短：320 宽的窗里输入框只剩一百多 dp，长句子会被省略号截掉
  /// （`text_fit_guard` 会红）。
  static String get shiftNoteHint =>
      t('例如：跟张三换了班', 'e.g. shift swap');

  /// 信息卡上的**调班备注**行（与请假 / 加班备注并列，但各存各的）。
  static String shiftNoteLine(String note) =>
      isEn ? 'Note: $note' : '备注：$note';

  /// 调班弹层里「只存备注、不改班次」那颗按钮。
  ///
  /// 2026-12-09 issue #18：原来备注只能随「点某个班次」一起提交，用户改完备注
  /// 直接退出弹层就丢了。这颗按钮把「保存备注」变成一条独立的提交路径。
  static String get saveNote => t('保存备注', 'Save note');

  /// 只保存备注后弹出的提示。
  static String get noteSaved => t('备注已保存', 'Note saved');

  static String dayExtraSaved(String range, String kind, String duration) => isEn
      ? 'Saved $kind $duration on $range'
      : '已记录 $range $kind $duration';

  static String dayExtraCleared(String range, String kind) =>
      isEn ? 'Cleared $kind on $range' : '已清除 $range 的$kind';

  // ── 统计页 ──
  static String get statistics => t('统计', 'Statistics');
  static String get statsMonth => t('月', 'Month');
  static String get statsYear => t('年', 'Year');
  static String get statsThisMonth => t('本月', 'This month');
  static String get statsThisYear => t('今年', 'This year');
  static String get statsActual => t('实际在岗', 'Hours worked');
  static String get statsNormal => t('正常', 'Regular');
  static String get statsWorkDays => t('上班', 'Work days');
  static String get statsRestDays => t('休息', 'Rest days');
  static String get statsLeave => t('请假', 'Leave');
  static String get statsOvertime => t('加班', 'Overtime');
  static String get statsAverage => t('平均', 'Average');
  static String get statsBreakdown => t('班次分布', 'By shift');
  static String get statsHolidayWork => t('法定节假日上班', 'Worked on holidays');
  static String get statsNightShifts => t('夜班', 'Night shifts');
  static String get statsLongestWork => t('最长连班', 'Longest work streak');
  static String get statsLongestRest => t('最长连休', 'Longest rest streak');
  static String get statsUnscheduled => t('未排班', 'Unscheduled');
  static String get statsBlankDays => t('无班次', 'No shifts');
  static String get statsNoSchedule => t('这段时间还没有排班', 'No schedule for this period');
  static String get statsBlankHint => t(
      '这套班表没有班次（跟随法定节假日），无法统计工时',
      'This schedule has no shifts (follows public holidays), so hours cannot be calculated');
  static String statsDays(int n) => isEn ? '$n d' : '$n天';
  static String statsMissingTime(int n) => isEn
      ? '$n work day(s) have no times set and were counted as 0 h'
      : '$n 天班次未设时间，未计入工时';
  static String statsAverageValue(double hours) => isEn
      ? '${hours.toStringAsFixed(1)} h / shift'
      : '${hours.toStringAsFixed(1)} 小时 / 班';
  static String statsYearLabel(int year) => isEn ? '$year' : '$year年';
  static String statsMonthShort(int month) => isEn
      ? const [
          'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
        ][month - 1]
      : '$month月';
  static String statsBreakdownLine(int normal, int overtime, int leave) {
    final parts = <String>[
      '${L10n.statsNormal} ${durationText(normal)}',
      if (overtime > 0) '${L10n.statsOvertime} ${durationText(overtime)}',
      if (leave > 0) '${L10n.statsLeave} ${durationText(leave)}',
    ];
    return parts.join(' · ');
  }

  // ── 统计页的图 / 口径 / 导出（v0.13.17） ──

  /// 「出勤构成」分段条。
  static String get statsComposition => t('出勤构成', 'Day composition');

  /// 100% 分段条里「整天请假」那一段。
  static String get statsFullLeave => t('整天请假', 'Full-day leave');

  /// 环形图中心那一行的小字。
  static String get statsWorkDaysCenter => t('上班', 'Work');

  /// 请假构成（按类型）。
  static String get statsLeaveKinds => t('请假构成', 'Leave by type');
  static String get statsLeaveUnspecified => t('未分类', 'Unspecified');

  /// 年视图顶部那张 12 根柱的图。
  static String get statsMonthlyHours => t('月度工时', 'Monthly hours');

  /// 年视图里 12 个月的下钻列表。
  static String get statsByMonth => t('按月查看', 'By month');

  /// 出勤亮点卡（法定节假日 / 夜班 / 最长连班 / 最长连休）。
  static String get statsFacts => t('出勤亮点', 'Highlights');

  /// 底部可展开的「统计口径」卡。
  static String get statsMethod => t('统计口径', 'How it is calculated');
  static List<String> get statsMethodLines => isEn
      ? const [
          'Hours worked = regular hours + overtime. Overtime never offsets leave.',
          'One shift = end − start. A night shift crossing midnight counts entirely on the day it starts.',
          'Full-day leave is not counted as a work day; partial leave is subtracted from that day\'s hours.',
          'A no-shift schedule (follows public holidays) never invents work or rest days — those days count as "no shifts".',
          'Average per shift = regular hours ÷ work days (overtime excluded).',
          'The monthly average line only counts months with hours > 0.',
        ]
      : const [
          '实际在岗 = 正常工时 + 加班工时；加班单列，不与请假抵扣。',
          '单班时长 = 结束 − 开始；跨午夜的夜班整段算在上班开始那天。',
          '整天请假不计上班天数；半天请假从当天工时里扣。',
          '空白表（跟随法定节假日）不合成上班 / 休息，只计「无班次」。',
          '平均每班 = 正常工时 ÷ 上班天数（不含加班）。',
          '月度工时的均值线只统计工时 > 0 的月份。',
        ];

  // ── 统计数据导出（CSV） ──
  static String get statsExport => t('导出', 'Export');
  static String get exportTitle => t('导出统计数据', 'Export statistics');
  static String get exportRange => t('导出区间', 'Date range');
  static String get exportStart => t('开始', 'Start');
  static String get exportEnd => t('结束', 'End');
  static String get exportFields => t('导出字段', 'Fields');
  static String get exportAll => t('全选', 'All');
  static String get exportGenerate => t('生成 CSV', 'Create CSV');
  static String get exportDone => t('已生成 CSV', 'CSV saved');
  static String get exportCancelled => t('已取消导出', 'Export cancelled');
  static String get exportFailed => t('导出失败', 'Export failed');
  static String get exportEmpty =>
      t('区间内没有可导出的数据', 'Nothing to export in this range');

  static String get exportFieldDate => t('日期', 'Date');
  static String get exportFieldWeekday => t('星期', 'Weekday');
  static String get exportFieldSource => t('排班/来源', 'Source');
  static String get exportFieldStatus => t('状态', 'Status');
  static String get exportFieldShift => t('班次', 'Shift');
  static String get exportFieldTimes => t('起止时间', 'Start–end');
  static String get exportFieldHours => t('工时（小时）', 'Hours');
  static String get exportFieldLeaveKind => t('请假类型', 'Leave type');
  static String get exportFieldLeave => t('请假（小时）', 'Leave (h)');
  static String get exportFieldOvertime => t('加班（小时）', 'Overtime (h)');
  static String get exportFieldNight => t('夜班', 'Night shift');
  static String get exportFieldHoliday => t('法定节假日', 'Public holiday');
  static String get exportFieldNote => t('备注', 'Note');

  static String get exportStatusWork => t('上班', 'Work');
  static String get exportStatusRest => t('休息', 'Rest');
  static String get exportStatusFullLeave => t('整天请假', 'Full-day leave');
  static String get exportStatusBlank => t('无班次', 'No shifts');
  static String get exportStatusUnscheduled => t('未排班', 'Unscheduled');
  static String get exportYes => t('是', 'Yes');
  static String get exportNo => t('否', 'No');

  /// 统计页的排班筛选条。
  static String get statsScopeLabel => t('统计范围', 'Scope');
  static String get statsScopeAll => t('全部', 'All');
  static String get statsScopePrimary => t('主排班', 'Main');

  /// CSV「排班/来源」列：主排班 / 各附加排班。
  static String statsSourcePrimary(String name) =>
      t('主排班 · $name', 'Main · $name');
  static String statsSourceOverlay(String name) =>
      t('附加 · $name', 'Additional · $name');
  /// CSV「方案/来源」列：手动临时加的一班。
  static String statsSourceManual() => t('临时班次', 'One-off shift');

  /// 星期几的短名（CSV 一列用）。
  static String weekdayShort(DateTime d) {
    const zh = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return (isEn ? en : zh)[d.weekday - 1];
  }

  /// `yyyy-MM-dd`，CSV 与文件名共用。
  static String isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static List<String> get weekdays => isEn
      ? const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
      : const ['一', '二', '三', '四', '五', '六', '日'];

  // 开始使用（首次启动弹的那份）
  //
  // 从前首启直接弹「使用帮助」，而那份是九个条目、一千多字的**说明书** ——
  // 新用户第一眼需要的是「现在该干什么」，不是「这套软件一共有什么」。
  // 完整说明一条不删，留在「我的 → 使用帮助」里，这里只讲最要紧的三件。
  static String get gettingStarted => t('开始使用', 'Getting started');
  static String get gettingStartedLead => t('三件事先做对，其余的用着用着就懂了',
      'Three things to get right first — the rest you will pick up as you go');
  static String get gettingStartedSchedTitle => t('先把班排上', 'Set up your schedule');
  static String get gettingStartedSchedBody => t(
      '「我的 → 排班管理 → 新增排班」。里面没有和你一模一样的？选最接近的那个，建好之后时间、几天一轮、几个班组都能改。',
      'Me → Schedule management → New schedule. Nothing matches yours exactly? Take the closest one — times, cycle length and crew count are all editable afterwards.');
  static String get gettingStartedPermTitle => t('把权限开齐', 'Turn on the permissions');
  static String get gettingStartedPermBody => t(
      '「我的 → 权限」里逐项打开。小米手机还要单独开「后台弹出界面」和「锁屏显示」，不然闹钟到点只响、不弹响铃界面。',
      'Enable them all under Me → Permissions. On Xiaomi phones also turn on "Open new windows while running in the background" and "Show on Lock screen" — otherwise the alarm only rings and never pops up.');
  static String get gettingStartedOverrideTitle => t('临时请假或换班', 'A day off, or a swap');
  static String get gettingStartedOverrideBody => t(
      '日历上点那天的信息卡，或者长按格子拖选一段 —— 只改这几天，不动整套排班。',
      'Tap that day\'s info card in the calendar, or long-press a cell and drag to pick a range — it changes just those days and leaves the rotation alone.');
  static String get gettingStartedMore => t('完整说明在「我的 → 使用帮助」，随时能看',
      'The full guide lives under Me → Usage guide, whenever you need it');

  // 使用帮助 · 第一级（整页：简介 + 十一条功能简介 + 进第二层的入口）
  //
  // **简介只讲「这是什么、由哪几块组成」**，不是目录 —— 目录是下面那十一条的事。
  static String get helpIntro => t(
      '倒班助手Pro 是一个纯离线的排班助手：班表设一次，它替你算好每天什么班、什么时候响闹钟，还能放到手机桌面上随时看。底部四个页面各管一件事——日历看班、闹钟管响铃、待办记事情、我的做设置。',
      'Shift Assistant Pro is an offline scheduling helper. Set your shift pattern once and it works out every day for you, rings when it should, and keeps a card on your home screen. The four tabs each do one job — Calendar for shifts, Alarm for ringing, Todo for notes, Me for settings.');

  /// 第一级那颗进第二层的入口。
  ///
  /// 标题写「遇到问题？」而不是「点我」；副标题说清**里面是什么**（两组各是什么），
  /// 因为用户点之前得先知道自己那件事归哪边。
  static String get faqEntryTitle => t('遇到问题？', 'Stuck?');
  static String get faqEntrySubtitle => t(
      '「我想办一件事」与「它不对劲」——进来找怎么解决',
      'Things you want to do, and things that look wrong — find the answer here');

  // 使用帮助 · 第二层（「遇到问题怎么解决」）的页标题。
  static String get faqTitle => t('遇到问题怎么解决', 'How to get things done');

  // 使用帮助（图标化条目）
  //
  // 每条正文是一**串短句**而不是一整段：这份说明出现在「我的 → 使用帮助」，
  // 首启那份精简版看完之后想细看的人才会进来，但仍旧要能扫读 ——
  // 四五行、括号套括号的一整段是读不进去的。主句在前，细节拆成独立条目。
  static String get guideCalTitle => t('日历', 'Calendar');
  static List<String> get guideCalDesc => [
        t('每天显示日期、班次、农历、星期；点某天看当天详情',
            'Each day shows date, shift, lunar date and weekday; tap a day for details'),
        t('法定节假日整段标红，调休上班日带「班」标记',
            'Statutory holidays are marked red, makeup workdays are tagged "W"'),
        t('顶栏那颗饼图按钮点开是统计（月 / 年视图的工时与出勤），左右箭头换月份',
            'The pie-chart button in the toolbar opens Statistics (hours worked and attendance, by month or year); the arrows change month'),
        t('要单独改某几天的班（请假、跟同事换班）：点底栏信息卡上那行班次，或长按格子拖选一段',
            'To change just a few days (a day off, or swapping with a colleague): tap the shift row on the info card, or long-press a cell and drag to pick a range'),
        t('改过的那天有小圆点、信息卡写「已调班」，在「调整班次」面板里可一键「恢复轮转」（只恢复班次，当天备注保留）',
            'An overridden day carries a small dot and reads "Shift changed", and the Adjust shift sheet offers a one-tap "Restore rotation" (it only restores the shift and keeps the day\'s note)'),
        t('写了备注的那天，格子左上角有个深蓝点；备注全文在选中那天的信息卡里',
            'A day with a note shows a small blue dot in its top-left corner; select that day to read the full note on the info card'),
      ];
  static String get guideSchedTitle => t('排班管理', 'Schedule management');
  static List<String> get guideSchedDesc => [
        t('「我的 → 排班管理」分两节：「排班时段」管哪几天用哪套班表，「排班表」管新建 / 编辑 / 删除多套排班',
            'Me → Schedule management has two sections: "Schedule timeline" decides which schedule covers which dates, and "Schedules" creates / edits / deletes them'),
        t('新建时先挑一个最像的倒班方式，进去再改时间和轮法',
            'When creating one, pick the closest pattern first and tweak the times and rotation inside'),
        t('没有完全一样的，就选最接近的那个改，或选「我自己排」',
            'Nothing matches exactly? Edit the closest one, or choose "Build my own"'),
        t('班次时间、几天一轮、各班组周期起始日都能改；各组起始日与几天一轮对不上会提示「撞班」，可一键均分',
            'Shift times, cycle length and each team\'s cycle start date are all editable; if start dates stop matching the cycle length the app flags it and can spread them evenly in one tap'),
        t('班次卡上的色点能改颜色：16 颗现成色，也可以自己调（色相条 / 方盘 / 十六进制）',
            'The colour dot on a shift card opens the palette: 16 ready-made colours, or mix your own (hue bar / square / hex)'),
        t('不是固定循环的（比如每个月都不一样），可以切到「按月」，每月 1 号重新开始排',
            'For patterns that are not a fixed cycle — a different rota each month, say — switch to "By month" and set each month up from the 1st'),
        t('调好之后「存为模板」，下次新建时直接选',
            'Once it looks right, "Save as template" and pick it next time you create one'),
        t('要换哪套上场：在「排班时段」加一段，或改「其余时间」那一行；想只跟着法定节假日休班，开「跟随法定节假日（无班次）」',
            'To put another schedule in force, add a period under "Schedule timeline" or edit the "Other dates" row; turn on "Follow legal holidays (no shifts)" for a blank schedule that rests on legal holidays'),
        t('附加排班（支持者专属）：在「我的 → 支持者 → 支持者功能」打开开关后，这里会多出「附加排班」，最多 3 个，可设显示名称、显示颜色、生效日期范围与启用开关；同一天主排班与附加排班的班次都会显示并各自提醒',
            'Additional schedules (supporter feature): turn on the switch in Me → Supporter → Supporter features and this page gains "Additional schedules" — up to 3 alongside your main schedule, each with a display name, colour, active date range and enable switch; every shift on a day shows and rings'),
      ];
  static String get guideAlarmTitle => t('闹钟', 'Alarms');
  static List<String> get guideAlarmDesc => [
        t('白班、夜班到点自动响铃，时间在排班编辑器里改',
            'Day and night shifts ring automatically; the times are set in the schedule editor'),
        t('一个班次最多挂 10 条闹钟，每条可以起名字（「起床」「午休」）',
            'Each shift can carry up to 10 alarms, each with an optional name ("Wake up", "Nap")'),
        t('闹钟页列出未来 30 天，每天能单独关',
            'The alarm page lists the next 30 days, each with its own toggle'),
        t('也能加自定义闹钟：一次性 / 每天 / 每周 / 按班次（含休班），还能起标题',
            'Add custom alarms too: once / daily / weekly / by shift (rest shifts included), with an optional title'),
        t('响铃落在前一天、当天还是次日，是按上班时间算出来的，班次列表里会标出来',
            'Whether an alarm lands the day before, the same day or the next day is worked out from the shift times, and the list marks which'),
        t('每条班次闹钟还能选「固定 / 上班 / 下班」：固定照旧按设定钟点，上班或下班则跟随当天班次的实际上班 / 下班时刻',
            'Each shift alarm can also anchor to Fixed, Start or End: Fixed keeps the set clock time, while Start or End follows that day\'s actual shift start or end time'),
        t('铃声可用内置、系统铃声、从手机里自选，或选「仅震动」只震不响',
            'Pick a built-in, system or your own ringtone — or "Vibrate only" to ring silently'),
        t('「我的 → 闹钟 → 渐响」打开后，响铃音量会在 20 秒内从无声升到设定音量',
            'Turn on Me → Alarm → Fade in to rise from silence to your set volume over 20 seconds'),
      ];
  static String get guideTodoTitle => t('待办', 'Todo');
  static List<String> get guideTodoDesc => [
        t('记交班、开会这类事件，可设时间与提醒档位（准时，或提前一段时间）',
            'Log handover or meeting events with a time and a reminder (on time, or some time ahead)'),
        t('到点弹通知；给某条开「联动闹钟」会像班次闹钟一样全屏响铃',
            'A notification appears at that moment; a todo can also ring as a full-screen alarm like a shift does'),
        t('完成后勾一下（变暗 + 删除线）', 'Tick an item when done (dims + strikethrough)'),
        t('可以设成每天 / 每周几 / 每月哪几天 / 按班次自动出现，不用每次手填',
            'A todo can repeat daily, on chosen weekdays, on several days of the month, or on chosen shifts, so you do not type it in again'),
        t('做完的会收进列表底部「已完成 N 条」里，主列表只留没做的',
            'Completed items drop into a "completed" section at the bottom, leaving only the open ones in the list'),
        t('选中的那天有待办时，日历底栏信息卡会显示「N 项待办」',
            'When the selected day has todos, the calendar\'s info card shows "N todos"'),
      ];
  static String get guideStatsTitle => t('统计', 'Statistics');
  static List<String> get guideStatsDesc => [
        t('日历右上角的按钮打开统计页：月 / 年两种视图，实际在岗、正常工时、上班与休息天数一眼看全',
            'The button at the top right of the calendar opens Statistics: month and year views show hours actually worked, regular hours and work / rest days at a glance'),
        t('往下还有请假、加班、法定节假日上班、夜班天数与最长连班 / 连休；请假与加班在「调整班次」里记，整天请假会自动取消那天的班次闹钟',
            'Below that: leave, overtime, holiday work, night shifts and the longest work / rest streak. Leave and overtime are recorded under "Adjust shift"; a full-day leave also cancels that day\'s shift alarm'),
        t('右上角「导出」把出勤表存成 CSV，Excel 直接打开；跨午夜的班次会标「次日」',
            'Export at the top right writes the attendance table to CSV for Excel; shifts that cross midnight are marked " (+1d)"'),
      ];
  static String get guideBackupTitle => t('数据备份', 'Data backup');
  static List<String> get guideBackupDesc => [
        t('「我的 → 数据备份」把排班、待办、模板、闹钟、外观设置与自选铃声导出成一个 .dshbackup 文件',
            'Me → Data backup exports schedules, todos, templates, alarms, appearance settings and your ringtone into one .dshbackup file'),
        t('重装、换机或误清空后，选这个文件导入就能恢复；导入会覆盖当前数据并重启一次 App',
            'After a reinstall, a new phone or an accidental reset, import that file to restore it; importing replaces current data and restarts the app once'),
        t('导入后闹钟会按恢复的排班重新排；备份文件建议放到网盘或电脑',
            'Alarms are re-scheduled from the restored data; keep the backup file in a cloud drive or on your computer'),
      ];
  static String get guideAppearanceTitle => t('外观', 'Appearance');
  static List<String> get guideAppearanceDesc => [
        t('「我的 → 外观」可切跟随系统 / 浅色 / 深色，选 5 种主色调；进「外观设置」可切中英文、调字号、开关液态玻璃与触觉反馈',
            'Me → Appearance switches follow system / light / dark and picks one of 5 accent colours; Appearance settings holds language, text size, liquid glass and haptic feedback'),
        t('「液态玻璃」给玻璃边缘加光、滑块与开关按下时鼓起成透镜；关掉更省电',
            '"Liquid glass" lights up the glass rim, and the slider and switch swell into a lens while you press them — turn it off to save battery'),
        t('「触觉反馈」控制开关、选中、拖选与改班时的轻微震动，默认开',
            'Haptic feedback (a light buzz when you flip a switch, pick an option, drag-select or apply a day change) is on by default and lives here too'),
        t('「字体大小」四档，在系统字号基础上再按 App 档位放大或缩小，最终不超过系统字号的 1.5 倍',
            '"Text size" has four steps that scale on top of the system font size, capped at 1.5× the system size'),
        t('解锁支持者后，「外观设置」里还有「圣诞外观」入口（1 月 6 日后会提示圣诞季已过，不会替您自动关闭）',
            'After unlocking Supporter, Appearance settings also offers the Christmas look (after January 6 it notes Christmas is over, but never turns it off for you)'),
      ];
  static String get guideLayoutTitle =>
      t('横屏 · 宽屏 · 小窗', 'Landscape · wide screens · small windows');
  static List<String> get guideLayoutDesc => [
        t('手机横屏、平板与车机上日历改成左右分栏：左边日期网格，右边当天信息',
            'On phone landscape and wide screens (tablets, car head units) the calendar becomes two panes — month grid on the left, day details on the right'),
        t('正文限宽居中，不再横向拉满', 'Content is centred with a maximum width instead of stretching across'),
        t('小米小窗 / 分屏下各页同样可用',
            'Every page also works in a Xiaomi floating window or split screen'),
        t('手机横屏时闹钟页也分成左右两栏：左边班次闹钟、右边自定义闹钟；「新建闹钟」在标题行右上角',
            'In phone landscape the alarm page also splits into two columns — shift alarms on the left, custom alarms on the right — with New alarm at the top right'),
        t('只有又窄又矮的小窗（如 200×400）日历才只显示今日信息卡 —— 那个尺寸下网格看不清；卡片上仍带「已调班」标记',
            'Only a window that is both narrow and short (200×400, say) shows just today\'s info card — the grid is unreadable at that size — and the card still carries the "Shift changed" marker'),
      ];
  static String get guideWidgetTitle => t('桌面小组件', 'Home-screen widgets');
  static List<String> get guideWidgetDesc => [
        t('三张固定尺寸的卡：本周（4×1，一周七天班次速览）、今日（4×4，底栏信息卡的完整版，底部并入本月工时 / 发薪 / 预计工资）、整月（4×5，42 格月历，标题行两边的箭头能翻前后各三个月，中间还有「今天」按钮与点月份回本月）',
            'Three fixed-size cards: This week (4×1, a week of shifts at a glance), Today (4×4 — the full version of the info card at the bottom of the app, with hours this month / payday / estimated pay merged into its bottom block) and Month (4×5, a 42-cell calendar whose title arrows step three months either way, with a Today button and tap-the-title-to-return in the header)'),
        t('附加排班只显示主班次，其余用「另 N 班」提示（周条还有一枚小圆点）；字号随卡片尺寸与系统字号在受控范围内自适应',
            'Additional schedules: only the main shift is shown, with a "+N shifts" hint for the rest (and a small dot on the week strip). Type scales with the card size and system font size within controlled limits'),
        t('在选择器里，三张卡用短名（本周 / 今日 / 整月）与简短描述，并带彩色无字矢量示意图',
            'In the widget picker the three cards use short names (This week / Today / Month), short descriptions and colourful text-free vector previews'),
        t('放上去之后不能拉伸', 'They cannot be resized once placed'),
        t('装完新版先打开一次 App —— 卡片上的班次是上次打开 App 时算好的，不打开就还是旧样子',
            'Open the app once after an update — the shifts on the card were worked out the last time the app ran, so until then they are the old ones'),
        t('在 App 里改了排班，桌面立刻跟着变；点某一天直接跳到那天的日历',
            'They follow any schedule change you make in the app, and tapping a day jumps to that date in the calendar'),
        t('小米 / HyperOS 要长按桌面空白处 → 添加小部件，进「支持小部件的应用 → 安卓小部件」才找得到',
            'On Xiaomi / HyperOS they live under "Apps that support widgets → Android widgets" (long-press an empty spot on the home screen → Add widgets)'),
      ];
  static String get guidePermTitle => t('权限', 'Permissions');
  static List<String> get guidePermDesc => [
        t('首次使用务必到「我的 → 权限」逐项开齐：通知、闹钟和提醒（精确闹钟）、显示悬浮窗、全屏通知、自启动、电池优化',
            'On first use, enable all under Me → Permissions: notifications, alarms & reminders (exact alarm), display over other apps, full-screen notifications, auto-start and battery optimization'),
        t('小米机型还要在系统的「应用 → 权限 → 其他权限」里开「后台弹出界面」和「锁屏显示」',
            'On Xiaomi devices also turn on "Open new windows while running in the background" and "Show on Lock screen" under the system app permissions'),
        t('这两项不开，闹钟到点只会响、不会弹出响铃界面',
            'Without those two the alarm only rings and never pops up its screen'),
        t('「自启动」不开，重启手机后闹钟要等下次打开 App 才恢复',
            'Without auto-start, alarms return only after the next app launch following a reboot'),
      ];
  static String get guideUpdateTitle => t('更新', 'Update');
  static List<String> get guideUpdateDesc => [
        t('「我的 → 检查更新」查看最新正式版 / 测试版',
            'Me → Check for updates shows the latest stable / beta builds'),
        t('国内可直连官网下载；官网连不上时依次回退仓库清单与 GitHub',
            'Downloads work directly from the official site in mainland China, falling back to the repository manifest and then GitHub'),
        t('应用内下载并自动拉起安装', 'Download and install in-app'),
      ];

  // 响铃界面
  static String get snooze => t('再睡一会', 'Snooze');
  static String get swipeUpToDismiss => t('上滑关闭', 'Swipe up to dismiss');

  /// 「再睡一会」的档位（分钟）。默认 5 = 这一项出现之前写死的那个值，
  /// 所以升级上来的人行为一个字节不变。
  ///
  /// 档位是**封闭列表**而不是 1–60 的连续值：设成 1 分钟那种极端值要一次点到，
  /// 而 30 分钟之后再长的「贪睡」其实是「今天先不上了」，那件事该去关闹钟。
  static const int snoozeDefaultMinutes = 5;
  static const List<int> snoozeOptions = [1, 5, 10, 15, 20, 30];
  static String snoozeOptionLabel(int minutes) =>
      isEn ? '$minutes min' : '$minutes 分钟';

  /// 响铃界面那颗按钮：「再睡一会 · 10 分钟」。**时长要写在按钮上** —— 设成
  /// 30 分钟而按钮纹丝不动的话，用户没法确认自己那一下改到底生效没有。
  static String snoozeWithDuration(int minutes) =>
      '$snooze · ${snoozeOptionLabel(minutes)}';

  // 外观设置
  static String get liquidGlass => t('液态玻璃', 'Liquid glass');
  /// 「我的 → 外观 → 液态玻璃」那一行的副标题。
  ///
  /// ⚠️ **它必须说的只有底栏**（v0.10.3 定的范围；v0.10.9 / v0.10.15 起其实已经
  /// 铺到分段器、开关与日历上那枚选中的块）：这一句仍然只点**最先做、也最好认**的
  /// 那处。上一版写的是「玻璃边缘带光、按下时鼓起成透镜」—— 那是全局描述，在
  /// v0.10.3 那个范围下是**假的**（卡片、顶部胶囊上都没有那圈光），所以收成了这一句。
  /// ⚠️ **长度是量的**：420dp 下这一行只放得下约 21 个汉字，多一个字就折行、
  /// 把「我的」页整体推下去一行（改文案时工装那 27 张差异屏里有 7 张就是它）。
  /// 要把那几处也写进去，先按这条量一遍宽度再动。
  static String get liquidGlassHint => t(
      '按住底栏滑块提起成透镜；关掉是磨砂玻璃',
      'Hold the tab pill to lift it into a lens; off is frosted glass');

  /// 低内存机器上那一行改说这句（开关同时置灰）。
  static String get liquidGlassUnsupportedHint => t(
      '这台设备内存较小，始终使用磨砂玻璃',
      'Low-memory device — frosted glass is always used');
  static String get hapticFeedback => t('触觉反馈', 'Haptic feedback');
  static String get hapticFeedbackHint => t(
      '开关翻转、选中、拖选与改班时轻微震动（普通点击不震）',
      'A light buzz when a switch flips, a selection changes, or you drag-select '
          'and apply a day change (plain taps stay still)');

  // 日期格式
  // 英文下月份要带出来：`yyyy M` 会渲染成「2026 9」，读不出是哪个月。
  // 用缩写月（Sep 2026）而不是全称，跟中文「2026年9月」的紧凑度对齐，
  // 顶部那颗胶囊才放得下。
  static String yearMonth(DateTime d) => isEn
      ? _df('MMM yyyy', 'en').format(d)
      : _df('yyyy年M月', 'zh').format(d);
  static String monthDay(DateTime d) => isEn
      ? _df('MMM d', 'en').format(d)
      : _df('M月d日', 'zh').format(d);
  static String monthShort(int month) {
    final d = DateTime(2000, month, 1);
    return isEn ? _df('MMM', 'en').format(d) : _df('M月', 'zh').format(d);
  }
  static String monthDayWeekday(DateTime d) => isEn
      ? _df('EEE, MMM d', 'en').format(d)
      : _df('M月d日 EEEE', 'zh').format(d);
  // 英文按 'Sep 9, 2026' 的顺序；`yyyy MMM d` 会串成「2026 Sep 9」，不像英文。
  static String yearMonthDay(DateTime d) => isEn
      ? _df('MMM d, yyyy', 'en').format(d)
      : _df('yyyy年 M月 d日', 'zh').format(d);

  // 桌面小组件。只有「今天/明天/后天」与空表提示是本轮新文案 ——
  // 时间串复用既有的 [timeRange]，日期串复用 [monthDay]，周几复用 [weekday]，
  // 一个都不新造（`timeRange` 的注释写明了中英语序不同、整串必须过 `t()`）。
  static String get widgetToday => t('今天', 'Today');
  static String get widgetTomorrow => t('明天', 'Tomorrow');
  static String get widgetDayAfter => t('后天', 'Day after');
  static String get widgetEmptyHint =>
      t('还没有排班，点一下去设置', 'No schedule yet — tap to set up');
  static String get widgetEmptyTitle => t('还没有排班', 'No schedule yet');

  /// 今日卡里「本月班次」统计行的前缀。与工作块里的「本月工时」区分语义；
  /// App 日历信息卡仍用 [monthTally]（「本月」/「This month」），两者不改同一处。
  static String get widgetMonthTally => t('本月班次', 'Shifts this month');

  // ── 桌面小组件 · 无障碍语义模板（批次 5，API 通过 setContentDescription） ──
  // Kotlin 侧不许有用户可见字面量；模板里的 `{date}` / `{shift}` / `{weekday}` /
  // `{title}` 由原生从快照已有字段填充。旧快照没有 `a11y` 对象时原生退回
  // 「日期 + 班次」的最简拼串（仍不是中文）。
  static String get widgetA11yOpenApp => t('打开倒班助手', 'Open Shift Assistant');
  static String get widgetA11yWeekRoot =>
      t('本周班次，点按打开倒班助手', 'This week\'s shifts. Tap to open Shift Assistant');
  static String get widgetA11yWeekCol => t('{weekday} {date} {shift}',
      '{weekday} {date} {shift}');
  static String get widgetA11yTodayCard => t(
      '今日卡：{date} {shift}，点按打开倒班助手',
      'Today card: {date} {shift}. Tap to open Shift Assistant');
  static String get widgetA11yMonthRoot =>
      t('整月排班，点按打开倒班助手', 'Month calendar. Tap to open Shift Assistant');
  static String get widgetA11yMonthCell => t('{date} {shift}，点按打开日历',
      '{date} {shift}. Tap to open calendar');
  static String get widgetA11yMonthPrev => t('上个月', 'Previous month');
  static String get widgetA11yMonthNext => t('下个月', 'Next month');
  static String get widgetA11yMonthToday => t('回到本月', 'Back to this month');
  static String get widgetA11yMonthTitle => t('{title}，点按回到本月',
      '{title}. Tap to return to this month');

  /// 桌面小组件推送失败、重试用尽之后弹一次（每个进程一次）。
  ///
  /// 措辞刻意不写「推送失败」：用户不关心是哪一层出的问题，只关心「桌面那张卡
  /// 还是旧的」。也不写「请重试」—— 下一次改排班或回前台会自动再推。
  static String get widgetSyncFailed =>
      t('桌面小组件没同步上，下次打开会自动再试', 'Widget out of sync — it will retry next time');

  // ── 桌面小组件 · 工资 / 工时卡（v0.15.14）──────────────────────────────────
  // Kotlin 侧不许有用户可见的字面量，所以这张卡的每一句文案（含工时单位与发薪日
  // 模板）都由快照下发。`widgetWorkPaydayFormat` 里的 `%d` 由原生 String.format 填。
  static String get widgetWorkToStart => t('距上班', 'Until start');
  static String get widgetWorkToEnd => t('距下班', 'Until off');
  static String get widgetWorkDone => t('已下班', 'Off work');
  static String get widgetWorkRest => t('今日休息', 'Rest day');
  static String get widgetWorkNoShift => t('今日无排班', 'No shift today');
  static String get widgetWorkHoursLabel => t('本月工时', 'Hours this month');
  static String get widgetWorkHourUnit => t('小时', 'h');
  static String get widgetWorkMinuteUnit => t('分', 'm');

  /// 小时与分钟之间的分隔：中文连写（「8小时30分」），英文空格（「8h 30m」）——
  /// 与 [durationText] 同一口径，原生按它拼「本月工时」。
  static String get widgetWorkUnitSep => t('', ' ');
  static String get widgetWorkPaydayToday => t('今天发薪', 'Payday today');
  static String get widgetWorkPaydayFormat =>
      t('距发薪 %d 天', '%d day(s) to payday');

  /// 主班次之外还有几条生效轨（附加排班 / 手动临时班次）的提示。
  /// 桌面周条与今日卡只展示主班次，其余用一个「另 N 班 / +N shift(s)」小标代替。
  /// 英文按 n 走单复数：1 → `+1 shift`，其余 `+N shifts`。
  static String widgetExtraShifts(int n) =>
      t('另 $n 班', n == 1 ? '+1 shift' : '+$n shifts');

  /// 今日卡底部工作 / 工资块上的「预计工资」整行（金额经 `formatYuan` 格式化）。
  static String widgetSalaryEstimate(int cents) => t(
      '预计工资 ${formatYuan(cents)}', 'Est. pay ${formatYuan(cents)}');

  // ── 工资计算（v0.15.4，支持者功能）────────────────────────────────────────
  //
  // 工资页的明细行、公式说明与提示。口诀：金额一律经 `formatYuan` 格式化后再
  // 传进来（带 ¥ 与千分位），时长经 `durationText` / `salaryDurationHours` ——
  // 这里不再各自拼数字格式。
  static String get salaryTitle => t('工资计算', 'Pay calculator');
  // 桌面小组件设置（v0.15.14）：每月发薪日 + 是否在桌面显示预计工资（默认关）。
  static String get salaryPaydayLabel => t('每月发薪日', 'Monthly payday');
  static String get salaryPaydayHint => t(
      '填 1–31，留空不显示发薪日倒计时；当月没有这一天时按月末算',
      '1–31; leave empty to hide the payday countdown. Months without that day use the last day.');
  static String get salaryWidgetGroup => t('桌面小组件', 'Home-screen widget');
  static String get salaryWidgetShowAmount =>
      t('在桌面小组件显示预计工资', 'Show estimated pay on the widget');
  static String get salaryWidgetShowAmountHint => t(
      '默认只显示发薪日倒计时；打开后卡片显示本月预计应发',
      'Off by default: the widget shows only the payday countdown. Turn on to show this month\'s estimated gross pay.');
  static String get salaryEntryTitle => t('本月预计工资', 'This month\'s pay');
  static String get salaryEntryHint => t('按排班、请假加班与节假日自动估算', 'Estimated from your schedule, leave, overtime and holidays');
  static String get salarySupporterTitle => t('工资计算', 'Pay calculator');
  static String get salarySupporterHintOn => t(
      '已打开，可在「统计」页顶部或「支持者」页进入。',
      'On — open it from the top of Statistics or from this page.');
  static String get salarySupporterHintOff => t(
      '打开后按排班、请假加班与节假日自动估算工资，支持月薪 / 时薪 / 日薪 / 计件四种计薪方式，口径可调，可导出明细。',
      'Turn on to estimate pay from your schedule, leave, overtime and holidays — monthly, hourly, daily or piecework, with adjustable rules and CSV export.');
  static String get salaryOpen => t('打开工资计算', 'Open pay calculator');
  static String get salaryLineOvertimeComprehensive =>
      t('综合工时加班', 'Overtime (comprehensive)');
  static String get salaryLineOvertimeWorkday => t('工作日加班', 'Weekday overtime');
  static String get salaryLineOvertimeRest => t('休息日加班', 'Rest-day overtime');
  static String get salaryLineOvertimeHoliday =>
      t('法定节假日加班', 'Holiday overtime');
  static String salaryOvertimeDetail(int mins, String hourly, int pct) => t(
      '${durationText(mins)} × $hourly × $pct%',
      '${durationText(mins)} × $hourly × $pct%');
  static String get salaryLineNightAllowance => t('夜班津贴', 'Night allowance');
  static String salaryNightDetailHour(String duration, String rate) =>
      t('$duration × $rate/小时', '$duration × $rate/h');
  static String salaryNightDetailShift(int shifts, String rate) =>
      t('$shifts 班 × $rate/班', '$shifts shift(s) × $rate');
  static String get salaryLineOtherAllowance => t('其他月度补贴', 'Other allowance');
  static String get salaryLineOtherAdd => t('其他加项', 'Other additions');
  static String get salaryLineLeaveDeduct => t('请假扣款', 'Leave deduction');
  /// 工资明细「请假扣款」行的说明：年假按天（「年假 N 天」），其他假别仍按
  /// 分钟；同月既有年假又有其他假时两段并列。 [annualDays] = 0 走旧口径。
  /// [annualMinutes] = 年假在扣款合计里实际占的分钟（封顶后的班次时长，
  /// 8h 班 1 天年假只占 480 而不是 1440）；不传时退回 `annualDays × 1440`。
  static String salaryLeaveDetail(int leaveMinutes,
      {int annualDays = 0, int? annualMinutes}) {
    if (annualDays > 0) {
      final annual = isEn
          ? 'Annual leave ${annualLeaveDaysText(annualDays)}'
          : '年假 ${annualLeaveDaysText(annualDays)}';
      final annualPart = annualMinutes ?? annualDays * kMinutesPerAnnualLeaveDay;
      final rest = leaveMinutes - annualPart;
      if (rest <= 0) return annual;
      return isEn
          ? '$annual · Leave ${durationText(rest)}'
          : '$annual · 请假 ${durationText(rest)}';
    }
    return t('请假 ${durationText(leaveMinutes)}',
        'Leave ${durationText(leaveMinutes)}');
  }
  static String get salaryLineCompOffset => t('调休抵扣', 'Time off in lieu');
  static String salaryCompDetail(int mins) =>
      t('抵掉加班 ${durationText(mins)}', 'Offset ${durationText(mins)} of overtime');
  static String salaryWarnCompUncovered(int mins) => t(
      '调休还有 ${durationText(mins)} 没抵完（法定节假日加班不能用调休抵）',
      '${durationText(mins)} of time off in lieu is left uncovered (holiday overtime cannot be offset)');
  static String get salaryHoursWork => t('工作时间', 'Hours worked');
  static String salaryDurationHours(int mins) =>
      '${(mins / 60).toStringAsFixed(1)} h';
  static String get salaryFactsNight => t('夜班', 'Night shifts');
  static String get salaryFactsStatutory => t('法定节假日上班', 'Holidays worked');
  static String get salaryFactsWorkDays => t('出勤天数', 'Days worked');
  static String salaryDays(int n) => isEn ? '$n day(s)' : '$n天';
  static String get salaryLineHourlyPay => t('工时工资', 'Hourly pay');
  static String salaryHourlyDetail(String duration, String rate) =>
      t('$duration × $rate/小时', '$duration × $rate/h');
  static String get salaryLineDailyPay => t('日薪合计', 'Daily pay total');
  static String salaryDailyDetail(int days, String rate) =>
      t('$days 天 × $rate/天', '$days day(s) × $rate');
  static String salaryDailyHolidayDetail(int days, String rate, int pct) => t(
      '$days 天 × $rate × （$pct% − 100%）',
      '$days day(s) × $rate × ($pct% − 100%)');
  static String get salaryLineSocial => t('社保（个人）', 'Social insurance');
  static String get salaryLineHousingFund => t('公积金（个人）', 'Housing fund');
  static String salarySocialDetail(int baseCents) =>
      t('缴费基数 ${formatYuan(baseCents)}', 'Base ${formatYuan(baseCents)}');
  static String get salaryLineTax => t('个人所得税', 'Income tax');
  static String salaryTaxDetail(int taxableCents) => t(
      '累计应纳税所得额 ${formatYuan(taxableCents)}',
      'Cumulative taxable ${formatYuan(taxableCents)}');
  static String salaryTaxDetailLabor(int taxableCents) => t(
      '按劳务报酬预扣（应纳税所得额 ${formatYuan(taxableCents)}）',
      'Labor remuneration withholding (taxable ${formatYuan(taxableCents)})');
  static String get salaryLineOtherDeduct => t('其他扣项', 'Other deductions');
  static String salaryPieceDetail(int count, String amount) =>
      t('$count 件 · 合计 $amount', '$count pcs · total $amount');
  static String get salaryWarnNoHours =>
      t('这段时间没有工时记录', 'No hours recorded in this period');
  static String get salaryWarnNoPieces =>
      t('这段时间还没有计件记录', 'No piecework entries in this period');
  static String get salaryWarnNoDays =>
      t('这段时间没有出勤记录', 'No attendance in this period');
  static String get salaryWarnNoBasic =>
      t('还没填基本工资，先到设置里填上', 'Basic salary is not set yet — fill it in Settings');
  static String get salaryWarnNoHourly =>
      t('还没填时薪，先到设置里填上', 'Hourly rate is not set yet — fill it in Settings');
  static String get salaryWarnNoDaily =>
      t('还没填日薪，先到设置里填上', 'Daily rate is not set yet — fill it in Settings');
  static String salaryWarnMissingTime(int n) => t(
      '$n 天班次没设时间，按 0 工时算', '$n shift(s) have no times set and count as 0 h');

  // ── 工资 CSV 导出的列名与标签 ─────────────────────────────────────────────
  static String get salaryCsvItem => t('项目', 'Item');
  static String get salaryCsvAmount => t('金额（元）', 'Amount (CNY)');
  static String get salaryCsvNote => t('说明', 'Note');
  static String get salaryCsvName => t('姓名', 'Name');
  static String get salaryCsvPeriod => t('期间', 'Period');
  static String get salaryCsvGross => t('应发合计', 'Gross');
  static String get salaryCsvNet => t('预计到手', 'Estimated net');
  static String get salaryCsvDate => t('日期', 'Date');
  static String get salaryCsvKind => t('类型', 'Type');
  static String get salaryCsvQuantity => t('数量', 'Quantity');
  static String get salaryCsvUnitPrice => t('单价', 'Unit price');
  static String get salaryCsvPieceUnit => t('件', 'pcs');
  static String get salaryCsvWorkday => t('工作日', 'Workday');
  static String get salaryCsvRestday => t('休息日', 'Rest day');
  static String get salaryCsvHoliday => t('法定节假日', 'Statutory holiday');
  static String get salaryCsvHourUnit => t('小时', 'h');
  static String get salaryCsvDayUnit => t('天', 'day');

  // ── 工资页（v0.15.4）──────────────────────────────────────────────────────
  static String get salaryGrossTotal => t('应发合计', 'Gross');
  static String get salaryNetLabel => t('预计到手', 'Estimated net');
  static String get salaryBreakdown => t('工资明细', 'Breakdown');
  static String get salaryHoursOverview => t('工时概览', 'Hours');
  static String get salaryMethodTitle => t('计算口径', 'How it is calculated');
  static String get salarySettingsTitle => t('工资设置', 'Pay settings');
  static String get salaryExportTitle => t('导出 CSV', 'Export CSV');
  static String get salaryExportEmpty =>
      t('这段时间还没有可导出的明细', 'Nothing to export in this period');
  static String get salaryNoConfigTitle =>
      t('先填一下您的工资信息', 'Set up your pay first');
  static String get salaryNoConfigBody => t(
      '月薪、时薪、日薪、计件都支持；填一次，之后按排班、请假加班与节假日自动估算。',
      'Monthly, hourly, daily and piecework pay are all supported. Fill it in once and it estimates from your schedule, leave, overtime and holidays.');
  static String get salaryNoConfigAction =>
      t('打开工资设置', 'Open pay settings');
  static String get salaryForPeriod => t('按时段查看', 'View by period');
  static String get salaryEmptyPeriod => t('这段时间没有可计算的数据', 'Nothing to calculate in this period');
  static String get salaryRecords => t('计薪记录', 'Records');
  static String get salaryAddEntry => t('记一笔', 'Add entry');
  static String get salaryAddPiece => t('记一件', 'Add piece');
  static String get salaryAddRecord => t('记一条记录', 'Add record');
  static String get salaryNoRecords => t('这段时间还没有记录', 'No records in this period');
  static String get salaryRecordSaved => t('已记录', 'Saved');
  static String get salaryRecordDeleted => t('已删除', 'Deleted');
  static String get salaryDeleteRecordTitle => t('删除这条记录？', 'Delete this record?');
  static String get salaryDeleteRecordBody =>
      t('删除后不能恢复。', 'This cannot be undone.');
  static String get salaryEditRecord => t('修改记录', 'Edit record');
  static String get salaryProcess => t('工序', 'Process');
  static String get salaryProcessName => t('工序名称', 'Process name');
  static String get salaryProcessPrice =>
      t('单价（元/件）', 'Unit price (CNY/piece)');
  static String get salaryProcessAdd => t('添加工序', 'Add process');
  static String get salaryProcessEdit => t('编辑工序', 'Edit process');
  static String get salaryProcessDeleteTitle => t('删除这个工序？', 'Delete this process?');
  static String get salaryProcessDeleteBody => t(
      '已经记下的件数不受影响（按当时的价格算），之后就不能再选这个工序了。',
      'Existing entries keep their recorded price; the process will no longer be selectable.');
  static String get salaryProcessEmpty =>
      t('还没有工序，先在设置里加一个', 'No processes yet — add one in settings');
  static String salaryCount(int n) => isEn ? '$n pcs' : '$n 件';
  static String get salaryAmountPreview => t('金额', 'Amount');
  static String get salaryNoteOptional => t('备注（可选）', 'Note (optional)');
  static String get salaryDate => t('日期', 'Date');
  static String get salaryDayKindWorkday => t('工作日', 'Workday');
  static String get salaryDayKindRest => t('休息日', 'Rest day');
  static String get salaryDayKindStatutory => t('法定节假日', 'Statutory holiday');
  static String get salaryDayKindOverrideHint => t(
      '只影响这一天：换班、公司特殊安排时手动指定日期性质。',
      'Applies to this day only — override the day type for a swap or a special arrangement.');
  static String get salaryDayKindAuto => t('自动', 'Auto');
  static String get salaryDayKindSaved => t('日期性质已更新', 'Day type updated');
  static String get salaryOverrideSaved => t('日期性质已更新', 'Day type updated');
  static String get salaryHoursStepMinute => t('1 分钟', '1 min');
  static String get salaryHoursStepTen => t('10 分钟', '10 min');
  static String get salaryHoursStepHalfHour => t('半小时', '30 min');
  static String get salaryMinutesLabel => t('时长', 'Duration');
  static String get salaryHoursQuickAdd => t('点一天补记时长', 'Tap a day to add hours');
  static String get salaryUncoveredComp => t(
      '调休只抵扣工作日 / 休息日加班，法定节假日加班不抵扣。',
      'Time off in lieu offsets weekday and rest-day overtime only, never statutory holiday overtime.');
  static String get salaryMethodDisclaimer => t(
      '以上按您填写的口径估算，仅供参考；实际以单位工资条与当地社保、税务规定为准。',
      'Estimated from the rules you entered — for reference only. Your employer\'s payslip and local rules prevail.');
  static String get salaryMethodLines => t(
      '月薪：基本工资 + 固定补贴 + 夜班津贴 + 加班费 + 其他补贴 / 加项 − 请假扣款；社保、公积金、个税、其他扣项从应发里再扣。\n'
          '加班费 = 小时工资 × 加班时长 × 倍率；小时工资 = 加班基数 ÷ 月计薪天数 ÷ 日标准工时（默认 21.75 天、8 小时）。\n'
          '工作日超出日标准工时的部分按工作日倍率；休息日出勤按休息日倍率；法定节假日当天上班另按法定倍率（「合计」口径则只补差额）。\n'
          '调休（请假类型选「调休」）先抵工作日加班、再抵休息日加班，法定节假日不抵。\n'
          '综合工时制：工作日与休息日工时合并，超过月标准工时的部分按工作日倍率，法定节假日单独算。\n'
          '每班扣休息分钟：从每个上班班次的时长里先扣掉。\n'
          '时薪制：工时 × 时薪，工作日超出日标准部分按工作日倍率，休息日 / 法定按对应倍率；没填时薪时按加班基数折算。\n'
          '日薪制：出勤天数 × 日薪，工作日超时与法定节假日补差按加班基数（默认 = 日薪）÷ 日标准工时 折算另算。\n'
          '计件制：Σ 件数 × 工序单价（按录入时的单价快照）。\n'
          '社保公积金：缴费基数（当月应发或手填，夹在上下限内）× 各比例；个税按累计预扣法（5000 元/月减除、专项附加扣除、7 级超额累进）。',
      'Monthly: basic + fixed + night allowance + overtime + other allowances − leave deduction; social insurance, housing fund, tax and other deductions come off gross.\n'
          'Overtime = hourly rate × overtime hours × multiplier; hourly rate = overtime base ÷ paid days per month ÷ standard daily hours (default 21.75 days, 8 h).\n'
          'Weekday hours above the daily standard use the weekday multiplier; rest-day work uses the rest-day multiplier; statutory holidays use the holiday multiplier ("total" mode only adds the difference).\n'
          'Time off in lieu offsets weekday overtime first, then rest-day overtime; never statutory holiday overtime.\n'
          'Comprehensive working hours: weekday and rest-day hours are pooled; hours above the monthly standard use the weekday multiplier; statutory holidays are calculated separately.\n'
          'Break per shift: deducted from each working shift before anything else.\n'
          'Hourly: hours × rate, weekday excess at the weekday multiplier, rest days and holidays at their multipliers; falls back to the overtime base when no rate is set.\n'
          'Daily: days worked × daily rate; weekday overtime and the statutory-holiday top-up use the overtime base (default = daily rate) ÷ standard daily hours.\n'
          'Piecework: Σ quantity × process unit price (snapshot at entry time).\n'
          'Social insurance & housing fund: contribution base (gross or manual, clamped to min/max) × rates; income tax uses cumulative withholding (5,000/month allowance, special deductions, 7 progressive brackets).');

  // ── 工资设置页（v0.15.4）──────────────────────────────────────────────────
  static String get salaryModeTitle => t('计薪方式', 'Pay type');
  static String get salaryModeMonthly => t('月薪', 'Monthly');
  static String get salaryModeHourly => t('时薪', 'Hourly');
  static String get salaryModeDaily => t('日薪', 'Daily');
  static String get salaryModePiece => t('计件', 'Piecework');
  static String get salaryModeHintMonthly =>
      t('按排班、请假加班和节假日自动算', 'From schedule, leave, overtime and holidays');
  static String get salaryModeHintHourly =>
      t('按工时 × 时薪算', 'Hours × hourly rate');
  static String get salaryModeHintDaily =>
      t('按出勤天数 × 日薪算', 'Days worked × daily rate');
  static String get salaryModeHintPiece =>
      t('按工序 × 件数算', 'Processes × pieces');
  static String get salaryNameLabel => t('姓名（可选）', 'Name (optional)');
  static String get salaryNameHint =>
      t('只显示在导出的表头里', 'Shown in the export header');
  static String get salaryUnitHour => t('小时', 'h');
  static String get salaryUnitDay => t('天', 'day');
  static String get salaryUnitMin => t('分钟', 'min');
  static String get salaryGroupIncome => t('工资构成', 'Pay components');
  static String get salaryBasicSalary => t('基本工资', 'Basic salary');
  static String get salaryFixedAllowance =>
      t('固定补贴', 'Fixed allowance');
  static String get salaryOtherAllowance =>
      t('其他月度补贴', 'Other allowance');
  static String get salaryOtherAdd => t('其他加项', 'Other additions');
  static String get salaryOtherDeduct =>
      t('其他扣项', 'Other deductions');
  static String get salaryGroupNight => t('夜班津贴', 'Night allowance');
  static String get salaryNightModeLabel => t('计算方式', 'Method');
  static String get salaryNightPerShift => t('按班', 'Per shift');
  static String get salaryNightPerHour => t('按小时', 'Per hour');
  static String get salaryNightAmountShift =>
      t('每班金额', 'Per shift');
  static String get salaryNightAmountHour =>
      t('每小时金额', 'Per hour');
  static String get salaryGroupOvertime => t('加班', 'Overtime');
  static String get salaryOvertimeBaseLabel => t('加班基数', 'Overtime base');
  static String get salaryOvertimeBaseBasic => t('基本工资', 'Basic salary');
  static String get salaryOvertimeBasePlus => t('基本 + 固定补贴', 'Basic + fixed');
  static String get salaryOvertimeBaseCustom => t('自定义', 'Custom');
  static String get salaryOvertimeBaseCustomLabel =>
      t('自定义基数', 'Custom base');
  // 日薪加班基数（2026-12-30）：默认按日薪（= 旧行为），可自定义元/天。
  static String get salaryDailyOtBaseByDaily => t('按日薪', 'Daily rate');
  static String get salaryDailyOtBaseCustom => t('自定义', 'Custom');
  static String get salaryDailyOtBaseCustomLabel =>
      t('加班基数（元/天）', 'Overtime base (CNY/day)');
  static String get salaryDailyOtBaseHint => t(
      '加班费与法定节假日补差按加班基数算；默认按日薪，另有加班基数时选「自定义」。',
      'Overtime and statutory-holiday top-up use the overtime base; default is the daily rate — pick Custom when the company uses another base.');
  static String get salaryOvertimeRatesLabel => t('加班倍率', 'Multipliers');
  static String get salaryRateWeekday => t('工作日 %', 'Weekday %');
  static String get salaryRateRest => t('休息日 %', 'Rest day %');
  static String get salaryRateHoliday => t('法定 %', 'Holiday %');
  static String get salaryHolidayModeLabel =>
      t('法定节假日倍率口径', 'Statutory holiday multiplier');
  static String get salaryHolidayModeExtra => t('另付（正常工资照发）', 'In addition (normal pay stays)');
  static String get salaryHolidayModeTotal => t('合计（含当天工资）', 'Total (includes the day)');
  static String get salaryHourlyWageHintLabel =>
      t('折算小时工资', 'Hourly rate from base');
  static String salaryHourlyWagePreview(int cents) =>
      t('${formatYuan(cents)}/小时', '${formatYuan(cents)}/h');
  static String get salaryGroupHours => t('工时', 'Working time');
  static String get salaryDailyStandardLabel =>
      t('日标准工时', 'Hours per day');
  static String get salaryMonthPaidDaysLabel =>
      t('月计薪天数', 'Paid days/month');
  static String get salaryMonthlyStandardLabel =>
      t('月标准工时', 'Hours per month');
  static String get salaryComprehensive => t('综合计算工时制', 'Comprehensive working hours');
  static String get salaryComprehensiveHint => t(
      '工作日与休息日工时合并，超过月标准工时的部分按工作日倍率；法定节假日单独算。',
      'Pools weekday and rest-day hours; only hours above the monthly standard get the weekday multiplier; holidays are separate.');
  static String get salaryBreakMinutesLabel =>
      t('每班扣休息', 'Break per shift');
  static String get salaryGroupLeave => t('请假扣款比例', 'Leave deduction %');
  static String get salaryLeaveAnnual => t('年假 %', 'Annual leave %');
  static String get salaryLeavePersonal => t('事假 %', 'Personal leave %');
  static String get salaryLeaveSick => t('病假 %', 'Sick leave %');
  static String get salaryLeaveOther => t('其他假 %', 'Other leave %');
  static String get salaryLeaveCompHint =>
      t('调休抵扣加班，不扣工资（固定）。', 'Time off in lieu offsets overtime instead of pay.');
  static String get salaryGroupSocial => t('社保公积金', 'Social insurance & housing fund');
  static String get salarySocialEnabled => t('扣个人部分', 'Deduct employee share');
  static String get salarySocialBaseLabel => t('缴费基数', 'Contribution base');
  static String get salarySocialBaseGross => t('按当月应发', 'Use monthly gross');
  static String get salarySocialBaseManual => t('手动填写', 'Manual');
  static String get salarySocialBaseManualLabel =>
      t('缴费基数（元）', 'Contribution base (CNY)');
  static String get salaryPensionLabel => t('养老 %', 'Pension %');
  static String get salaryMedicalLabel => t('医疗 %', 'Medical %');
  static String get salaryUnemploymentLabel => t('失业 %', 'Unemployment %');
  static String get salaryHousingFundLabel => t('公积金 %', 'Housing fund %');
  static String get salarySocialMinLabel =>
      t('基数下限（0 不限）', 'Base floor (0=off)');
  static String get salarySocialMaxLabel =>
      t('基数上限（0 不限）', 'Base cap (0=off)');
  static String get salaryGroupTax => t('个人所得税', 'Income tax');
  static String get salaryTaxEnabled => t('估算个税（累计预扣）', 'Estimate tax (cumulative)');
  static String get salaryTaxSpecialLabel =>
      t('专项附加扣除（元/月）', 'Special deductions (CNY)');
  static String get salaryTaxPriorLabel =>
      t('此前已预扣税额（元）', 'Tax withheld YTD (CNY)');
  static String get salaryTaxPriorHint => t(
      '年中开始使用本 App 时填写，用来修正累计预扣。',
      'Fill in if you started using the app mid-year to correct cumulative withholding.');
  static String get salaryGroupHourlyRate => t('时薪', 'Hourly rate');
  static String get salaryHourlyRateLabel => t('时薪（元/小时）', 'Hourly rate (CNY/hour)');
  static String get salaryHourlyRateHint => t(
      '不填则按加班基数 ÷ 月计薪天数 ÷ 日标准工时折算。',
      'Leave empty to derive it from the overtime base.');
  static String get salaryReverseTitle => t('反推时薪', 'Derive hourly rate');
  static String get salaryReverseHint => t(
      '已知已发的加班费，反推时薪：已发 ÷ Σ(加班时长 × 倍率)。',
      'Work back from paid overtime: paid ÷ Σ(hours × multiplier).');
  static String get salaryReverseOvertimePaid =>
      t('已发加班费（元）', 'Overtime paid (CNY)');
  static String get salaryReverseHoursLabel =>
      t('本周期的加班时长', 'Overtime hours in this period');
  static String get salaryReverseResult => t('反推时薪', 'Derived hourly rate');
  static String get salaryReverseApply => t('写回时薪', 'Use as hourly rate');
  static String get salaryReverseInvalid =>
      t('请填金额，并至少记一笔工作日加班时长', 'Enter an amount and at least one weekday overtime entry');
  static String get salaryReverseNeedPeriod => t(
      '需要已配置月薪或时薪，并在本周期有工作日加班记录',
      'Needs a monthly or hourly setup with weekday overtime in this period');
  static String get salaryGroupDailyRate => t('日薪', 'Daily rate');
  static String get salaryDailyRateLabel => t('日薪（元/天）', 'Daily rate (CNY/day)');
  static String get salaryDailyRateHint => t(
      '加班时薪按 加班基数 ÷ 日标准工时 折算（默认加班基数 = 日薪）。',
      'Overtime uses the overtime base ÷ standard hours per day (default base = daily rate).');
  static String get salaryGroupPiece => t('工序表', 'Processes');
  static String get salaryGroupOther => t('其他加项 / 扣项', 'Other additions / deductions');
  static String get salarySaveFailed => t('保存失败，请重试', 'Could not save — try again');
  static String salaryInvalidNumber(String field) =>
      t('「$field」请填不小于 0 的数字', '"$field" must be a number ≥ 0');
  static String get salaryLineBasic => t('基本工资', 'Basic salary');
  static String get salaryLineFixed => t('固定补贴', 'Fixed allowance');
  static String get salaryOverridesTitle => t('日期性质覆盖', 'Day type overrides');
  static String get salaryOverridesEmpty => t(
      '没有手动覆盖的日期：默认按法定节假日、调休与排班判定。',
      'No overrides — day types follow statutory holidays, make-up days and your schedule.');
  static String get salaryOverrideAdd => t('添加覆盖', 'Add override');
  static String get salaryOverrideDayKind => t('日期性质', 'Day type');
  static String get salaryOverrideCleared => t('已清除日期性质覆盖', 'Override removed');
  static String get salaryTimeHint => t(
      '没有排班时，这里填的就是当天工时；有排班时按排班工时计算，这里另记加班。',
      'Without a schedule this is the hours worked that day; with a schedule it is added as overtime on top.');
  static String get salaryDaysLabel => t('出勤一天', 'One day worked');
  static String get salaryResetDefaults => t('恢复默认设置', 'Reset to defaults');
  static String get salaryResetTitle => t('恢复默认工资设置？', 'Reset pay settings?');
  static String get salaryResetBody => t(
      '基本工资、倍率、社保比例、个税选项都会回到默认值；工序表保留。',
      'Basic salary, multipliers, rates and tax options go back to defaults; processes are kept.');
  static String get salaryResetDone => t('已恢复默认设置', 'Settings reset');
  static String get salarySaved => t('已保存', 'Saved');
  static String get salaryResetConfirm => t('恢复默认', 'Reset');

  // ── 工资计算（v0.15.7）：补齐结构性字段 + 就地说明 + AI 填写助手 ──────────
  static String get salaryLineBonus => t('奖金', 'Bonus');
  static String get salaryLineBonusOverrideDetail =>
      t('本月覆盖', 'Monthly override');
  static String get salaryLineYearEndBonus => t('年终奖', 'Year-end bonus');
  static String get salaryYearEndBonusTitle => t('年终奖', 'Year-end bonus');
  static String get salaryMonthlyBonusTitle =>
      t('月度奖金覆盖', 'Monthly bonus override');
  static String get salaryWarnYearEndBonusTax => t(
      '年终奖个税当前按并入综合所得估算，可在设置里改选单独计税',
      'Year-end bonus tax is currently estimated as part of comprehensive income; you can switch to separate taxation in Settings');
  static String get salaryLineYearEndTax =>
      t('年终奖个税', 'Year-end bonus tax');
  static String get salaryLineAnnuity => t('企业年金', 'Enterprise annuity');
  static String get salaryLineBackPay => t('补发', 'Back pay');
  static String get salaryLineBackDeduct => t('补扣', 'Back deduction');
  static String get salaryBonusLabel => t('奖金', 'Bonus');
  static String get salaryAnnuityLabel => t('企业年金', 'Enterprise annuity');
  static String get salaryTaxOtherLabel =>
      t('其他税前扣除', 'Other pre-tax deduction');
  static String get salaryOvertimeNextMonth =>
      t('加班费次月发放', 'Overtime paid next month');
  static String get salaryOvertimeNextMonthHint => t(
      '公司本月发的是上个月排班的加班费：打开后本月工资里的加班费按上个月排班算（只影响月薪制）。',
      'If this month\'s pay holds last month\'s overtime: overtime is computed from the previous month\'s schedule (monthly pay only).');
  static String get salaryMonthlyStandardModeLabel =>
      t('月标准工时口径', 'Monthly standard hours');
  static String get salaryMonthlyStandardFixed => t('固定小时数', 'Fixed hours');
  static String get salaryMonthlyStandardWorkdays =>
      t('当月法定工作日 × 日标准', 'Workdays × hours/day');
  static String get salaryMonthlyStandardWorkdaysHint => t(
      '按日历上当月法定工作日 × 日标准工时自动算（例如 11 月 21 天 × 8 = 168 小时）。',
      'Uses the month\'s statutory workdays × standard daily hours (e.g. 21 days × 8 = 168 h).');
  static String get salaryMonthAdjustTitle =>
      t('按月补发 / 补扣', 'Monthly back pay / deduction');
  static String get salaryMonthAdjustEmpty =>
      t('没有按月补发或补扣。', 'No monthly back pay or deduction.');
  static String get salaryMonthAdjustAdd => t('添加月份', 'Add month');
  static String get salaryMonthAdjustAmount =>
      t('金额（元，正数补发、负数补扣）', 'Amount (CNY; positive back pay, negative deduction)');
  static String get salaryMonthAdjustInvalid => t(
      '请填一个非 0 金额（正数补发、负数补扣）',
      'Enter a non-zero amount (positive = back pay, negative = deduction)');
  static String get salaryMonthAdjustSaved =>
      t('已更新按月补发 / 补扣', 'Monthly adjustment saved');
  static String get salaryMonthAdjustRemove => t('删除', 'Remove');
  static String get salaryMonthAdjustAmountLabel =>
      t('补发 / 补扣金额', 'Back pay / deduction amount');

  // 设置页每个分组下方的「对照工资条」说明（2026-12-24 工资通用模板：改成通用口径，
  // 不再假设某一家公司的工资条结构）。
  static String get salaryHintIncome => t(
      '对照工资条：基本工资 = 底薪；固定补贴（岗位/技能/工龄等）每月固定；月度补贴（交通/餐补/通讯等）按月发；月度奖金 / 绩效按当月实际。',
      'Match your payslip: Basic = base salary; Fixed allowance (post / skill / seniority, etc.) repeats monthly; Monthly allowance (transport / meals / phone, etc.) is paid monthly; Monthly bonus / performance follows the actual month.');
  static String get salaryHintNight => t(
      '工资条上的「夜班津贴」通常是当月合计：按班填时要用「合计 ÷ 当月夜班数」换成每班金额，按小时填则填每小时金额。',
      'The "night allowance" on a payslip is usually the monthly total: for per-shift mode divide it by the number of night shifts that month (per shift = total ÷ night shifts); for per-hour mode enter the hourly amount.');
  static String get salaryHintOvertime => t(
      '加班基数 = 换算小时工资用的月工资（常见是只算岗位 / 基本工资）；「另付」= 当天工资照发再付 3 倍，「合计」= 3 倍里已含当天工资。加班费对不上时，先核对是否综合工时、月标准口径与加班基数。',
      'Overtime base = monthly wage used to derive the hourly rate (often basic / position salary only); "In addition" pays 3× on top of the day\'s pay; "Total" includes the day\'s pay in the 3×. If overtime does not match, check comprehensive hours, the monthly standard and the overtime base first.');
  static String get salaryHintHours => t(
      '日标准工时常见 8 小时，月计薪天数国标 21.75 天；「每班扣休息」填 12 小时班里吃饭休息不计薪的分钟数（如 60）；综合工时制按公司口径选月标准工时的算法。',
      'A standard day is usually 8 h; statutory paid days per month is 21.75; "Break per shift" is unpaid meal or rest minutes in a shift (e.g. 60); under comprehensive working hours pick how the monthly standard is set.');
  static String get salaryHintSocial => t(
      '比例照工资条上个人扣款金额 ÷ 缴费基数反推（如养老 8%）；社保与公积金基数常不同：公积金基数可单独填，留空 = 同社保基数；上下限在高级设置里改。',
      'Derive each rate from the employee deduction on your payslip ÷ contribution base (e.g. pension 8%); social and housing fund bases often differ: you can enter the housing fund base separately, or leave it empty to match the social base; min/max live under Advanced.');
  static String get salaryHintTax => t(
      '专项附加扣除 = 个税 App 里的专项附加扣除；其他税前扣除 = 个税 App「本期其他扣除」里不扣现金的项目；企业年金既扣现金也减税。个税口径可选工资薪金累计预扣或劳务报酬预扣；年终奖可选并入综合所得或单独计税。',
      'Special deductions = the figure in the tax app; Other pre-tax deduction = items in "other deductions" not deducted in cash; enterprise annuity is deducted in cash and pre-tax. Tax mode can be wage-and-salary cumulative withholding or labor remuneration withholding; year-end bonus tax can be combined or separate.');
  static String get salaryHintLeave => t(
      '请假只在工作日扣款；调休不扣工资，用来抵扣加班。',
      'Leave is deducted on workdays only; time off in lieu offsets overtime instead of pay.');
  static String get salaryHintOther => t(
      '其他加项（每月固定）/ 其他扣款（食宿/水电等）每月固定；一次性的补发 / 补扣填「按月补发 / 补扣」，更多项目用模板里的自定义加减项。',
      'Other additions (fixed monthly) / other deductions (food, utilities, etc.) repeat every month; one-off back pay or deduction goes under "Monthly back pay / deduction"; use custom add / deduct items for more.');
  static String get salaryHintMonthAdjust => t(
      '一次性的补发 / 补扣按月份生效：正数加到应发，负数从应发里扣；只影响对应月份。',
      'One-off back pay or deduction applies to its own month: positive adds to gross, negative subtracts; other months are unaffected.');
  static String get salaryHintPiece => t(
      '按件计酬：先在这里添加工序与每件单价，之后在工资页或日历「调整班次」里「记一件」。',
      'Piecework: add processes and unit prices here, then record pieces from the pay page or from "Adjust shift" in the calendar.');

  // AI 填写助手
  static String get salaryAiTitle => t('AI 填写助手', 'AI setup helper');
  static String get salaryAiSubtitle => t(
      '让豆包等 AI 对照工资条给出设置，再把回答粘回来',
      'Let an AI such as Doubao map your payslip to the fields, then paste the reply back');
  static String get salaryAiIntro => t(
      '全程离线：App 不会联网，也不会把任何内容发出去。步骤：1）复制提示词，连同您的工资条文字或截图发给 AI；2）把 AI 的回答整段粘贴到下面的输入框；3）点「解析预览」，逐项勾选要应用的字段并核对，再点「应用到设置」，最后在设置页点保存。',
      'Fully offline: the app never connects to the network or sends anything. Steps: (1) copy the prompt and send it to an AI with your payslip text or screenshot; (2) paste the whole reply below; (3) tap Preview, tick the fields to apply and check them, tap Apply to settings, then tap Save on the settings page.');
  static String get salaryAiPrivacy => t(
      '提示：提示词本身只有字段说明、不含您的工资数字；发给 AI 的工资条属于个人隐私，请确认对方可信再发送。',
      'Note: the prompt only describes the fields and contains none of your salary figures. A payslip you send to an AI is private — only send it to a service you trust.');
  static String get salaryAiCopyPrompt => t('复制提示词', 'Copy prompt');
  static String get salaryAiCopied =>
      t('提示词已复制，请连同工资条一起发给 AI', 'Prompt copied — send it with your payslip to an AI');
  static String get salaryAiPasteLabel => t('粘贴 AI 的回复', 'Paste the AI reply');
  static String get salaryAiPasteHint => t(
      '把 AI 回复里带有 basic=… 这类字段的整段内容粘到这里',
      'Paste the part of the reply containing lines such as basic=…');
  static String get salaryAiParse => t('解析预览', 'Preview');
  static String get salaryAiApply => t('应用到设置', 'Apply to settings');
  static String get salaryAiApplied =>
      t('已填入设置表单，请核对后点保存', 'Filled into the form — review and tap Save');
  static String get salaryAiParseFailed => t(
      '没有认出任何可用的字段，请确认粘贴的是按提示词格式给出的回复',
      "No usable fields found — make sure you pasted a reply in the prompt's format");
  static String get salaryAiChangesTitle => t('将要修改的字段', 'Fields to change');
  static String get salaryAiNoChanges =>
      t('与当前设置一致，没有字段需要修改', 'Identical to the current settings — nothing to change');
  static String get salaryAiIgnoredTitle =>
      t('没认出的行 / 无效的值', 'Lines not recognised / invalid values');
  static String salaryAiChangeLine(String label, String oldValue, String newValue) =>
      t('$label：$oldValue 改为 $newValue', '$label: $oldValue to $newValue');
  static String get salaryAiPrompt => t(_salaryAiPromptZh, _salaryAiPromptEn);
  static String get salaryAiOpen => t('打开 AI 填写助手', 'Open AI setup helper');
  static String get salaryAiTip => t(
      '发给 AI 时建议一并说明：排班方式（如白夜休休）、本月上班班数、夜班班数、每班时长；缺少这些信息时，AI 不应猜夜班每班金额、综合工时与加班基数。',
      'When asking the AI, also mention your shift pattern (e.g. day-night-rest-rest), days worked this month, night shifts and shift length; without them the AI should not guess the per-shift night allowance, comprehensive hours or the overtime base.');
  static String get salaryAiUnchangedTitle =>
      t('AI 也给出了、与当前设置相同', 'Also given by the AI — same as current');
  static String salaryAiSameLine(String label, String value) =>
      t('$label：$value', '$label: $value');
  static String get salaryAiNotesTitle =>
      t('AI 的说明 / 假设', 'AI notes / assumptions');
  static String get salaryAiNeedsConfirm => t(
      '会把已有的值改成 0 或关闭，请确认', 'Turns an existing value into 0 or off — please confirm');
  static String salaryAiSelectedSummary(int selected, int total) => t(
      '已选 $selected / $total 项；没勾选的字段保持原值',
      '$selected of $total selected; unchecked fields keep their current values');
  static String get salaryAiShowMore => t('展开查看', 'Show');
  static String get salaryAiShowLess => t('收起', 'Hide');
  static String get salaryAiShownAll => t('全部显示（旧配置）', 'All items (shown)');
  static String get salaryAiTemplateNone => t('未选模板', 'No template');
  static String get salaryMonthAdjustMonthLabel =>
      t('补发 / 补扣月份', 'Back pay / deduction month');
  static String get salaryMonthAdjustAddTitle =>
      t('添加按月补发 / 补扣', 'Add monthly back pay / deduction');
  static String get salaryExampleExpand => t('展开查看', 'Show');
  static String get salaryExampleCollapse => t('收起', 'Hide');

  // ── 工资通用模板（2026-12-24）：模板名 / 用工性质 / 向导 / 勾项 / 高级 / 自定义项 ──
  static String salaryTemplateName(String id) => switch (id) {
        'standard' => t('标准月薪', 'Standard monthly'),
        'timed' => t('工厂计时', 'Factory hourly'),
        'comprehensive' => t('综合工时', 'Comprehensive hours'),
        'performance' => t('绩效+津贴', 'Performance + allowances'),
        _ => '',
      };
  static String salaryTemplateDesc(String id) => switch (id) {
        'standard' => t('工厂正式工、办公室、事业单位月薪岗',
            'Permanent factory staff, office and public-sector monthly roles'),
        'timed' => t('电子厂小时工、日结、派遣工',
            'Factory hourly workers, daily pay, dispatch workers'),
        'comprehensive' => t('已获批综合计算工时的岗位（铁路乘务、电厂值班等）',
            'Roles approved for comprehensive working hours (train crew, plant operators, etc.)'),
        'performance' => t('护士、铁路、国企、消防、民航、事业单位',
            'Nurses, rail, state-owned firms, fire service, aviation, public institutions'),
        _ => '',
      };
  static String get salaryTemplateEntryTitle =>
      t('用模板快速设置（约 30 秒）', 'Quick setup with a template (~30 s)');
  static String get salaryTemplateEntryHint => t(
      '选一个最像您工资条的模板，最少填 1 项就能开始算',
      'Pick the template closest to your payslip; filling just one field gets you started');
  static String get salaryTemplateEntryAction =>
      t('用模板快速设置（约 30 秒）', 'Quick setup with a template (~30 s)');
  static String get salaryTemplateChange => t('更换模板', 'Change template');
  static String get salaryTemplateCurrent =>
      t('当前模板', 'Current template');
  static String get salaryTemplateLabel => t('模板', 'Template');

  static String get salaryEmploymentLabel => t('用工性质', 'Employment type');
  static String salaryEmploymentName(String name) => switch (name) {
        'partTime' => t('非全日制', 'Part-time'),
        'dispatch' => t('劳务派遣', 'Dispatch'),
        'gig' => t('平台零工 / 日结', 'Gig / daily'),
        _ => t('未指定', 'Not set'),
      };
  static String salaryEmploymentHint(String name) => switch (name) {
        'partTime' => t(
            '每天 ≤4 小时、每周 ≤24 小时，结算 ≤15 日；多不缴社保（仅强制工伤险）',
            'Up to 4 h/day and 24 h/week, paid at least every 15 days; usually no social insurance (work injury only)'),
        'dispatch' => t(
            '派遣单位缴五险一金、同工同酬',
            'The dispatch agency pays social insurance and housing fund; equal pay for equal work'),
        'gig' => t(
            '平台零工 / 劳务关系：个税按劳务报酬预扣',
            'Gig / service relationship: income tax is withheld as labor remuneration'),
        _ => '',
      };

  static String salaryWizardStep(int n) => t('第 $n / 3 步', 'Step $n of 3');
  static String get salaryWizardTitle =>
      t('用模板设置工资', 'Set up pay with a template');
  static String get salaryWizardStep1Title => t('选择模板', 'Choose a template');
  static String get salaryWizardStep1Hint =>
      t('选最像您工资条的一种；之后都能改', 'Pick the one closest to your payslip; everything stays editable');
  static String get salaryWizardStep2Title =>
      t('填核心金额', 'Fill in the key amounts');
  static String get salaryWizardStep2Hint =>
      t('最少填 1 项（基本工资）即可开始算', 'Just one field (basic salary) is enough to start');
  static String get salaryWizardStep2HintTimed =>
      t('最少填 1 项（时薪）即可开始算', 'Just one field (hourly rate) is enough to start');
  static String get salaryWizardStep3Title => t('本月预览', 'This month preview');
  static String get salaryWizardStep3Hint =>
      t('按当前排班估算，之后可在工资页对照对账', 'Estimated from your current schedule; reconcile on the pay page later');
  static String get salaryWizardNext => t('下一步', 'Next');
  static String get salaryWizardBack => t('上一步', 'Back');
  static String get salaryWizardSave => t('保存并开始', 'Save and start');
  static String get salaryWizardCancel => t('取消', 'Cancel');
  static String get salaryWizardApproved =>
      t('单位已获批综合计算工时', 'My employer is approved for comprehensive working hours');
  static String get salaryWizardApprovedHint => t(
      '综合工时须经人社部门审批；未获批请改选「标准月薪」。',
      'Comprehensive hours require official approval; pick "Standard monthly" otherwise.');
  static String get salaryWizardNeedTemplate =>
      t('请先选择一种模板', 'Choose a template first');
  static String get salaryWizardComprehensiveHint =>
      t('综合工时：须经单位获批（月标准按当月法定工作日自动算）', 'Comprehensive hours: employer approval required (monthly standard follows statutory workdays)');
  static String get salaryWizardSocialBaseLabel =>
      t('缴费基数（可选，留空按应发）', 'Contribution base (optional; blank = gross)');
  static String get salaryWizardSocialTax =>
      t('同时估算社保与个税', 'Also estimate social insurance & tax');
  static String get salaryWizardSocialTaxHint =>
      t('按常见比例预填（养老 8% / 医疗 2% / 失业 0.5% / 公积金 12%），可在设置里改',
          'Prefilled with common rates (pension 8% / medical 2% / unemployment 0.5% / housing 12%); editable in settings');
  static String get salaryWizardHourlyLabel =>
      t('时薪（元/小时）', 'Hourly rate (CNY/hour)');
  static String get salaryWizardBonusLabel =>
      t('绩效（元/月，可留空）', 'Performance pay (CNY/month, optional)');
  static String get salaryWizardNoSchedule => t(
      '这个月还没有排班数据，先保存配置；排好班或补记工时后会自动估算。',
      'No schedule data for this month yet — save the setup; estimates appear once you add shifts or hours.');
  static String get salaryWizardPreviewGross =>
      t('本月预计应发', 'Estimated gross this month');
  static String get salaryWizardPreviewNet =>
      t('本月预计到手', 'Estimated net this month');
  static String get salaryWizardSaved =>
      t('已按模板保存，可继续细调', 'Saved from the template — fine-tune anytime');
  static String get salaryWizardFillOne =>
      t('请至少填 1 项金额（基本工资 / 时薪）', 'Enter at least one amount (basic salary / hourly rate)');
  static String get salaryWizardInvalid =>
      t('请填不小于 0 的数字', 'Enter a number ≥ 0');

  static String salaryItemLabel(String id) => switch (id) {
        'fixed' => t('固定补贴', 'Fixed add'),
        'bonus' => t('月度奖金 / 绩效', 'Bonus'),
        'allowance' => t('月度补贴', 'Allowance'),
        'night' => t('夜班津贴', 'Night pay'),
        'overtime' => t('加班费', 'Overtime'),
        'hours' => t('工时 / 综合工时', 'Hours'),
        'leave' => t('请假扣款', 'Leave'),
        'social' => t('社保公积金', 'Social & fund'),
        'tax' => t('个税', 'Tax'),
        'customAdd' => t('自定义加项', 'Add item'),
        'customDeduct' => t('自定义减项', 'Deduct item'),
        'monthAdjust' => t('按月补发 / 补扣', 'Back pay'),
        _ => id,
      };
  static String get salaryItemsTitle =>
      t('我的工资条有这些项目', 'My payslip includes');
  static String get salaryItemsHint => t(
      '勾选的才会显示；取消勾选不删已填金额',
      'Only ticked items are shown; unticking keeps the amounts you entered');
  static String get salaryItemsKeepOne =>
      t('至少保留一项', 'Keep at least one item');

  static String get salaryAdvancedTitle => t('高级设置', 'Advanced');
  static String get salaryAdvancedExpand => t('展开高级设置', 'Show advanced');
  static String get salaryAdvancedCollapse => t('收起高级设置', 'Hide advanced');
  static String get salaryGroupFixedPay => t('固定与浮动项', 'Fixed and variable items');

  static String get salaryCustomAddTitle => t('自定义加项', 'Custom additions');
  static String get salaryCustomAddHint => t(
      '每月固定加项（岗位工资、全勤奖、餐补等）：进应发，也参与计税与社保基数',
      'Fixed monthly additions (post pay, attendance, meal allowance…): count toward gross, tax and social base');
  static String get salaryCustomDeductTitle => t('自定义减项', 'Custom deductions');
  static String get salaryCustomDeductHint => t(
      '税后扣款（食宿、水电、工装、商业保险等）：从到手扣，不减税',
      'After-tax deductions (lodging, utilities, uniforms, insurance…): come off net pay, not taxable income');
  static String get salaryCustomEmpty =>
      t('还没有自定义项', 'No custom items yet');
  static String salaryCustomMaxItems(int max) =>
      t('最多 $max 条自定义项', 'Up to $max custom items');
  static String get salaryCustomEdit => t('编辑', 'Edit');
  static String get salaryCustomNameLabel => t('名称', 'Name');
  static String get salaryCustomAmountLabel =>
      t('金额（元/月）', 'Amount (CNY/month)');
  static String get salaryCustomAddButton =>
      t('添加自定义加项', 'Add custom addition');
  static String get salaryCustomDeductButton =>
      t('添加自定义减项', 'Add custom deduction');
  static String get salaryCustomAddNewTitle =>
      t('添加自定义加项', 'Add custom addition');
  static String get salaryCustomDeductNewTitle =>
      t('添加自定义减项', 'Add custom deduction');
  static String get salaryCustomAddEditTitle =>
      t('编辑自定义加项', 'Edit custom addition');
  static String get salaryCustomDeductEditTitle =>
      t('编辑自定义减项', 'Edit custom deduction');
  static String get salaryCustomNameRequired => t('请填名称', 'Enter a name');
  static String get salaryCustomAmountInvalid =>
      t('请填大于 0 的金额', 'Enter an amount greater than 0');
  static String get salaryQuickAddTitle => t('常见项快加', 'Quick add');
  static String get salaryQuickAddHint =>
      t('点一下，填入名称后再填金额', 'Tap one, then enter the amount');
  static String get salaryQuickPosition => t('岗位工资', 'Post pay');
  static String get salaryQuickSeniority => t('工龄工资', 'Seniority pay');
  static String get salaryQuickAttendance => t('全勤奖', 'Attendance bonus');
  static String get salaryQuickMeal => t('餐补', 'Meal allowance');
  static String get salaryQuickTransport => t('交通补贴', 'Transport');
  static String get salaryQuickHeat => t('高温津贴', 'Heat allowance');
  static String get salaryQuickMiddle => t('中班津贴', 'Mid shift pay');
  static String get salaryQuickNurse => t('护龄津贴', 'Nurse seniority');

  static String get salaryHousingBaseManualLabel =>
      t('公积金基数（留空=同社保基数）', 'Housing fund base (blank = social base)');
  static String get salaryHousingBaseMinLabel =>
      t('公积金基数下限（0 不限）', 'Housing fund floor (0=off)');
  static String get salaryHousingBaseMaxLabel =>
      t('公积金基数上限（0 不限）', 'Housing fund cap (0=off)');
  static String get salaryTaxModeLabel => t('个税口径', 'Income tax method');
  static String get salaryTaxModeWage =>
      t('工资薪金（累计预扣）', 'Salary (cumulative)');
  static String get salaryTaxModeLabor =>
      t('劳务报酬（预扣）', 'Labor remuneration');
  static String get salaryTaxModeLaborHint => t(
      '按单月应发估算：单次 ≤800 元不扣；800–4000 元按（收入−800）×20%；超过 4000 元按收入×80% 后适用 20% / 30% / 40% 税率；年度并入综合所得（实际以平台 / 单位预扣为准）',
      'Estimated per month: no withholding up to CNY 800; CNY 800–4,000 at (income − 800) × 20%; above CNY 4,000 at income × 80% taxed at 20% / 30% / 40%; combined annually (actual withholding follows the platform / employer)');
  static String get salaryYearEndTaxLabel => t('年终奖计税', 'Year-end bonus tax');
  static String get salaryYearEndTaxCombined =>
      t('并入综合所得', 'Combined income');
  static String get salaryYearEndTaxSeparate => t('单独计税', 'Separate');
  static String get salaryYearEndTaxHint => t(
      '单独计税：年终奖 ÷ 12 定档、单独算税，不并入累计预扣',
      'Separate: bonus ÷ 12 picks the bracket and is taxed on its own, outside cumulative withholding');

  // ── 工资资料模板（v0.15.9）：填表后生成固定格式文本给 AI ──────────────────
  static String get salaryBriefSep => t('；', '; ');
  // v0.15.11：第三组按当前排班 / 设置自动带入（排班方式摘要与重带入入口）。
  static String get salaryBriefAutoHint => t(
      '排班与口径可从当前排班、统计和工资设置带入，可修改或清空',
      'Schedule & conventions can be filled from your current schedule, stats and pay settings — edit or clear any field');
  static String get salaryBriefAutoReload => t('重新带入', 'Refill');
  static String get salaryBriefPatternListSep => t('、', ', ');
  static String salaryBriefPatternCycle(
          String name, String sequence, int days, String times) =>
      t(
          '$name：$sequence（周期 $days 天${times.isEmpty ? '' : '；$times'}）',
          '$name: $sequence (cycle $days ${days == 1 ? 'day' : 'days'}${times.isEmpty ? '' : '; $times'})');
  static String salaryBriefPatternMonthly(String name, String segments) =>
      t('$name（$segments）', '$name ($segments)');
  static String salaryBriefMonthlySegment(int startDay, String shiftName) =>
      t('每月 $startDay 日起 $shiftName', 'from day $startDay $shiftName');
  static String salaryBriefPatternBlank(String name) => t(
      '$name：跟随法定节假日（空白表）',
      '$name: follows statutory holidays (blank schedule)');
  static String salaryBriefScheduleSpan(String name, String range) =>
      t('$name（$range）', '$name ($range)');
  static String salaryBriefShiftTime(String name, String range) =>
      t('$name $range', '$name $range');
  static String salaryBriefPatternWithOverlay(String base, String overlays) =>
      t('$base；附加排班：$overlays', '$base; extra schedules: $overlays');
  static String salaryBriefPayslipHeader(int year, int month) => t(
      '【工资条 · $year年$month月】',
      '[Payslip · $year-${month.toString().padLeft(2, '0')}]');
  static String get salaryBriefPayslipHeaderPlain => t('【工资条】', '[Payslip]');
  static String salaryBriefTaxAppHeader(int year, int month) => t(
      '【个税 App · $year年$month月】',
      '[Tax app · $year-${month.toString().padLeft(2, '0')}]');
  static String get salaryBriefTaxAppHeaderPlain =>
      t('【个税 App】', '[Tax app]');
  static String get salaryBriefGrossSubtotal =>
      t('应发小计', 'Gross subtotal');
  static String get salaryBriefNetPay => t('实发', 'Net pay');
  static String get salaryBriefIncomeTax => t('个人所得税', 'Income tax');
  static String get salaryBriefPayslipItems => t('工资条项目', 'Payslip items');
  static String get salaryBriefTaxAppIncome =>
      t('本期收入', 'Current income');
  static String get salaryBriefSpecialDeduction =>
      t('专项附加扣除', 'Special additional deductions');
  static String get salaryBriefTaxOtherItems =>
      t('本期其他扣除明细', 'Other deductions this period');
  static String get salaryBriefPriorWithheldTax =>
      t('本年此前已预扣个税', 'Tax withheld earlier this year');
  static String get salaryBriefShiftSectionHeader =>
      t('【排班与口径】', '[Schedule & conventions]');
  static String get salaryBriefShiftPattern => t('排班方式', 'Shift pattern');
  static String salaryBriefShiftHoursPart(String hours) =>
      t('每班时长：$hours 小时', 'Hours per shift: $hours h');
  static String salaryBriefBreakPart(String minutes) =>
      t('每班扣休息：$minutes 分钟', 'Break per shift: $minutes min');
  static String salaryBriefShiftsBoth(int work, int night) => t(
      '本月：上班 $work 个班，其中夜班 $night 个',
      'This month: $work shifts worked, $night night shifts');
  static String salaryBriefShiftsWork(int work) =>
      t('本月：上班 $work 个班', 'This month: $work shifts worked');
  static String salaryBriefShiftsNight(int night) =>
      t('本月：其中夜班 $night 个', 'This month: $night night shifts');
  static String get salaryBriefOvertimeOwnership =>
      t('加班费归属', 'Overtime paid from');
  static String get salaryBriefOvertimeCurrent =>
      t('当月排班', 'this month\'s schedule');
  static String get salaryBriefOvertimePrev =>
      t('上月排班', 'last month\'s schedule');
  static String get salaryBriefWorkHourSystem =>
      t('工时制度', 'Working-hour system');
  static String get salaryBriefSystemStandard =>
      t('标准工时', 'Standard hours');
  static String get salaryBriefSystemComprehensive =>
      t('综合计算工时', 'Comprehensive working hours');
  static String get salaryBriefMonthlyStandard =>
      t('月标准口径', 'Monthly standard');
  static String get salaryBriefStandardStatutory =>
      t('当月法定工作日 × 日标准工时', 'statutory workdays × daily hours');
  static String salaryBriefStandardFixed(String hours) =>
      t('固定小时数（$hours 小时）', 'fixed $hours h');
  static String get salaryBriefStandardFixedPlain =>
      t('固定小时数', 'Fixed hours');
  static String get salaryBriefOvertimeBase => t('加班基数', 'Overtime base');
  static String get salaryBriefOtBaseBasic => t('基本工资', 'Basic salary');
  static String get salaryBriefOtBasePlus =>
      t('基本 + 固定补贴', 'Basic + fixed allowance');
  static String get salaryBriefOtBaseCustomPlain =>
      t('自定义金额', 'Custom amount');
  static String salaryBriefOtBaseCustom(String yuan) =>
      t('自定义金额（$yuan 元）', 'custom amount (CNY $yuan)');
  static String get salaryBriefOtBaseUnsure => t(
      '不确定（让 AI 按加班费反推）',
      'Not sure (let the AI derive it from overtime pay)');
  static String get salaryBriefBonusPattern => t('奖金发放', 'Bonus pattern');
  static String get salaryBriefBonusFixed =>
      t('每月固定', 'Fixed every month');
  static String get salaryBriefBonusVariable =>
      t('每月浮动', 'Varies each month');
  static String get salaryBriefBonusOneOff =>
      t('本月一次性', 'One-off this month');
  static String get salaryBriefBonusUnsure => t('不确定', 'Not sure');
  static String get salaryBriefSocialBase =>
      t('社保缴费基数', 'Social insurance base');
  static String get salaryBriefHousingBase =>
      t('公积金缴费基数', 'Housing fund base');
  static String get salaryBriefOtherNotes => t('其他说明', 'Other notes');

  /// 「标签：金额 元」。
  static String salaryBriefAmountLine(String label, String yuan) =>
      t('$label：$yuan 元', '$label: CNY $yuan');

  /// 「标签：金额 元/月」。
  static String salaryBriefMonthlyAmountLine(String label, String yuan) =>
      t('$label：$yuan 元/月', '$label: CNY $yuan/month');

  /// 「标签：文本」。
  static String salaryBriefTextLine(String label, String value) =>
      t('$label：$value', '$label: $value');

  /// 「标签：」换行后接多行原文。
  static String salaryBriefBlockLine(String label, String block) =>
      t('$label：\n$block', '$label:\n$block');

  // ── 工资资料填写页 / 月度与年度对账（v0.15.9 批次 2）────────────────────────
  static String get salaryDefaultBonusLabel =>
      t('默认月度奖金（每月固定才填）', 'Default monthly bonus (fixed only)');
  static String get salaryDefaultBonusHint => t(
      '每月固定发放的奖金 / 绩效填这里；某个月不一样，到工资页「本月变动与对账」单独改，或写进按月补发 / 补扣。',
      'Enter a bonus / performance pay that is the same every month; for a month that differs, change it under "This month\'s changes & reconcile" on the pay page, or use monthly back pay / deduction.');

  // 资料填写页本体
  static String get salaryBriefScreenTitle =>
      t('填写我的工资资料', 'My pay details');
  static String get salaryBriefPrivacy => t(
      '这里填写的内容只保存在本页内存：不落盘、不上传。生成并复制后，由您自己决定发给哪个 AI。',
      'What you enter stays in this page\'s memory only — not saved, not uploaded. After generating and copying, you decide which AI to send it to.');
  static String get salaryBriefGroupPayslip => t('1. 工资条', '1. Payslip');
  static String get salaryBriefGroupTaxApp => t('2. 个税 App', '2. Tax app');
  static String get salaryBriefGroupSchedule =>
      t('3. 排班与口径', '3. Schedule & conventions');
  static String get salaryBriefFieldMonth => t('工资条月份', 'Payslip month');
  static String get salaryBriefFieldGross =>
      t('应发小计（元）', 'Gross subtotal (CNY)');
  static String get salaryBriefFieldNet =>
      t('实发（元，选填）', 'Net pay (CNY, optional)');
  static String get salaryBriefFieldIncomeTax =>
      t('个人所得税（元，选填）', 'Income tax (CNY, optional)');
  static String get salaryBriefFieldPayslipItems =>
      t('工资条项目明细（每行：名称 金额）', 'Payslip items (one per line: name amount)');
  static String get salaryBriefFieldPayslipItemsHint => t(
      '每行一项，如：\n岗位工资 5000\n奖金 800\n夜班津贴 400',
      'One per line, e.g.:\nPosition salary 5000\nBonus 800\nNight allowance 400');
  static String get salaryBriefFieldTaxIncome =>
      t('本期收入（元，选填）', 'Current income (CNY, optional)');
  static String get salaryBriefFieldTaxIncomeHint => t(
      '留空表示与工资条应发小计相同，不单独写入',
      'Leave blank if it equals the gross subtotal — it is then not written separately');
  static String get salaryBriefFieldSpecial =>
      t('专项附加扣除（元/月，没有填 0）', 'Special deductions (CNY/month, 0 if none)');
  static String get salaryBriefFieldTaxOther =>
      t('本期其他扣除明细', 'Other deductions this period');
  static String get salaryBriefFieldTaxOtherHint => t(
      '每行一项，如：\n年金 200\n公务交通 200\n通讯 100',
      'One per line, e.g.:\nAnnuity 200\nTransport 200\nPhone 100');
  static String get salaryBriefFieldPriorTax =>
      t('本年此前已预扣个税（元，选填）', 'Tax withheld earlier this year (CNY, optional)');
  static String get salaryBriefFieldShiftPattern => t('排班方式', 'Shift pattern');
  static String get salaryBriefFieldShiftPatternHint =>
      t('如：白夜休休', 'e.g. day-night-rest-rest');
  static String get salaryBriefFieldShiftHours =>
      t('每班时长（小时）', 'Hours per shift');
  static String get salaryBriefFieldBreak =>
      t('每班扣休息（分钟，默认 0）', 'Break per shift (min, default 0)');
  static String get salaryBriefFieldBreakHint =>
      t('留空不写入资料', 'Leave blank to omit');
  static String get salaryBriefFieldWorkShifts =>
      t('本月上班班数', 'Shifts worked this month');
  static String get salaryBriefFieldNightShifts =>
      t('其中夜班班数', 'Night shifts');
  static String get salaryBriefFieldOvertimeOwnership =>
      t('加班（值班）费归属', 'Overtime (on-call) pay comes from');
  static String get salaryBriefFieldSystem =>
      t('工时制度', 'Working-hour system');
  static String get salaryBriefFieldStandardMode =>
      t('月标准口径', 'Monthly standard basis');
  static String get salaryBriefFieldStandardHours =>
      t('固定月标准工时（小时）', 'Fixed monthly hours');
  static String get salaryBriefFieldOtBaseCustom =>
      t('自定义加班基数（元，选填）', 'Custom overtime base (CNY, optional)');
  static String get salaryBriefFieldSocialBase =>
      t('社保缴费基数（元，选填）', 'Social insurance base (CNY, optional)');
  static String get salaryBriefFieldHousingBase =>
      t('公积金缴费基数（元，选填）', 'Housing fund base (CNY, optional)');
  static String get salaryBriefFieldHousingBaseHint =>
      t('与社保基数相同就只填社保', 'Same as social insurance? Fill only that one');
  static String get salaryBriefFieldNotes =>
      t('其他说明（选填）', 'Other notes (optional)');
  static String get salaryBriefSubmit => t('生成资料', 'Generate details');
  static String get salaryBriefEmpty => t(
      '至少填一项再生成；留空的项不会写入资料',
      'Fill in at least one field first — blank fields are left out');
  static String salaryBriefInvalidAmount(String label) => t(
      '「$label」要填不小于 0 的金额', '"$label" must be an amount of 0 or more');
  static String salaryBriefInvalidCount(String label) => t(
      '「$label」要填不小于 0 的整数', '"$label" must be a whole number of 0 or more');
  static String salaryBriefInvalidNumber(String label) => t(
      '「$label」要填不小于 0 的数字', '"$label" must be a number of 0 or more');
  static String get salaryBriefSummaryTitle =>
      t('已填写的工资资料', 'Your pay details');
  static String get salaryBriefMemoryNote => t(
      '只保存在本页内存，离开本页即清空', 'Kept in page memory only; cleared when you leave');
  static String get salaryBriefCleared => t('已清空资料', 'Details cleared');

  // AI 页步骤与复制资料
  static String get salaryAiSteps => t(
      '1）填写我的工资资料（可选） › 2）复制提示词和资料 › 3）粘回解析预览',
      '1) Fill in my pay details (optional) › 2) Copy prompt + details › 3) Paste the reply for preview');
  static String get salaryAiBriefOpen =>
      t('填写我的工资资料（可选）', 'Fill my pay details (optional)');
  static String get salaryAiBriefEdit =>
      t('再编辑我的工资资料', 'Edit my pay details');
  static String get salaryAiCopyBundle =>
      t('复制提示词和我的资料', 'Copy prompt + my details');
  static String get salaryAiCopiedBundle =>
      t('提示词和资料已复制', 'Prompt and details copied');
  static String get salaryAiBundleDivider => t(
      '\n\n---\n以下是我的工资信息：\n',
      '\n\n---\nHere is my pay information:\n');

  // 本月变动与对账卡片 / 弹层
  static String get salaryMonthlyChangesTitle =>
      t('本月变动与对账', 'This month\'s changes & reconcile');
  static String get salaryCardMonthlyBonus =>
      t('本月奖金 / 绩效', 'Monthly bonus / performance');
  static String salaryBonusOverrideValue(String amount) =>
      t('$amount（已覆盖）', '$amount (overridden)');
  static String salaryBonusDefaultHint(String amount) =>
      t('默认每月 $amount · 本月单独设置', 'Default $amount/month · set for this month');
  static String salaryBonusDefaultSheetHint(String amount) =>
      t('默认每月 $amount；未覆盖时用默认值', 'Default $amount/month; used when not overridden');
  static String get salaryCardYearEndBonus => t('年终奖', 'Year-end bonus');
  static String get salaryBonusOverrideSheetHint => t(
      '只改这一个月的奖金 / 绩效，不影响其他月份；填 0 表示本月没有奖金。',
      'Changes bonus / performance pay for this month only; 0 means no bonus this month.');
  static String get salaryBonusOverrideAmountLabel =>
      t('本月奖金 / 绩效（元）', 'This month\'s bonus (CNY)');
  static String get salaryBonusRestoreDefault => t('恢复默认', 'Use default');
  static String get salaryBonusOverrideInvalid =>
      t('请填不小于 0 的金额', 'Enter an amount of 0 or more');
  static String get salaryYearEndSheetHint => t(
      '只记在这个月；填 0 表示清零。年终奖个税暂按并入综合所得估算，未按单独计税。',
      'Applies to this month only; 0 clears it. Year-end bonus tax is estimated as part of comprehensive income, not taxed separately.');
  // 弹层提示随当前配置选一条（v0.15.18）：单独计税 / 未开个税时不能说「未按单独计税」。
  static String get salaryYearEndSheetHintSeparate => t(
      '只记在这个月；填 0 表示清零。年终奖个税已按单独计税估算：奖金 ÷ 12 定档，不并入综合所得累计。',
      'Applies to this month only; 0 clears it. Year-end bonus tax is estimated separately: bonus ÷ 12 picks the bracket, outside comprehensive income withholding.');
  static String get salaryYearEndSheetHintNoTax => t(
      '只记在这个月；填 0 表示清零。未开启个税估算，年终奖只计入应发。',
      'Applies to this month only; 0 clears it. Tax estimation is off, so the bonus only counts toward gross.');
  static String get salaryYearEndAmountLabel =>
      t('本月年终奖（元）', 'Year-end bonus this month (CNY)');
  static String get salaryYearEndClear => t('清零', 'Clear');
  static String get salaryYearEndInvalid =>
      t('请填不小于 0 的金额', 'Enter an amount of 0 or more');
  static String get salaryReconcileTitle => t('本月对账', 'Reconcile this month');
  static String get salaryReconcileHint => t(
      '录入工资条应发合计或个税 App「本期收入」，与 App 估算应发比较；差额可一键记入本月奖金 / 绩效或补发 / 补扣。',
      'Enter the payslip gross or the tax app\'s current income to compare with the estimate; the difference can go to this month\'s bonus or back pay / deduction in one tap.');
  static String get salaryReconcileEstimatedLabel =>
      t('App 估算应发', 'Estimated gross');
  static String get salaryReconcileActualLabel =>
      t('工资条应发合计 / 本期收入（元）', 'Payslip gross / current income (CNY)');
  static String get salaryReconcileActualInvalid =>
      t('请填不小于 0 的金额', 'Enter an amount of 0 or more');
  static String get salaryReconcileDiffLabel =>
      t('差额（实际 − 估算）', 'Difference (actual − estimated)');
  static String get salaryReconcileMatched => t('已对上', 'Matched');
  static String salaryReconcileDiffValue(String amount) =>
      t('差 $amount', 'Off by $amount');
  static String get salaryReconcileNotRecorded => t('未录入', 'Not entered');
  static String get salaryReconcileRowLabel => t('发薪后对账', 'Paycheck reconcile');
  static String salaryReconcileActualDetail(String actual, String estimated) =>
      t('实际 $actual · 估算 $estimated', 'Actual $actual · estimated $estimated');
  static String get salaryReconcileActionBonus =>
      t('记入本月奖金 / 绩效', 'Add to this month\'s bonus');
  static String get salaryReconcileActionBonusDisabled => t(
      '奖金不够扣成负数，请改用「记入补发 / 补扣」',
      'Bonus cannot go negative — use back pay / deduction instead');
  static String salaryReconcileBonusResult(String amount) =>
      t('本月奖金 / 绩效改为 $amount', 'This month\'s bonus becomes $amount');
  static String get salaryReconcileActionAdjust =>
      t('记入补发 / 补扣', 'Add to back pay / deduction');
  static String salaryReconcileAdjustResult(String amount) =>
      t('本月补发 / 补扣改为 $amount', 'Back pay / deduction becomes $amount');
  static String get salaryReconcileActionKeep =>
      t('只记实际收入，不改计算', 'Record actual only, keep calculation');
  static String get salaryReconcileSaved =>
      t('已保存对账结果', 'Reconcile result saved');

  // 年度对账卡片 / 个税 App 全年收入
  static String get salaryYearReconcileTitle => t('年度对账', 'Yearly reconcile');
  static String get salaryYearReconcileEstimatedLabel =>
      t('全年应发', 'Full-year gross');
  static String get salaryYearReconcileRecordedLabel =>
      t('已录月份', 'Months entered');
  static String salaryYearReconcileRecordedValue(int months, String actual) =>
      t('$months 个月 · 实际合计 $actual', '$months month(s) · actual total $actual');
  static String get salaryYearReconcileMissingLabel =>
      t('未录月份', 'Months missing');
  static String salaryYearReconcileMissingValue(int months) =>
      t('$months 个月', '$months month(s)');
  static String get salaryYearReconcileDiffLabel =>
      t('已录月份差额', 'Difference on entered months');
  static String get salaryYearReconcileAnnualIncomeLabel =>
      t('个税 App 全年收入', 'Tax-app full-year income');
  static String get salaryYearReconcileAnnualDiffLabel =>
      t('全年收入差额', 'Full-year income difference');
  static String get salaryYearReconcileAllMatched => t(
      '12 个月全部对上：实际收入与 App 估算一致',
      'All 12 months matched: actual pay equals the estimate');
  static String get salaryYearReconcileNotMatchedHint => t(
      '把 12 个月的实际收入都录上、差额都为 0，全年就算对上了',
      'Enter actual pay for all 12 months with zero difference to fully match the year');
  static String get salaryYearIncomeTitle =>
      t('个税 App 全年收入', 'Tax-app full-year income');
  static String get salaryYearIncomeLabel =>
      t('全年收入（元，选填）', 'Full-year income (CNY, optional)');
  static String get salaryYearIncomeHint => t(
      '个税 App「收入纳税明细」里的全年收入合计；不填就只看逐月对账。',
      'Total income from the tax app\'s annual income details; leave blank to rely on monthly reconcile only.');
  static String get salaryYearIncomeInvalid =>
      t('请填不小于 0 的金额', 'Enter an amount of 0 or more');
  static String get salaryYearIncomeSaved =>
      t('全年收入已更新', 'Full-year income updated');
  static String get salaryYearIncomeCleared =>
      t('已清除全年收入', 'Full-year income cleared');

  // 虚构示例对照
  static String get salaryExampleTitle =>
      t('示例对照（虚构数字）', 'Worked example (fictional numbers)');
  static String get salaryExampleSubtitle =>
      t('一张虚构的工资条怎么填进设置页', 'How a fictional payslip maps to the fields');
  static List<String> get salaryExampleLines => [
        t('「岗位（岗技）工资 5000」→ 基本工资 5000',
            '"Position / grade salary 5000" → Basic 5000'),
        t('「工龄津贴 200 + 上岗津贴 300」→ 固定补贴 500',
            '"Seniority 200 + post allowance 300" → Fixed allowance 500'),
        t('「通讯补贴 100 + 交通补贴 200」→ 其他月度补贴 300',
            '"Phone 100 + transport 200" → Other allowance 300'),
        t('「奖金 1500」→ 奖金 1500', '"Bonus 1500" → Bonus 1500'),
        t('「夜班津贴 400（8 个夜班）」→ 夜班津贴按班 50 元/班',
            '"Night allowance 400 (8 night shifts)" → Night allowance per shift 50'),
        t('「加班费 900」→ 不用填，按排班自动算；本月发的是上月加班就打开「加班费次月发放」',
            '"Overtime 900" → no field needed; turn on "Overtime paid next month" if this month pays last month\'s overtime'),
        t('「补发 / 补扣 80」→ 按月补发 / 补扣：该月填 80（补扣填负数）',
            '"Back pay / deduction 80" → Monthly back pay / deduction: 80 for that month (negative for a deduction)'),
        t('「养老 400 / 医疗 100 / 失业 25 / 公积金 600」→ 社保公积金：手动基数 5000，比例 8 / 2 / 0.5 / 12',
            '"Pension 400 / medical 100 / unemployment 25 / housing fund 600" → Social insurance: manual base 5000, rates 8 / 2 / 0.5 / 12'),
        t('「企业年金 200」→ 企业年金 200（既扣现金，也自动算进个税「其他扣除」）',
            '"Enterprise annuity 200" → Enterprise annuity 200 (deducted in cash and pre-tax)'),
        t('个税 App「其他扣除」里公务交通 200 + 通讯 100 → 其他税前扣除 300（不含年金）',
            '"Other deductions" in the tax app: transport 200 + phone 100 → Other pre-tax deduction 300 (excluding annuity)'),
        t('个税 App「专项附加扣除 1500」→ 专项附加扣除 1500',
            '"Special deductions 1500" in the tax app → Special deductions 1500'),
        t('综合工时、月标准 168 小时 → 打开综合计算工时制，月标准工时选「当月法定工作日 × 日标准」或手填 168',
            'Comprehensive hours, monthly standard 168 h → turn on Comprehensive working hours and pick "Workdays × hours/day" or enter 168'),
      ];

  // 帮助 · 工资计算
  static String get guidePayTitle => t('工资计算', 'Pay calculator');
  static List<String> get guidePayDesc => [
        t('在「我的 → 支持者 → 支持者功能」打开工资计算（支持者专属），统计页顶部会出现本月预计工资入口',
            'Turn on Pay calculator under Me → Supporter → Supporter features (supporter-only); an entry appears at the top of Statistics'),
        t('支持月薪 / 时薪 / 日薪 / 计件；设置页每个分组下面有一句「对照工资条」的说明，顶部还有虚构示例对照',
            'Monthly, hourly, daily and piecework pay are supported; each settings group carries a payslip-matching hint and the top has a fictional worked example'),
        t('设置页顶部的「AI 填写助手」可先点「填写我的工资资料」填好资料模板（排班与口径会按当前排班、统计与工资设置自动带入，可修改；只存内存与剪贴板，不写入手机），再复制提示词和资料给 AI，把回答粘回来解析预览、逐项勾选后应用（App 本身不联网）',
            'AI setup helper at the top of Pay settings opens Fill my pay details to build a details template (schedule and conventions are filled from your current schedule, stats and pay settings and can be edited; kept in memory and clipboard only, never saved); then copy the prompt and details for an AI, paste the reply back, preview, tick the fields and apply (the app stays offline)'),
        t('奖金、按月补发 / 补扣、企业年金、其他税前扣除与加班费次月发放都在设置页里；工资页可每月单独设奖金 / 绩效与年终奖、发薪后对账，年视图有年度对账，右上角可导出 CSV',
            'Bonus, monthly back pay / deduction, enterprise annuity, other pre-tax deductions and next-month overtime live in Pay settings; the pay page lets you set a bonus / performance amount and year-end bonus per month and reconcile after payday, the year view has a yearly reconcile, and CSV exports from the top right'),
      ];

  static const String _salaryAiPromptZh = r'''你是「倒班助手Pro」的工资设置助手。请阅读我随后提供的工资条、个税 App 信息以及（如有）排班说明，帮我算出 App 里「工资计算」的设置。

规则（很重要）：
1. 只输出你有把握、且有依据的字段，每行一项 key=value，key 用下面列出的英文键。拿不准、本消息里没给的字段就整行省略，不要为了填满而写 0、false、150、200、300、21.75、165.33、8/2/0.5/12 这类占位默认值（下面示例里的数字都是虚构的，只是格式示意，不要照抄）。
2. 先写一段「说明：」开头的话（一两句，可多行），写清你的假设、每个工资条项目归到哪个字段、哪些字段因为缺信息没有输出；之后再输出 key=value 行。不要用表格。
3. 金额单位一律是元（可带两位小数）；百分比填数字（8 表示 8%）；工时填小时；天数填天；分钟填分钟；开关填 true 或 false。

输出时必须特别小心这些字段（没有把握就不要输出该行）：
- night 是「每班金额」，不是当月合计：必须用当月夜班津贴合计 ÷ 当月夜班班数换算；如果我没给当月夜班班数，不要输出 night，并写明需要我补充夜班班数。
- comprehensive（综合工时制）：只有我明确说了是综合工时，或你能用加班费验算出来时才写 true；不能确定就不要写（不要写 false）。
- monthStandardMode / monthStandardHours：只有 comprehensive=true 且知道公司口径时才写；综合工时按月标准常见「当月法定工作日 × 日标准工时」（monthStandardMode=statutoryWorkdays）或固定小时数（monthStandardMode=fixed 加 monthStandardHours）。
- overtimeBaseMode 与 overtimeBaseCustom：用「工资条加班费 ÷ 加班小时数 ÷ 倍率」与候选基数换算出的小时工资对比，能对上才写；没有加班小时数或对不上就不要写，并把疑问写进说明（overtimeBaseMode / overtimeBaseCustom 仅月薪制生效；日薪制的加班基数在设置页手填，不在这里输出。）
- taxSpecial（专项附加扣除）：只能来自个税 App 的专项附加扣除；绝不能把工资条上的「个人所得税」税额当成专项附加扣除；我没提供个税 App 专项附加信息就不要输出这一行（不要写 0）。
- breakMinutes（每班扣休息分钟）：不确定就不要写。
- 奖金按是否固定分流：每月固定 → bonus=金额（默认月度奖金）；当月浮动 / 绩效 / 一次性 → monthlyBonus=YYYY-MM:金额（只覆盖该月，不改默认 bonus）；补发 / 补扣仍用 monthAdjust。
- monthlyBonus=YYYY-MM:金额 可写多行，金额非负；0 是有效的覆盖值（表示该月没有奖金 / 绩效）。
- yearEndBonus=YYYY-MM:金额 是某月年终奖 / 十三薪（可写多行，金额非负），只在该月生效；不是每月固定项，不要写成 bonus 或 monthlyBonus。
- 社保 / 公积金比例：可由「个人扣款 ÷ 缴费基数」反推；基数不确定就不要写 socialBase，比例不能反推就不要写。
- 专项附加扣除、其他税前扣除、企业年金是三个不同的东西：taxSpecial=个税 App 专项附加扣除；taxOther=个税 App「本期其他扣除」里不含企业年金的部分（公务交通、通讯等，不扣现金）；annuity=企业年金个人部分（既扣现金也减税）。taxOther 与工资条里的某笔补贴金额相同是可能的，前提是工资条计入应税收入、个税 App 又把它列为其他扣除。
- monthAdjust=YYYY-MM:金额（正补发、负数补扣），可写多行；补发 / 补扣的月份要具体到工资条所属月份。
- templateId：只有我明确说用某套模板时才写（standard 标准月薪 / timed 工厂计时 / comprehensive 综合工时 / performance 绩效+津贴）；它只标记选中的模板，不会替我改金额或其他设置；拿不准就省略。
- employmentType：工厂计时模板的用工性质，none 未指定 / partTime 非全日制 / dispatch 劳务派遣 / gig 平台零工（劳务关系，个税按劳务报酬预扣）；不确定就不要写。
- shownItems：对照工资条勾选要显示的项，写成一行 JSON 数组，元素只能是 fixed 固定补贴 / bonus 月度奖金绩效 / allowance 月度补贴 / night 夜班津贴 / overtime 加班费 / hours 工时综合工时 / leave 请假扣款 / social 社保公积金 / tax 个税 / customAdd 自定义加项 / customDeduct 自定义减项 / monthAdjust 按月补发补扣；只在我说明了工资条有哪些项目或让你勾项时才写，不要猜。
- customAddItems / customDeductItems：每月固定的自定义加项 / 减项，写成一行 JSON 数组，如 customAddItems=[{"label":"岗位工资","amount":300}]；label 是名称、amount 单位元且必须大于 0；加项进应发并计税与社保基数，减项税后从到手扣、不减税；能归入 basic / fixed / allowance / otherAdd / otherDeduct 的项目不要放进自定义项。
- housingBase：单独手填的公积金基数（元）；与社保基数相同就不写。housingMin / housingMax 是公积金基数下限 / 上限（元），不确定就不写。
- yearEndTaxMode：年终奖个税口径，combined 并入综合所得 / separate 单独计税；只有我明确说明年终奖怎么计税时才写。
- taxMode：个税口径，wage 工资薪金累计预扣 / labor 劳务报酬预扣（平台零工 / 日结 / 劳务关系）；不确定就不要写。

App 的计算口径：
- 计薪方式 mode：monthly 月薪（按排班自动算）、hourly 时薪、daily 日薪、piece 计件。
- 月薪应发 = basic + fixed + 奖金（monthlyBonus 覆盖优先，否则默认 bonus）+ 年终奖 yearEndBonus + otherAllowance + otherAdd + 夜班津贴 + 加班费 + 补发 / 补扣 − 请假扣款 + 自定义加项 customAddItems 合计；otherDeduct 与自定义减项 customDeductItems 合计在税后扣。
- 小时工资 = 加班基数 ÷ monthPaidDays ÷ dailyStandardHours（默认 21.75 天、8 小时）。overtimeBaseMode：basic 只算 basic、basicPlusFixed 基本 + 固定补贴、custom 自定义 overtimeBaseCustom。
- 加班倍率：工作日超出日标准 rateWorkday（默认 150）、休息日 rateRest（默认 200）、法定节假日 rateHoliday（默认 300）；holidayTotalMode=false 表示法定当天另付 3 倍（当天工资照发），true 表示合计 3 倍（只补 200%）。
- 综合工时制 comprehensive=true：工作日与休息日工时合并，超过月标准工时的部分按工作日倍率；月标准工时用 monthStandardHours（默认 165.33 小时），或 monthStandardMode=statutoryWorkdays 按当月法定工作日 × dailyStandardHours 自动算。
- 每班扣休息 breakMinutes：从每个上班班次时长里先扣掉的用餐 / 休息分钟（12 小时班常见 30–90；工资条按满 12 小时计薪就填 0）。
- 夜班津贴 nightMode=perShift 按班（每班 night 元）或 perHour 按小时（每小时 night 元）。
- 请假扣款比例（百分数）：leaveAnnual 年假、leavePersonal 事假、leaveSick 病假、leaveOther 其他假；调休不扣工资。
- 社保公积金：socialEnabled=true 才扣个人部分；缴费基数 socialBaseMode=gross 按当月应发，或 manual 手动填 socialBase（工资条上养老、医疗、失业常按同一基数，可用「养老扣款 ÷ 养老比例」反推）；公积金基数默认跟随社保基数，与社保不同时用 housingBase 单独填（再夹 housingMin / housingMax）；比例 pension 养老、medical 医疗、unemployment 失业、housingFund 公积金（默认 8 / 2 / 0.5 / 12）；socialMin / socialMax 是社保基数上下限，不填为 0。
- 个税 taxEnabled=true 时按累计预扣估算：累计应纳税所得额 = 累计应发 − 5000 × 月数 − 社保公积金个人部分 −（专项附加扣除 taxSpecial + 其他税前扣除 taxOther + 企业年金 annuity）× 月数。taxPriorWithheld 是年初到开始用 App 之前已预扣的个税（不确定就省略）。taxMode=labor 时改按劳务报酬预扣（单月应发估算：≤800 元不扣、800–4000 元按（收入 − 800）× 20%、超过 4000 元按收入 × 80% 后适用 20% / 30% / 40%，不跨月累计）。yearEndTaxMode=separate 时年终奖 ÷ 12 定档单独计税、不并入综合所得累计；combined 时并入综合所得（默认）。
- 加班费次月发放 overtimeNextMonth=true：本月工资条里的加班费其实是上个月排班产生的（本月排班的加班下月发）。

可用的字段键（只输出有把握的）：
mode, basic, fixed, otherAllowance, bonus, monthlyBonus, otherAdd, otherDeduct, nightMode, night, hourly, daily, overtimeBaseMode, overtimeBaseCustom, rateWorkday, rateRest, rateHoliday, holidayTotalMode, dailyStandardHours, monthPaidDays, monthStandardHours, monthStandardMode, comprehensive, overtimeNextMonth, breakMinutes, leaveAnnual, leavePersonal, leaveSick, leaveOther, socialEnabled, socialBaseMode, socialBase, pension, medical, unemployment, housingFund, socialMin, socialMax, taxEnabled, taxSpecial, taxOther, annuity, taxPriorWithheld, monthAdjust, yearEndBonus, templateId, employmentType, shownItems, customAddItems, customDeductItems, housingBase, housingMin, housingMax, yearEndTaxMode, taxMode。

输出示例（数字为虚构，不要照抄）：
说明：假设岗位工资归入 basic；工龄津贴归入 fixed；通讯补贴归入 otherAllowance；……
basic=5000
fixed=300
overtimeBaseMode=basic
night=70
monthStandardMode=statutoryWorkdays
comprehensive=true
taxSpecial=1500
customAddItems=[{"label":"岗位津贴","amount":300}]
monthAdjust=2026-11:40
monthlyBonus=2026-11:800

写完请自查：如果我的消息里有本月上班班数、夜班班数、每班时长或加班小时数，请按你给出的设置验算加班费与应发合计是否与工资条一致；对不上就在说明里指出差在哪，并考虑省略拿不准的字段。不要输出模板默认值或你无法解释的数字。''';

  static const String _salaryAiPromptEn = r'''You are the pay-settings assistant for Shift Assistant Pro. Read the payslip, tax-app details and (if given) schedule notes I provide next and work out the values for the app's Pay calculator settings.

Rules (important):
1. Output only fields you are confident about and can justify from my data, one key=value per line using the English keys listed below. Omit any field that is uncertain or that I did not provide - do NOT fill the template with placeholder defaults such as 0, false, 150, 200, 300, 21.75, 165.33 or 8/2/0.5/12. The numbers in the example below are fictional format examples only; never copy them.
2. Start with a note beginning "Notes:" (one or two sentences, can span lines) explaining your assumptions, which payslip line went to which field, and which fields you omitted for lack of information; then output the key=value lines. No tables.
3. Amounts are in CNY (up to two decimals); percentages as numbers (8 means 8%); hours in hours; days in days; minutes in minutes; switches true or false.

Be especially careful with these fields (omit the line if unsure):
- night is the amount per night shift, not the monthly total: derive it as total night allowance in the month / number of night shifts; if I did not give the number of night shifts, omit night and say you need it.
- comprehensive: write true only if I said the company uses comprehensive working hours or you can prove it from the overtime pay; if unsure omit the line (do not write false).
- monthStandardMode / monthStandardHours: write only when comprehensive=true and the company rule is known; comprehensive monthly standard is often statutory workdays x daily hours (monthStandardMode=statutoryWorkdays) or a fixed number of hours (monthStandardMode=fixed plus monthStandardHours).
- overtimeBaseMode and overtimeBaseCustom: compare payslip overtime / overtime hours / multiplier with the hourly rate from each candidate base; write only if it matches, otherwise omit and mention the doubt in the notes. (overtimeBaseMode / overtimeBaseCustom apply to monthly pay only; the daily overtime base is entered in Settings and is not output here.)
- taxSpecial (special additional deductions): comes only from the tax app; never put the income-tax amount from the payslip into taxSpecial; if I did not provide tax-app special deductions, omit this line (do not write 0).
- breakMinutes: omit if unsure.
- Bonus routing: fixed every month -> bonus=amount (default monthly bonus); month-specific variable / performance / one-off -> monthlyBonus=YYYY-MM:amount (overrides that month only and leaves bonus unchanged); back pay / deduction still uses monthAdjust.
- monthlyBonus=YYYY-MM:amount may repeat for several months, amount >= 0; 0 is a valid override meaning no bonus / performance pay that month.
- yearEndBonus=YYYY-MM:amount is the year-end / 13th-month bonus for that month (may repeat, amount >= 0); it applies only to that month and is not a monthly item - do not write it as bonus or monthlyBonus.
- Social insurance / housing fund rates: derive from employee deduction / contribution base; omit socialBase if the base is unknown and omit a rate you cannot derive.
- taxSpecial, taxOther and annuity are different: taxSpecial = special additional deductions from the tax app; taxOther = the part of the tax app's "other deductions" excluding the enterprise annuity (business transport, phone allowance, etc. - not deducted in cash); annuity = the employee's enterprise annuity (deducted in cash and pre-tax). taxOther may equal a payslip allowance when that allowance is taxable income and also listed as other deduction in the tax app.
- monthAdjust=YYYY-MM:amount (positive back pay, negative deduction); can repeat for several months; use the month the payslip belongs to.
- templateId: write only when I explicitly say which template I use (standard / timed / comprehensive / performance); it only marks the chosen template and does not change my amounts or other settings; omit if unsure.
- employmentType: employment type for the factory hourly template - none / partTime / dispatch / gig (gig = platform/service relationship, tax withheld as labor remuneration); omit if unsure.
- shownItems: payslip items to show, as a one-line JSON array using only these ids: fixed (fixed add), bonus (monthly bonus/performance), allowance (monthly allowance), night (night pay), overtime (overtime), hours (hours / comprehensive hours), leave (leave deduction), social (social & housing fund), tax (income tax), customAdd (custom addition), customDeduct (custom deduction), monthAdjust (back pay/deduction); write only when I said what my payslip includes or asked to tick items; never guess.
- customAddItems / customDeductItems: fixed monthly custom additions / deductions, as a one-line JSON array such as customAddItems=[{"label":"post allowance","amount":300}]; label is the name and amount is in CNY and must be greater than 0; additions count toward gross, tax and the social base, while deductions come off net pay after tax and do not reduce taxable income; do not put items that fit basic / fixed / allowance / otherAdd / otherDeduct into custom items.
- housingBase: a separately entered housing fund base (CNY); omit if it equals the social insurance base. housingMin / housingMax are the housing fund base floor / cap (CNY); omit if unsure.
- yearEndTaxMode: how the year-end bonus is taxed - combined (default) or separate; write only when I clearly say how it is taxed.
- taxMode: income tax method - wage (cumulative salary withholding, default) or labor (labor remuneration withholding for gig / daily / service work); omit if unsure.

How the app calculates:
- Pay mode mode: monthly, hourly, daily, piece.
- Monthly gross = basic + fixed + bonus (or the month's monthlyBonus override) + year-end bonus (yearEndBonus) + otherAllowance + otherAdd + night allowance + overtime + back pay/deduction - leave deduction + customAddItems total; otherDeduct and customDeductItems total are deducted after tax.
- Hourly wage = overtime base / monthPaidDays / dailyStandardHours (default 21.75 days, 8 hours). overtimeBaseMode: basic = basic salary only, basicPlusFixed = basic + fixed allowance, custom = overtimeBaseCustom.
- Overtime multipliers: weekday hours beyond the daily standard rateWorkday (default 150), rest days rateRest (default 200), statutory holidays rateHoliday (default 300); holidayTotalMode=false pays 3x on top of the day's pay, true means 3x in total (only 2x extra).
- Comprehensive working hours comprehensive=true: weekday and rest-day hours are pooled; hours above the monthly standard use the weekday rate. Monthly standard is monthStandardHours (default 165.33 h), or monthStandardMode=statutoryWorkdays to use the month's statutory workdays x dailyStandardHours.
- breakMinutes: unpaid meal/rest minutes deducted from each working shift first (12-hour shifts often 30-90; use 0 if the payslip pays the full 12 h).
- Night allowance nightMode=perShift (night per shift) or perHour (night per hour).
- Leave deduction percentages: leaveAnnual, leavePersonal, leaveSick, leaveOther; time off in lieu does not deduct pay.
- Social insurance and housing fund: socialEnabled=true deducts the employee part; socialBaseMode=gross uses monthly gross or manual uses socialBase (pension, medical and unemployment often share one base; derive it as pension deduction / pension rate); the housing fund base follows the social base by default - when it differs, enter housingBase separately (then clamped by housingMin / housingMax); rates pension, medical, unemployment, housingFund (defaults 8 / 2 / 0.5 / 12); socialMin / socialMax floor and cap, omit or 0 if unknown.
- Income tax is estimated with cumulative withholding when taxEnabled=true: cumulative taxable = cumulative gross - 5000 x months - social/housing fund - (taxSpecial + taxOther + annuity) x months. taxPriorWithheld is tax already withheld earlier this year before using the app (omit if unsure). taxMode=labor switches to labor remuneration withholding (monthly gross: no withholding up to CNY 800; CNY 800-4,000 at (income - 800) x 20%; above CNY 4,000 at income x 80% taxed at 20% / 30% / 40%; no cross-month accumulation). yearEndTaxMode=separate taxes the year-end bonus separately using bonus / 12 to pick the bracket, outside comprehensive income; combined (default) includes it in comprehensive income.
- overtimeNextMonth=true: the overtime on this month's payslip comes from last month's schedule (this month's overtime is paid next month).

Accepted field keys (output only those you are sure about):
mode, basic, fixed, otherAllowance, bonus, monthlyBonus, otherAdd, otherDeduct, nightMode, night, hourly, daily, overtimeBaseMode, overtimeBaseCustom, rateWorkday, rateRest, rateHoliday, holidayTotalMode, dailyStandardHours, monthPaidDays, monthStandardHours, monthStandardMode, comprehensive, overtimeNextMonth, breakMinutes, leaveAnnual, leavePersonal, leaveSick, leaveOther, socialEnabled, socialBaseMode, socialBase, pension, medical, unemployment, housingFund, socialMin, socialMax, taxEnabled, taxSpecial, taxOther, annuity, taxPriorWithheld, monthAdjust, yearEndBonus, templateId, employmentType, shownItems, customAddItems, customDeductItems, housingBase, housingMin, housingMax, yearEndTaxMode, taxMode.

Example output (fictional numbers - never copy them):
Notes: assuming position salary goes to basic; seniority allowance goes to fixed; phone allowance goes to otherAllowance; ...
basic=5000
fixed=300
overtimeBaseMode=basic
night=70
monthStandardMode=statutoryWorkdays
comprehensive=true
taxSpecial=1500
customAddItems=[{"label":"post allowance","amount":300}]
monthAdjust=2026-11:40
monthlyBonus=2026-11:800

Before answering, check your own work: if my message includes the number of shifts worked this month, night shifts, shift length or overtime hours, recompute the overtime pay and gross with your settings and compare them with the payslip; if they do not match, say where in the notes and consider omitting fields you are unsure about. Never output placeholder defaults or numbers you cannot explain.''';
}

