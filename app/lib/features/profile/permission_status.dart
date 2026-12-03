// app/lib/features/profile/permission_status.dart
//
// 「我的 → 权限」的检测结果与行清单。
//
// 为什么要有这个文件：「我的」页现在只留一行摘要（N 项待开启），明细搬进
// `permission_screen.dart`。两处必须读**同一份**状态与**同一份**行清单 ——
// 各查一遍会走两轮原生通道，而且以后加一项权限只改一处、另一处就悄悄漏了
// （E19「同一算式只许一处」）。
//
// 厂商私有页（小米「后台弹出界面」、三星「休眠应用」、一加 OPPO「自启动」）
// 系统不提供查询接口，所以它们的 `enabled` 是 null：界面上永远显示「去查看」，
// 也只按机型摆出来。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../alarm/alarm_service.dart';

/// 一次检测的结果。字段与 `AlarmService` 的查询方法一一对应。
class PermissionStates {
  const PermissionStates({
    required this.notifications,
    required this.exactAlarms,
    required this.overlay,
    required this.fullScreenIntent,
    required this.battery,
    required this.miuiPage,
    required this.samsungPage,
    required this.colorOsPage,
  });

  final bool notifications;
  final bool exactAlarms;
  final bool overlay;
  final bool fullScreenIntent;
  final bool battery;

  /// 厂商私有页在这台机器上是否存在（不是「开没开」——那个读不到）。
  final bool miuiPage;
  final bool samsungPage;
  final bool colorOsPage;

  /// 能读到状态、且现在关着的项数。摘要行显示的就是它。
  int get pendingCount => [
        notifications,
        exactAlarms,
        overlay,
        fullScreenIntent,
        battery,
      ].where((on) => !on).length;

  /// 只能「去查看」的厂商**行**数（只在对应机型上非 0）。
  ///
  /// 按行数而不是按页数：小米那一页对应「后台弹出界面」「锁屏显示」两行，
  /// 摘要写「1 项建议检查」而整页里摆着两行，用户会以为数错了。
  int get advisoryCount =>
      (miuiPage ? 2 : 0) + (samsungPage ? 1 : 0) + (colorOsPage ? 1 : 0);

  static Future<PermissionStates> load() async {
    // 顺序与旧 `_PermissionCheck._refresh` 一字不差：先两条基础权限（同一个
    // 插件的两次查询），再逐项问设置通道。并发写会让失败路径变得难查，
    // 而这里一共 8 次本地调用，省不下可感知的时间。
    final (notif, exact) = await AlarmService.checkPermissions();
    final overlay = await AlarmService.checkOverlayPermission();
    final fsi = await AlarmService.checkFullScreenIntentPermission();
    final battery = await AlarmService.checkBatteryOptimization();
    final miui = await AlarmService.checkMiuiPermissionPage();
    final samsung = await AlarmService.checkSamsungBatteryPage();
    final colorOs = await AlarmService.checkColorOsStartupPage();
    return PermissionStates(
      notifications: notif,
      exactAlarms: exact,
      overlay: overlay,
      fullScreenIntent: fsi,
      battery: battery,
      miuiPage: miui,
      samsungPage: samsung,
      colorOsPage: colorOs,
    );
  }
}

/// 两处共享的状态源。从系统设置页回来时由各自页面的 `didChangeAppLifecycleState`
/// 调 `ref.invalidate` 重查（与旧 `_PermissionCheck` 同一个时机）。
final permissionStatesProvider =
    FutureProvider<PermissionStates>((ref) => PermissionStates.load());

/// 权限行属于哪一组（整页里的小节标题）。
enum PermissionGroup { basic, fullscreen, background }

/// 一行权限。`enabled == null` 表示系统读不到状态，只能「去查看」。
class PermissionEntry {
  const PermissionEntry({
    required this.group,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.actionLabel,
    required this.onOpen,
  });

  final PermissionGroup group;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool? enabled;

  /// `enabled == null` 时那颗胶囊的字（「去查看」）。
  final String actionLabel;

  /// 点胶囊（或整行）时执行的动作。调用方负责在完成后重查状态。
  final Future<void> Function() onOpen;
}

/// 把状态摊成一张行清单。顺序是**用户该处理的顺序**，与旧实现一致。
///
/// 清单是**全量**的（已开启的也在里面，副标题写「已开启」）—— 整页要靠它让用户
/// 确认「这一项到底开没开」；「我的」页的摘要再按 `enabled == false` 过滤出
/// 需要处理的那几行。
List<PermissionEntry> buildPermissionEntries(PermissionStates s) {
  final entries = <PermissionEntry>[
    PermissionEntry(
      group: PermissionGroup.basic,
      icon: s.notifications
          ? Icons.notifications_active_outlined
          : Icons.notifications_off_outlined,
      title: L10n.permNotif,
      subtitle: s.notifications ? L10n.enabled : L10n.permNotifOff,
      enabled: s.notifications,
      actionLabel: L10n.goEnable,
      onOpen: AlarmService.requestNotificationsPermission,
    ),
    PermissionEntry(
      group: PermissionGroup.basic,
      icon: s.exactAlarms ? Icons.alarm_on_outlined : Icons.alarm_off_outlined,
      title: L10n.permExact,
      subtitle: s.exactAlarms ? L10n.enabled : L10n.permExactOff,
      enabled: s.exactAlarms,
      actionLabel: L10n.goEnable,
      onOpen: AlarmService.requestExactAlarmsPermission,
    ),
    PermissionEntry(
      group: PermissionGroup.fullscreen,
      icon: Icons.aspect_ratio_outlined,
      title: L10n.permOverlay,
      subtitle: s.overlay ? L10n.enabled : L10n.permOverlayHint,
      enabled: s.overlay,
      actionLabel: L10n.goEnable,
      onOpen: AlarmService.openOverlaySettings,
    ),
    PermissionEntry(
      group: PermissionGroup.fullscreen,
      icon: Icons.fullscreen_outlined,
      title: L10n.permFsi,
      subtitle: s.fullScreenIntent ? L10n.enabled : L10n.permFsiHint,
      enabled: s.fullScreenIntent,
      actionLabel: L10n.goEnable,
      onOpen: AlarmService.openFullScreenIntentSettings,
    ),
    // 下面几行的 `enabled` 一律 null：系统不提供查询接口。
    if (s.miuiPage) ...[
      PermissionEntry(
        group: PermissionGroup.fullscreen,
        icon: Icons.open_in_new_outlined,
        title: L10n.permMiuiPopup,
        subtitle: L10n.permMiuiPopupHint,
        enabled: null,
        actionLabel: L10n.goCheck,
        onOpen: AlarmService.openMiuiPermissionPage,
      ),
      PermissionEntry(
        group: PermissionGroup.fullscreen,
        icon: Icons.screen_lock_portrait_outlined,
        title: L10n.permMiuiLockScreen,
        subtitle: L10n.permMiuiLockScreenHint,
        enabled: null,
        actionLabel: L10n.goCheck,
        onOpen: AlarmService.openMiuiPermissionPage,
      ),
    ],
    PermissionEntry(
      group: PermissionGroup.background,
      icon: Icons.power_settings_new_outlined,
      title: L10n.permAutoStart,
      subtitle: L10n.permAutoStartHint,
      enabled: null,
      actionLabel: L10n.goCheck,
      onOpen: AlarmService.openAppSettings,
    ),
    PermissionEntry(
      group: PermissionGroup.background,
      icon: Icons.battery_saver_outlined,
      title: L10n.permBattery,
      subtitle: s.battery ? L10n.enabled : L10n.permBatteryHint,
      enabled: s.battery,
      actionLabel: L10n.goEnable,
      onOpen: AlarmService.requestIgnoreBatteryOptimizations,
    ),
    if (s.samsungPage)
      PermissionEntry(
        group: PermissionGroup.background,
        icon: Icons.bedtime_outlined,
        title: L10n.permSamsungSleep,
        subtitle: L10n.permSamsungSleepHint,
        enabled: null,
        actionLabel: L10n.goCheck,
        onOpen: AlarmService.openSamsungBatteryPage,
      ),
    if (s.colorOsPage)
      PermissionEntry(
        group: PermissionGroup.background,
        icon: Icons.rocket_launch_outlined,
        title: L10n.permColorOsStartup,
        subtitle: L10n.permColorOsStartupHint,
        enabled: null,
        actionLabel: L10n.goCheck,
        onOpen: AlarmService.openColorOsStartupPage,
      ),
  ];
  return entries;
}

/// 整页里的分组标题。
String permissionGroupTitle(PermissionGroup group) => switch (group) {
      PermissionGroup.basic => L10n.permGroupBasic,
      PermissionGroup.fullscreen => L10n.permGroupFullscreen,
      PermissionGroup.background => L10n.permGroupBackground,
    };
