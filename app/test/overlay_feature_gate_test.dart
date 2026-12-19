// app/test/overlay_feature_gate_test.dart
//
// 支持者专属的「叠加排班表」开关：解锁 && 开关打开才生效；未解锁/关闭时
// 仓库不装配叠加；拨动开关落盘并立刻重排闹钟；支持者页的开关可操作。
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_switch.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;
import 'package:shiftassistantpro/features/profile/supporter_screen.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

void main() {
  setUp(() {
    L10n.locale = 'zh';
    overlayFeatureActive = false;
    supporterUnlockedMemory.value = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() {
    overlayFeatureActive = false;
    supporterUnlockedMemory.value = false;
  });

  test('overlayFeatureActive 只在「已解锁 && 开关打开」时为真，并同步全局与落盘',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kOverlaySchedulesKey: true,
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(appSettingsProvider.notifier);
    await pumpEventQueue();

    expect(container.read(appSettingsProvider).supporterUnlocked, isTrue);
    expect(container.read(appSettingsProvider).overlaySchedules, isTrue);
    expect(container.read(appSettingsProvider).overlayFeatureActive, isTrue);
    expect(container.read(overlayFeatureActiveProvider), isTrue);
    expect(overlayFeatureActive, isTrue);

    await notifier.setOverlaySchedules(false);
    expect(container.read(overlayFeatureActiveProvider), isFalse);
    expect(overlayFeatureActive, isFalse);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool(kOverlaySchedulesKey), isFalse,
        reason: '开关状态要落盘，下次冷启动还认得');

    // 未解锁时即便 prefs 里开关是 true 也不生效。
    SharedPreferences.setMockInitialValues(<String, Object>{
      kOverlaySchedulesKey: true,
    });
    final locked = ProviderContainer();
    addTearDown(locked.dispose);
    locked.read(appSettingsProvider.notifier);
    await pumpEventQueue();
    expect(locked.read(appSettingsProvider).overlaySchedules, isTrue);
    expect(locked.read(appSettingsProvider).overlayFeatureActive, isFalse);
    expect(locked.read(overlayFeatureActiveProvider), isFalse);
    expect(overlayFeatureActive, isFalse);

    // 解锁成功（内存通知）后立即生效。
    await unlockSupporter();
    expect(locked.read(appSettingsProvider).supporterUnlocked, isTrue);
    expect(locked.read(overlayFeatureActiveProvider), isTrue);
    expect(overlayFeatureActive, isTrue);

    // 清空重置回到默认：开关复位、支持者记录保留。
    locked.read(appSettingsProvider.notifier).resetToDefaults(
        supporterUnlocked: true);
    expect(locked.read(appSettingsProvider).overlaySchedules, isFalse);
    expect(locked.read(appSettingsProvider).overlayFeatureActive, isFalse);
    expect(locked.read(appSettingsProvider).supporterUnlocked, isTrue);
    expect(overlayFeatureActive, isFalse);
  });

  testWidgets('支持者页的叠加排班表开关：默认关，拨动落盘并触发重排', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
    });
    final calls = <String, int>{};
    const settings = MethodChannel('com.daoban.shiftassistantpro/settings');
    const notifications =
        MethodChannel('dexterous.com/flutter/local_notifications');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(settings, (call) async {
      calls[call.method] = (calls[call.method] ?? 0) + 1;
      return null;
    });
    messenger.setMockMethodCallHandler(notifications, (call) async => null);
    addTearDown(() {
      messenger.setMockMethodCallHandler(settings, null);
      messenger.setMockMethodCallHandler(notifications, null);
    });

    final raw = sqlite3.sqlite3.openInMemory();
    final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
    addTearDown(db.close);
    final repo = AppRepository(db);
    await tester.pumpWidget(ProviderScope(
      overrides: [appRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: SupporterScreen()),
    ));
    await tester.pumpAndSettle();

    final switchFinder = find.byKey(const Key('supporter-overlay-switch'));
    await tester.scrollUntilVisible(switchFinder, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.widget<GlassSwitch>(switchFinder).value, isFalse);
    expect(find.text(L10n.supporterOverlaySchedulesHintOff), findsOneWidget);

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();

    expect(tester.widget<GlassSwitch>(switchFinder).value, isTrue);
    expect(find.text(L10n.supporterOverlaySchedulesHintOn), findsOneWidget);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool(kOverlaySchedulesKey), isTrue);
    expect(overlayFeatureActive, isTrue);
    expect(calls['reconcileNativeAlarms'] ?? 0, greaterThan(0),
        reason: '打开功能开关会改变哪几天有哪些班次，原生闹钟必须立刻重排');
  });
}
