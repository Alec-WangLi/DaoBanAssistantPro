// app/test/app_font_size_test.dart
//
// **字号 = min(1.5, 系统字号倍率 × App 字号档)**（D13，批次 4b）。
//
// 批次 4b 之前根部 `MediaQuery` 把平台 `textScaler` 整个换掉（系统 2.0 不变）；
// 现在尊重系统字号，总倍率统一夹到 `AppSizes.fontScaleMax`（1.5×），图标同比例。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/app.dart';
import 'package:shiftassistantpro/core/app_info.dart';
import 'package:shiftassistantpro/core/app_sizes.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/features/home/home_shell.dart';
import 'package:shiftassistantpro/state/app_settings.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

import '../tool/visual/visual_harness.dart';

Future<void> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues(<String, Object>{
    'language': 'zh',
    'onboarded': true, // 首启引导会盖住整屏
    'lastSeenVersion': appVersion, // 「版本更新」弹窗同理
  });
  stubPluginChannels();

  final db = AppDatabase.forTesting(
      NativeDatabase.opened(sqlite3.sqlite3.openInMemory()));
  addTearDown(db.close);

  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[databaseProvider.overrideWithValue(db)],
    child: const ShiftAssistantApp(),
  ));
  // 有界推进：主壳里一直有东西在调度下一帧，`pumpAndSettle` 会等到超时。
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

/// 收尾：主动拆树，并推一下时钟让 drift 取消查询流时排的零时长定时器真的跑掉。
Future<void> _disposeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

AppSettingsNotifier _notifier(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(HomeShell)),
            listen: false)
        .read(appSettingsProvider.notifier);

BuildContext _ctx(WidgetTester tester) =>
    tester.element(find.byType(HomeShell));

void main() {
  setUpAll(() async {
    await initializeDateFormatting('zh');
    await ensureVisualFonts();
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() => L10n.locale = 'zh');
  tearDown(useStandardGlassTier);

  test('四档的倍率与上限常量', () {
    expect(AppFontSize.small.scale, 0.9);
    expect(AppFontSize.standard.scale, 1.0);
    expect(AppFontSize.large.scale, 1.1);
    expect(AppFontSize.extraLarge.scale, 1.2);
    expect(AppSizes.fontScaleMax, 1.5);
    // 公式：min(1.5, 系统 × App 档)，不设下限（尊重系统调小）。
    expect(AppFontSize.standard.effectiveScale(0.8), closeTo(0.8, 1e-9));
    expect(AppFontSize.small.effectiveScale(1.0), closeTo(0.9, 1e-9));
    expect(AppFontSize.large.effectiveScale(1.2), closeTo(1.32, 1e-9));
    expect(AppFontSize.extraLarge.effectiveScale(1.25), closeTo(1.5, 1e-9));
    expect(AppFontSize.extraLarge.effectiveScale(2.0), 1.5);
  });

  testWidgets('拨「大」：根部 textScaler 变成 1.1', (tester) async {
    await _pumpApp(tester);
    expect(MediaQuery.textScalerOf(_ctx(tester)).scale(14), closeTo(14, 0.01),
        reason: '默认是「标准」× 系统 1.0');

    await _notifier(tester).setFontSize(AppFontSize.large);
    await tester.pump();
    expect(MediaQuery.textScalerOf(_ctx(tester)).scale(14),
        closeTo(14 * 1.1, 0.01));

    await _disposeApp(tester);
  });

  testWidgets('系统字号 × App 档：系统 1.5 夹到 1.5，系统 2.0 仍夹到 1.5', (tester) async {
    for (final double system in <double>[1.5, 2.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = system;
      await _pumpApp(tester);
      expect(MediaQuery.textScalerOf(_ctx(tester)).scale(14),
          closeTo(14 * AppSizes.fontScaleMax, 0.01),
          reason: '系统 $system × 标准 = min(1.5, $system) = 1.5');
      await _notifier(tester).setFontSize(AppFontSize.extraLarge);
      await tester.pump();
      expect(MediaQuery.textScalerOf(_ctx(tester)).scale(14),
          closeTo(14 * AppSizes.fontScaleMax, 0.01),
          reason: '系统 $system × 特大 > 1.5 → 夹到 1.5');
      await _disposeApp(tester);
    }
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });

  testWidgets('系统字号 0.8 × 标准 = 0.8（尊重系统调小）', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 0.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpApp(tester);
    expect(MediaQuery.textScalerOf(_ctx(tester)).scale(14),
        closeTo(14 * 0.8, 0.01));
    await _disposeApp(tester);
  });

  // ── 工装那一侧 ──
  //
  // 工装根（`VisualApp`）与 App 根走同一条 D13 公式；平台字号现在参与计算（带上限）。
  testWidgets('工装给「特大」+平台 2.0：按公式夹到 1.5', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    setUpVisualPrefs();

    final db = await makeVisualDatabase();
    addTearDown(db.close);
    await pumpScreen(
      tester,
      home: const CalendarScreen(),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
      size: const Size(360, 780),
      fontSize: AppFontSize.extraLarge,
    );
    expect(
      MediaQuery.textScalerOf(tester.element(find.byType(CalendarScreen)))
          .scale(14),
      closeTo(14 * AppSizes.fontScaleMax, 0.01),
      reason: '平台 2.0 × 特大 1.2 = 2.4 → 夹到 1.5',
    );
    await teardownVisual(tester);
  });
}
