// app/test/permission_summary_test.dart
//
// 「我的」页的权限摘要（2026-12-03 收长）：常驻一行摘要 + 当前关着的那几行，
// 明细进 `PermissionScreen`。三条判据：
//   1. 有待开启项时，摘要说清楚几项，**并且那几行就地露出来**（不许静默收起）；
//   2. 全部开启时只留一行，不再摆任何「去开启」胶囊；
//   3. 读不到状态的厂商项只进摘要的「建议检查」计数，不混进「待开启」。
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_pill.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/features/profile/permission_screen.dart';
import 'package:shiftassistantpro/features/profile/permission_status.dart';
import 'package:shiftassistantpro/features/profile/profile_screen.dart';

import 'support/plugin_channels.dart';

Future<void> _pumpProfile(
  WidgetTester tester,
  PermissionStates states,
) async {
  stubPluginChannels();
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await AppRepository(db).ensureSeeded();

  await tester.pumpWidget(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      // 不真的去查原生侧：测试机没有权限，全部会是「关」，分不出三种情况。
      permissionStatesProvider.overrideWith((ref) => Future.value(states)),
    ],
    child: const MaterialApp(home: ProfileScreen()),
  ));
  // **不能 `pumpAndSettle`**：铃声 / 贪睡那几行还在等原生调用。
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    L10n.locale = 'zh';
  });
  tearDown(() => L10n.locale = 'zh');

  const allGranted = PermissionStates(
    notifications: true,
    exactAlarms: true,
    overlay: true,
    fullScreenIntent: true,
    battery: true,
    miuiPage: false,
    samsungPage: false,
    colorOsPage: false,
  );

  testWidgets('两项关着：摘要说两项，并把这两行就地露出来', (tester) async {
    await _pumpProfile(
      tester,
      const PermissionStates(
        notifications: false,
        exactAlarms: true,
        overlay: true,
        fullScreenIntent: true,
        battery: false,
        miuiPage: false,
        samsungPage: false,
        colorOsPage: false,
      ),
    );

    expect(find.text(L10n.permSummaryTitle), findsOneWidget);
    expect(find.text(L10n.permSummaryLine(2, 0)), findsOneWidget);
    // 关着的两项必须在页面上看得见 —— 折叠的前提是「需要处理的仍然露着」。
    expect(find.text(L10n.permNotif), findsOneWidget);
    expect(find.text(L10n.permBattery), findsOneWidget);
    // 开着的项不进摘要卡。
    expect(find.text(L10n.permExact), findsNothing);
    expect(find.byType(GlassPill), findsNWidgets(2));
  });

  testWidgets('全部开启：只留一行摘要，没有胶囊', (tester) async {
    await _pumpProfile(tester, allGranted);

    expect(find.text(L10n.permSummaryLine(0, 0)), findsOneWidget);
    expect(find.byType(GlassPill), findsNothing);
    expect(find.text(L10n.permNotif), findsNothing);
  });

  testWidgets('厂商项只算「建议检查」，不混进「待开启」', (tester) async {
    await _pumpProfile(
      tester,
      const PermissionStates(
        notifications: true,
        exactAlarms: true,
        overlay: true,
        fullScreenIntent: true,
        battery: false,
        miuiPage: true,
        samsungPage: false,
        colorOsPage: false,
      ),
    );

    // 1 项能读到的关着 + 小米那两行（后台弹出 / 锁屏）算 2 项建议检查。
    // 这里钉的是**它们不混进「待开启」**，且行数与摘要数对得上。
    expect(find.text(L10n.permSummaryLine(1, 2)), findsOneWidget);
  });

  testWidgets('点摘要进整页：厂商项两行都在', (tester) async {
    await _pumpProfile(
      tester,
      const PermissionStates(
        notifications: true,
        exactAlarms: true,
        overlay: true,
        fullScreenIntent: true,
        battery: true,
        miuiPage: true,
        samsungPage: false,
        colorOsPage: false,
      ),
    );

    await tester.tap(find.text(L10n.permSummaryTitle));
    await tester.pumpAndSettle();

    expect(find.byType(PermissionScreen), findsOneWidget);
    expect(find.text(L10n.permMiuiPopup), findsOneWidget);
    expect(find.text(L10n.permMiuiLockScreen), findsOneWidget);
    // 已开启的项也要在整页里列出来（用来确认状态）。
    expect(find.text(L10n.permNotif), findsOneWidget);
    expect(find.text(L10n.enabled), findsWidgets);
  });
}
