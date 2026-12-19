// 叠加二期 P0-3：统计页的「统计范围」筛选条（全部 / 主方案 / 各叠加）。
//
// 夹具：主方案每天白班 12h（10 月 31 天 = 372h）；叠加夜班 12h 只在 10/1–10/15
// 生效（15 天 = 180h），其中 10/1 夜班请假 4h → 叠加实际 176h。
// 全部 = 372 + 176 = 548h；主方案 = 372h；叠加 = 176h。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/features/stats/stats_screen.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/fixed_clock.dart';

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

String _total(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('stats-total-hours'))).data!;

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() {
    L10n.locale = 'zh';
    overlayFeatureActive = false;
    supporterUnlockedMemory.value = false;
    const notifications =
        MethodChannel('dexterous.com/flutter/local_notifications');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(notifications, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(notifications, null));
  });

  tearDown(() {
    overlayFeatureActive = false;
    supporterUnlockedMemory.value = false;
  });

  testWidgets('统计范围筛选：全部 / 主方案 / 叠加各自算，停用叠加不出现', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kOverlaySchedulesKey: true,
    });
    overlayFeatureActive = true;
    supporterUnlockedMemory.value = true;

    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = AppRepository(db);
    final mainId = await repo.saveSchedule(
      name: '主方案',
      anchorDate: DateTime.utc(2026, 10, 1),
      classes: const [
        ShiftClass(
            name: '白班', abbr: '白', startMinute: 480, endMinute: 1200),
      ],
      cycle: const [0],
      makeCurrent: true,
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );
    final extraId = await repo.saveSchedule(
      name: '副方案',
      anchorDate: DateTime.utc(2026, 10, 1),
      classes: const [
        ShiftClass(
            name: '夜班',
            abbr: '夜',
            startMinute: 1200,
            endMinute: 480,
            isNight: true),
      ],
      cycle: const [0],
      makeCurrent: false,
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );
    final overlayId = await repo.addScheduleOverlay(
      scheduleId: extraId,
      label: '兼职',
      startDate: DateTime(2026, 10, 1),
      endDate: DateTime(2026, 10, 15),
    );
    final disabledSid = await repo.saveSchedule(
      name: '停用方案',
      anchorDate: DateTime.utc(2026, 10, 1),
      classes: const [
        ShiftClass(
            name: '中班', abbr: '中', startMinute: 720, endMinute: 1440),
      ],
      cycle: const [0],
      makeCurrent: false,
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );
    final disabledOverlay = await repo.addScheduleOverlay(
      scheduleId: disabledSid,
      label: '停用叠加',
      enabled: false,
    );
    await repo.setDayExtra(
        dayNumber(DateTime.utc(2026, 10, 1)), DayExtraKind.leave, 240,
        scheduleId: extraId);

    await tester.pumpWidget(ProviderScope(
      key: ValueKey(db),
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: StatsScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('stats-scope-bar')), findsOneWidget);
    expect(find.byKey(const Key('stats-scope-all')), findsOneWidget);
    expect(find.byKey(const Key('stats-scope-primary')), findsOneWidget);
    expect(find.byKey(Key('stats-scope-overlay-$overlayId')), findsOneWidget);
    expect(find.byKey(Key('stats-scope-overlay-$disabledOverlay')), findsNothing,
        reason: '停用的叠加不该出现在统计范围里');
    expect(find.text('停用叠加'), findsNothing);

    expect(_total(tester), L10n.durationText(548 * 60));
    expect(await repo.currentScheduleId(), mainId);

    await tester.tap(find.byKey(const Key('stats-scope-primary')));
    await tester.pumpAndSettle();
    expect(_total(tester), L10n.durationText(372 * 60));

    await tester.tap(find.byKey(Key('stats-scope-overlay-$overlayId')));
    await tester.pumpAndSettle();
    expect(_total(tester), L10n.durationText(176 * 60));

    await tester.tap(find.byKey(const Key('stats-scope-all')));
    await tester.pumpAndSettle();
    expect(_total(tester), L10n.durationText(548 * 60));

    await _dispose(tester);
  });
}
