// app/test/overlay_management_test.dart
//
// 排班管理页的「叠加排班表」：功能开关关闭时整节不出现；打开后能添加、
// 停用/启用、改名、删除，并且每次都重排闹钟。
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_dialog.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/calendar/schedule_management_screen.dart';
import 'package:shiftassistantpro/features/calendar/shift_color_picker.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

Future<AppDatabase> _seedDb() async {
  final raw = sqlite3.sqlite3.openInMemory();
  final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  addTearDown(db.close);
  final repo = AppRepository(db);
  await repo.saveSchedule(
    name: '主方案',
    anchorDate: DateTime.utc(2026, 1, 1),
    classes: const [
      ShiftClass(
          name: '白班',
          abbr: '白',
          startMinute: 8 * 60,
          endMinute: 20 * 60,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 7 * 60)]),
    ],
    cycle: const [0],
    makeCurrent: true,
    teamCount: 1,
    teamNames: const ['我'],
    teamOffsets: const [0],
  );
  await repo.saveSchedule(
    name: '副方案',
    anchorDate: DateTime.utc(2026, 1, 1),
    classes: const [
      ShiftClass(
          name: '夜班',
          abbr: '夜',
          startMinute: 20 * 60,
          endMinute: 8 * 60,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 19 * 60)]),
    ],
    cycle: const [0],
    makeCurrent: false,
    teamCount: 1,
    teamNames: const ['我'],
    teamOffsets: const [0],
  );
  return db;
}

void main() {
  late Map<String, int> calls;

  setUpAll(() async {
    await initializeDateFormatting('zh');
    await initializeDateFormatting('en');
  });

  setUp(() {
    L10n.locale = 'zh';
    overlayFeatureActive = false;
    supporterUnlockedMemory.value = false;
    calls = <String, int>{};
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

  Future<void> pumpScreen(WidgetTester tester, AppDatabase db) async {
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: ScheduleManagementScreen()),
    ));
    await tester.pumpAndSettle();
  }

  // drift 取消查询流时排的零时长定时器要真的跑掉，否则框架报
  // 「A Timer is still pending…」（与现有排班管理页用例同一套）。
  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  }

  testWidgets('未解锁 / 开关关闭时：叠加排班表一节不出现', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
    });
    final db = await _seedDb();
    await pumpScreen(tester, db);
    expect(find.text(L10n.overlaySchedulesTitle), findsNothing);
    expect(find.byKey(const Key('overlay-add-button')), findsNothing);
    await dispose(tester);
  });

  testWidgets('已解锁并打开开关：添加、停用、改名、删除都落库并重排闹钟',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kOverlaySchedulesKey: true,
    });
    final db = await _seedDb();
    final repo = AppRepository(db);
    await pumpScreen(tester, db);

    expect(overlayFeatureActive, isTrue);
    expect(find.text(L10n.overlaySchedulesTitle), findsOneWidget);
    final addFinder = find.byKey(const Key('overlay-add-button'));
    expect(addFinder, findsOneWidget);

    // 添加：默认挑「副方案」（不是当前主方案），填展示名后保存。
    await tester.ensureVisible(addFinder);
    await tester.pumpAndSettle();
    await tester.tap(addFinder);
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byType(GlassDialog),
            matching: find.text(L10n.overlayEditorAddTitle)),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(GlassDialog), matching: find.text('副方案')),
        findsOneWidget,
        reason: '默认选项要避开当前主方案，否则叠在自身上等于没叠');
    await tester.enterText(
        find.byKey(const Key('overlay-label-field')), '兼职');
    await tester.pumpAndSettle();
    calls.clear();
    await tester.tap(find.byKey(const Key('overlay-save-button')));
    await tester.pumpAndSettle();

    var rows = await repo.listScheduleOverlays();
    expect(rows, hasLength(1));
    expect(rows.single.label, '兼职');
    final schedules = await repo.listSchedules();
    final extra = schedules.firstWhere((s) => s.name == '副方案');
    expect(rows.single.scheduleId, extra.id);
    expect(find.text('兼职'), findsOneWidget);
    expect(calls['reconcileNativeAlarms'] ?? 0, greaterThan(0));

    // 停用开关。
    final overlayId = rows.single.id;
    final switchFinder = find.byKey(Key('overlay-switch-$overlayId'));
    await tester.ensureVisible(switchFinder);
    await tester.pumpAndSettle();
    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    rows = await repo.listScheduleOverlays();
    expect(rows.single.enabled, isFalse);
    expect(find.text(L10n.overlayDisabled, findRichText: true), findsNothing,
        reason: '副标题是组合文本（含日期），靠库里的 enabled 断言状态就够了');

    // 点名编辑：改展示名。
    await tester.tap(find.text('兼职'));
    await tester.pumpAndSettle();
    expect(find.text(L10n.overlayEditorEditTitle), findsOneWidget);
    await tester.enterText(
        find.byKey(const Key('overlay-label-field')), '副业');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('overlay-save-button')));
    await tester.pumpAndSettle();
    rows = await repo.listScheduleOverlays();
    expect(rows.single.label, '副业');
    expect(rows.single.enabled, isFalse, reason: '改名不能顺手把停用状态打开');
    expect(find.text('副业'), findsOneWidget);

    // 删除：询问确认；取消应留在编辑弹窗并保留刚改的内容。
    await tester.tap(find.text('副业'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('overlay-label-field')), '副业改名');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('overlay-delete-button')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.deleteOverlayTitle), findsOneWidget);
    expect(find.text(L10n.deleteOverlayContent('副业改名')), findsOneWidget);
    await tester.tap(find.byKey(const Key('overlay-delete-cancel')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.deleteOverlayTitle), findsNothing);
    expect(find.text(L10n.overlayEditorEditTitle), findsOneWidget,
        reason: '取消删除确认后应回到编辑弹窗，而不是退回管理页');
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('overlay-label-field')))
            .controller!
            .text,
        '副业改名',
        reason: '取消删除确认不应丢失编辑弹窗里的内容');
    expect(await repo.listScheduleOverlays(), hasLength(1),
        reason: '取消删除不能落库');
    await tester.tap(find.byKey(const Key('overlay-delete-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('overlay-delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.overlayEditorEditTitle), findsNothing);
    expect(await repo.listScheduleOverlays(), isEmpty);
    expect(find.text('副业'), findsNothing);
    expect(find.byKey(const Key('overlay-add-button')), findsOneWidget);
    await dispose(tester);
  });

  testWidgets('编辑叠加可改绑方案，上下移改变顺序并重排闹钟', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kOverlaySchedulesKey: true,
    });
    final db = await _seedDb();
    final repo = AppRepository(db);
    final main = (await repo.listSchedules())
        .firstWhere((s) => s.name == '主方案');
    final extraA = (await repo.listSchedules())
        .firstWhere((s) => s.name == '副方案');
    final extraB = await repo.saveSchedule(
      name: '副方案B',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
            name: '中班', abbr: '中', startMinute: 12 * 60, endMinute: 24 * 60),
      ],
      cycle: const [0],
      makeCurrent: false,
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );
    final a = await repo.addScheduleOverlay(scheduleId: extraA.id, label: '兼职A');
    final b = await repo.addScheduleOverlay(scheduleId: extraB, label: '兼职B');
    await pumpScreen(tester, db);
    expect(find.text('兼职A'), findsOneWidget);
    expect(find.text('兼职B'), findsOneWidget);

    // 下移 / 上移：顺序立刻落库并重排闹钟。
    calls.clear();
    await tester.tap(find.byKey(Key('overlay-up-$b')));
    await tester.pumpAndSettle();
    var rows = await repo.listScheduleOverlays();
    expect(rows.map((r) => r.id).toList(), [b, a]);
    expect(rows.map((r) => r.sortOrder).toList(), [0, 1]);
    expect(calls['reconcileNativeAlarms'] ?? 0, greaterThan(0),
        reason: '顺序决定槽位与原生闹钟 id，移完必须重排');
    // 已经到顶的「上移」按钮禁用。
    final upB = tester.widget<IconButton>(find.byKey(Key('overlay-up-$b')));
    expect(upB.onPressed, isNull);

    calls.clear();
    await tester.tap(find.byKey(Key('overlay-down-$b')));
    await tester.pumpAndSettle();
    rows = await repo.listScheduleOverlays();
    expect(rows.map((r) => r.id).toList(), [a, b]);
    expect(rows.map((r) => r.sortOrder).toList(), [0, 1]);
    expect(calls['reconcileNativeAlarms'] ?? 0, greaterThan(0));

    // 点开「兼职A」重选排班表为主方案并保存：改绑真的写入库。
    await tester.tap(find.text('兼职A'));
    await tester.pumpAndSettle();
    expect(find.text(L10n.overlayEditorEditTitle), findsOneWidget);
    await tester.tap(find.byKey(const Key('overlay-schedule-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, '主方案').last);
    await tester.pumpAndSettle();
    calls.clear();
    await tester.tap(find.byKey(const Key('overlay-save-button')));
    await tester.pumpAndSettle();

    rows = await repo.listScheduleOverlays();
    final rowA = rows.firstWhere((r) => r.id == a);
    expect(rowA.scheduleId, main.id);
    expect(rowA.label, '兼职A');
    expect(rows.firstWhere((r) => r.id == b).scheduleId, extraB);
    expect(calls['reconcileNativeAlarms'] ?? 0, greaterThan(0));
    await dispose(tester);
  });

  testWidgets('叠加编辑弹窗点标识色：取色层标题用「标识色」而不是「班次颜色」',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kOverlaySchedulesKey: true,
    });
    final db = await _seedDb();
    await pumpScreen(tester, db);

    final addFinder = find.byKey(const Key('overlay-add-button'));
    await tester.ensureVisible(addFinder);
    await tester.pumpAndSettle();
    await tester.tap(addFinder);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('overlay-color-row')));
    await tester.pumpAndSettle();

    expect(find.byType(ShiftColorPickerBody), findsOneWidget);
    expect(tester.widget<ShiftColorPickerBody>(find.byType(ShiftColorPickerBody)).title,
        L10n.overlayColorLabel);
    expect(find.text(L10n.shiftColor), findsNothing,
        reason: '这是叠加的标识色，不是班次颜色');
    await tester.tapAt(const Offset(4, 4)); // 点外面收起取色层
    await tester.pumpAndSettle();
    await dispose(tester);
  });
}
