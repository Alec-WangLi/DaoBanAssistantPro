// app/test/salary_feature_gate_test.dart
//
// 支持者专属的「工资计算」开关：解锁 && 开关打开才生效；默认关；配置与逐日
// 覆盖的 JSON 落盘并容错；关闭不清配置；清空重置复位；支持者页有开关与入口行。
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_switch.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_model.dart';
import 'package:shiftassistantpro/features/profile/supporter_screen.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

void main() {
  setUp(() {
    L10n.locale = 'zh';
    salaryFeatureActive = false;
    supporterUnlockedMemory.value = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() {
    salaryFeatureActive = false;
    supporterUnlockedMemory.value = false;
  });

  test('salaryFeatureActive 只在「已解锁 && 开关打开」时为真，并同步全局与落盘',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(appSettingsProvider.notifier);
    await pumpEventQueue();

    expect(container.read(appSettingsProvider).salaryEnabled, isTrue);
    expect(container.read(appSettingsProvider).salaryFeatureActive, isTrue);
    expect(container.read(salaryFeatureActiveProvider), isTrue);
    expect(salaryFeatureActive, isTrue);

    // 关掉开关不清配置。
    await notifier.setSalaryConfigJson('{"mode":"monthly","basicCents":435000}');
    await notifier.setSalaryDayOverridesJson('{"29999":"workday"}');
    await notifier.setSalaryEnabled(false);
    expect(container.read(salaryFeatureActiveProvider), isFalse);
    expect(salaryFeatureActive, isFalse);
    expect(container.read(appSettingsProvider).salaryConfigJson, isNotEmpty,
        reason: '关掉开关只是不显示，配置要留着');
    expect(container.read(appSettingsProvider).salaryDayOverridesJson,
        isNotEmpty);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool(kSalaryEnabledKey), isFalse);
    expect(sp.getString(kSalaryConfigKey), isNotEmpty);

    // 未解锁时即便 prefs 里开关是 true 也不生效。
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSalaryEnabledKey: true,
    });
    final locked = ProviderContainer();
    addTearDown(locked.dispose);
    locked.read(appSettingsProvider.notifier);
    await pumpEventQueue();
    expect(locked.read(appSettingsProvider).salaryEnabled, isTrue);
    expect(locked.read(appSettingsProvider).salaryFeatureActive, isFalse);
    expect(locked.read(salaryFeatureActiveProvider), isFalse);
    expect(salaryFeatureActive, isFalse);

    // 解锁成功（内存通知）后立即生效。
    await unlockSupporter();
    expect(locked.read(appSettingsProvider).supporterUnlocked, isTrue);
    expect(locked.read(salaryFeatureActiveProvider), isTrue);
    expect(salaryFeatureActive, isTrue);

    // 清空重置回到默认：开关与配置复位、支持者记录保留。
    locked.read(appSettingsProvider.notifier).resetToDefaults(
        supporterUnlocked: true);
    expect(locked.read(appSettingsProvider).salaryEnabled, isFalse);
    expect(locked.read(appSettingsProvider).salaryConfigJson, isEmpty);
    expect(locked.read(appSettingsProvider).salaryDayOverridesJson, isEmpty);
    expect(locked.read(salaryFeatureActiveProvider), isFalse);
    expect(locked.read(appSettingsProvider).supporterUnlocked, isTrue);
  });

  test('默认关：只有解锁没有开关时不生效', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(appSettingsProvider.notifier);
    await pumpEventQueue();
    expect(container.read(appSettingsProvider).salaryFeatureActive, isFalse);
    expect(container.read(salaryFeatureActiveProvider), isFalse);
    expect(salaryFeatureActive, isFalse);
  });

  test('parseSalaryConfig / 逐日覆盖 JSON 容错', () {
    expect(parseSalaryConfig('').isConfigured, isFalse);
    expect(parseSalaryConfig('not json').isConfigured, isFalse);
    final cfg = parseSalaryConfig('{"mode":"hourly","hourlyRateCents":3000}');
    expect(cfg.mode, SalaryPayMode.hourly);
    expect(cfg.hourlyRateCents, 3000);
    expect(salaryDayOverridesFromJson(''), isEmpty);
    expect(salaryDayOverridesFromJson('oops'), isEmpty);
    final ov = salaryDayOverridesFromJson(
        '{"20000":"restday","100":"workday","bad":"nope"}');
    expect(ov.length, 2);
    expect(ov[20000], SalaryDayKind.restday);
    expect(ov[100], SalaryDayKind.workday);
    expect(salaryDayOverridesToJson(ov), '{"100":"workday","20000":"restday"}');
  });

  testWidgets('支持者页的工资计算开关：默认关，拨动落盘并出现入口行', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
    });
    const settings = MethodChannel('com.daoban.shiftassistantpro/settings');
    const notifications =
        MethodChannel('dexterous.com/flutter/local_notifications');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(settings, (call) async => null);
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

    final switchFinder = find.byKey(const Key('supporter-salary-switch'));
    await tester.scrollUntilVisible(switchFinder, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.widget<GlassSwitch>(switchFinder).value, isFalse);
    expect(find.text(L10n.salarySupporterHintOff), findsOneWidget);
    expect(find.byKey(const Key('supporter-salary-open')), findsNothing,
        reason: '关着的时候不显示入口行');

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();

    expect(tester.widget<GlassSwitch>(switchFinder).value, isTrue);
    expect(find.text(L10n.salarySupporterHintOn), findsOneWidget);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool(kSalaryEnabledKey), isTrue);
    expect(salaryFeatureActive, isTrue);
    expect(find.byKey(const Key('supporter-salary-open')), findsOneWidget,
        reason: '打开后出现「打开工资计算」入口行');
  });
}
