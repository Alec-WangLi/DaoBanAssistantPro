// 手动临时加一班的日历界面链路：信息卡 → 调整班次弹层「临时加一班」→ 弹窗保存 →
// 信息卡出现 slot 4 那一行并可再次点开编辑 / 删除；功能开关关闭时入口不出现。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/calendar_test_support.dart';
import 'support/fixed_clock.dart';

String _line(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.byKey(key)).textSpan!.toPlainText();

void main() {
  useFixedNow();
  late Map<String, int> calls;

  setUpAll(() async {
    await initializeDateFormatting('zh');
    await initializeDateFormatting('en');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() {
    L10n.locale = 'zh';
    overlayFeatureActive = false;
    supporterUnlockedMemory.value = false;
    calls = <String, int>{};
    SharedPreferences.setMockInitialValues({});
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
  });

  tearDown(() {
    overlayFeatureActive = false;
    supporterUnlockedMemory.value = false;
  });

  Future<void> enableOverlayFeature() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kOverlaySchedulesKey: true,
    });
  }

  testWidgets('从「调整班次」弹层临时加一班：落库、重排闹钟、信息卡出现临时那一轨',
      (tester) async {
    await enableOverlayFeature();
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    expect(overlayFeatureActive, isTrue, reason: '前置：支持者叠加开关已打开');
    final repo = AppRepository(db);
    final day = dayNumber(kAnchor);

    await tester.tap(find.byKey(const Key('info-card-shift-entry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shift-override-manual')), findsOneWidget);
    expect(find.text(L10n.manualShiftAdd), findsOneWidget);

    calls.clear();
    await tester.tap(find.byKey(const Key('shift-override-manual')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.manualShiftAdd), findsOneWidget,
        reason: '接着弹出「临时加一班」编辑框');
    await tester.enterText(
        find.byKey(const Key('manual-shift-name')), '临时支援');
    await tester.enterText(find.byKey(const Key('manual-shift-abbr')), '支');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manual-shift-save')));
    await tester.pumpAndSettle();

    final saved = (await repo.listManualShifts())[day];
    expect(saved, isNotNull);
    expect(saved!.name, '临时支援');
    expect(saved.abbr, '支');
    expect(saved.startMinute, 8 * 60);
    expect(saved.endMinute, 16 * 60);
    expect(saved.alarmStart, isTrue);
    expect(saved.alarmEnd, isFalse);
    expect(calls['reconcileNativeAlarms'] ?? 0, greaterThan(0),
        reason: '临时班次会新增闹钟，保存后必须重排');

    expect(find.byKey(const Key('info-card-shift-entry-4')), findsOneWidget);
    final line = _line(tester, const Key('info-card-shift-line-4'));
    expect(line, contains(L10n.manualLaneLabel));
    expect(line, contains('临时支援'));
    await disposeCalendar(tester);
  });

  testWidgets('点临时那一轨直接进编辑弹窗：改名 / 开结束提醒 / 删除（带确认）',
      (tester) async {
    await enableOverlayFeature();
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    final repo = AppRepository(db);
    final day = dayNumber(kAnchor);
    await repo.saveManualShift(ManualShift(
      day: day,
      name: '临时支援',
      abbr: '支',
      startMinute: 8 * 60,
      endMinute: 16 * 60,
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('info-card-shift-entry-4')), findsOneWidget);

    await tester.tap(find.byKey(const Key('info-card-shift-entry-4')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.adjustShift), findsNothing,
        reason: '临时轨不经过「调整班次」弹层');
    expect(find.text(L10n.manualShiftEdit), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('manual-shift-name')), '临时替班');
    await tester.tap(find.byKey(const Key('manual-shift-alarm-end')));
    await tester.pumpAndSettle();
    calls.clear();
    await tester.tap(find.byKey(const Key('manual-shift-save')));
    await tester.pumpAndSettle();

    final edited = (await repo.listManualShifts())[day]!;
    expect(edited.name, '临时替班');
    expect(edited.alarmStart, isTrue);
    expect(edited.alarmEnd, isTrue);
    expect(calls['reconcileNativeAlarms'] ?? 0, greaterThan(0));
    expect(_line(tester, const Key('info-card-shift-line-4')),
        contains('临时替班'));

    // 删除：先弹确认框（写明移除范围）—— 取消应留在编辑弹窗，确认才落库。
    await tester.tap(find.byKey(const Key('info-card-shift-entry-4')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manual-shift-delete')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.deleteManualShiftTitle), findsOneWidget);
    await tester.tap(find.byKey(const Key('manual-shift-delete-cancel')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.deleteManualShiftTitle), findsNothing);
    expect(find.text(L10n.manualShiftEdit), findsOneWidget,
        reason: '取消删除确认后应回到编辑弹窗，而不是退回日历');
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('manual-shift-name')))
            .controller!
            .text,
        '临时替班',
        reason: '取消删除确认不应丢失编辑弹窗里的内容');
    expect(await repo.listManualShifts(), hasLength(1),
        reason: '取消删除不能落库');

    await tester.tap(find.byKey(const Key('manual-shift-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manual-shift-delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.manualShiftEdit), findsNothing);
    expect(await repo.listManualShifts(), isEmpty);
    expect(find.byKey(const Key('info-card-shift-entry-4')), findsNothing);
    await disposeCalendar(tester);
  });

  testWidgets('功能开关关闭时：「调整班次」弹层里没有临时加一班入口', (tester) async {
    final db = await pumpCalendar(tester, 'day_night_rest_rest');
    expect(overlayFeatureActive, isFalse);
    // 库里即便残留临时班次，关着开关也不装配进链。
    await AppRepository(db).saveManualShift(ManualShift(
      day: dayNumber(kAnchor),
      name: '残留',
      startMinute: 8 * 60,
      endMinute: 16 * 60,
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('info-card-shift-entry-4')), findsNothing);

    await tester.tap(find.byKey(const Key('info-card-shift-entry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shift-override-manual')), findsNothing);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    await disposeCalendar(tester);
  });
}
