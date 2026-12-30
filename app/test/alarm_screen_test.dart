// app/test/alarm_screen_test.dart
//
// 闹钟页（`AlarmScreen`）的界面行为。
//
// **这一页此前一条测试都没有** —— 于是「按第一条判那天响没响」那个错口径活了
// 一整轮：首条已响、后面还有时（早餐闹钟响过、午休还等着），整行会被「响过的
// 自动隐藏」一起藏掉，连那一行的「按天关闹钟」开关也跟着没了。独立审查才抓到，
// v0.9.3 修的。判据本身现在抽成纯函数（`hasPendingShiftAlarm`，见
// `shift_alarm_decision_test.dart`）；**这一套测它在页面上的落点与渲染**。
//
// 页面里有个 `Timer.periodic(1min)`（让刚响过的闹钟自动消失），所以
// **不能 `pumpAndSettle`** —— 逐帧推进，与 `todo_dialog_test` 同一套做法。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/clock.dart';
import 'package:shiftassistantpro/core/layout.dart';
import 'package:shiftassistantpro/core/widgets/glass_button.dart';
import 'package:shiftassistantpro/core/widgets/glass_delete_button.dart';
import 'package:shiftassistantpro/core/widgets/glass_switch.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/alarm/alarm_screen.dart';
import 'package:shiftassistantpro/features/alarm/alarm_service.dart'
    show nextOnceDate;
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

import 'support/fixed_clock.dart';

/// 有界推进若干帧（不能用 `pumpAndSettle`：页面自己有个 1 分钟的周期定时器）。
Future<void> _settle(WidgetTester tester, {int frames = 20}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

/// 收尾：主动拆树，并让 drift 取消查询流时排的零时长定时器真的跑掉。
Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

/// 挂一套只有一个班次的方案并打开闹钟页；[alarms] 就是这个班次的闹钟。
Future<AppDatabase> _pumpAlarmScreen(
  WidgetTester tester, {
  required String name,
  required int startMinute,
  required int endMinute,
  required List<ShiftAlarm> alarms,
  Size size = const Size(420, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final raw = sqlite3.sqlite3.openInMemory();
  final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  addTearDown(db.close);

  await AppRepository(db).saveSchedule(
    name: '测试方案',
    anchorDate: dateOnly(kAnchor),
    classes: [
      ShiftClass(
        name: name,
        abbr: '·',
        startMinute: startMinute,
        endMinute: endMinute,
        color: 0xFF7A5CFF,
        alarmEnabled: true,
        alarms: alarms,
      ),
    ],
    cycle: const [0], // 每天都是这个班次 —— 断言任意一天都拿得到
    makeCurrent: true,
    teamCount: 1,
    teamNames: const ['我'],
    teamOffsets: const [0],
  );

  await tester.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: const MaterialApp(home: AlarmScreen()),
  ));
  await _settle(tester);
  return db;
}

/// 主方案（白班 07:00）+ 叠加轨（夜班 19:00），并打开叠加功能。
Future<AppDatabase> _pumpOverlayAlarmScreen(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final raw = sqlite3.sqlite3.openInMemory();
  final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  addTearDown(db.close);
  final repo = AppRepository(db);
  await repo.saveSchedule(
    name: '主方案',
    anchorDate: dateOnly(kAnchor),
    classes: const [
      ShiftClass(
        name: '白班',
        abbr: '白',
        startMinute: 8 * 60,
        endMinute: 20 * 60,
        color: 0xFF4C8DFF,
        alarmEnabled: true,
        alarms: [ShiftAlarm(minute: 7 * 60, label: '主闹钟')],
      ),
    ],
    cycle: const [0],
    makeCurrent: true,
    teamCount: 1,
    teamNames: const ['我'],
    teamOffsets: const [0],
  );
  final extraId = await repo.saveSchedule(
    name: '副方案',
    anchorDate: dateOnly(kAnchor),
    classes: const [
      ShiftClass(
        name: '夜班',
        abbr: '夜',
        startMinute: 20 * 60,
        endMinute: 8 * 60,
        color: 0xFF7A5CFF,
        alarmEnabled: true,
        alarms: [ShiftAlarm(minute: 19 * 60, label: '副闹钟')],
      ),
    ],
    cycle: const [0],
    makeCurrent: false,
    teamCount: 1,
    teamNames: const ['我'],
    teamOffsets: const [0],
  );
  await repo.addScheduleOverlay(scheduleId: extraId, label: '兼职');

  overlayFeatureActive = true;
  addTearDown(() => overlayFeatureActive = false);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      overlayFeatureActiveProvider.overrideWithValue(true),
    ],
    child: const MaterialApp(home: AlarmScreen()),
  ));
  await _settle(tester);
  return db;
}

/// 把插件通道挂上空实现（与 `todo_dialog_test` 同一件事：没人接的通道调用
/// 永远不会完成，页面上的开关一说重排就会卡住）。
void _stubPluginChannels() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final channel in const [
    'dexterous.com/flutter/local_notifications',
    'com.daoban.shiftassistantpro/settings',
  ]) {
    messenger.setMockMethodCallHandler(
        MethodChannel(channel), (call) async => null);
  }
}

/// 某天的行（`AlarmScreen` 给每行挂了 `alarm-day-row-<天数>`）。
Finder _dayRow(DateTime date) =>
    find.byKey(Key('alarm-day-row-${dayNumber(date)}'));

/// 某天行里第 [k] 条闹钟的块（时间是它，下面那行「前一天」也是它）。
Finder _alarmBlock(DateTime date, int k) =>
    find.byKey(Key('alarm-block-${dayNumber(date)}-$k'));

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() {
    L10n.locale = 'zh';
    SharedPreferences.setMockInitialValues({});
    _stubPluginChannels();
  });

  // 取「今天 + 2 天」那一行：零点班的两条闹钟（23:00 前一天 / 03:00 当天）在这个
  // 日期上**无论测试几点跑都还没到**，断言因此与当前时刻无关。
  testWidgets('一个班次两条闹钟：同一天两行都列出来', (tester) async {
    await _pumpAlarmScreen(
      tester,
      name: '零点班',
      startMinute: 0,
      endMinute: 8 * 60, // 00:00–08:00
      alarms: const [
        ShiftAlarm(minute: 23 * 60, label: '起床'), // 落在上班前一天
        ShiftAlarm(minute: 3 * 60, label: '补觉'), // 落在班次当天
      ],
    );

    final date = dateOnly(kAnchor).add(const Duration(days: 2));
    expect(_dayRow(date), findsOneWidget);

    // 两条各自成一行（时间 + 名字）
    expect(find.descendant(of: _alarmBlock(date, 0), matching: find.text('23:00 起床')),
        findsOneWidget);
    expect(
        find.descendant(
            of: _alarmBlock(date, 1), matching: find.text('03:00 补觉')),
        findsOneWidget);

    await _dispose(tester);
  });

  // v0.8.9 的教训 + 多闹钟的坑：**「前一天」必须跟着各自那条走**，而且只能出现在
  // 该出现的那条下面（零点班的 23:00 是前一天、班中的 03:00 是当天）。
  testWidgets('「前一天」只跟在落在前一天的那条下面', (tester) async {
    await _pumpAlarmScreen(
      tester,
      name: '零点班',
      startMinute: 0,
      endMinute: 8 * 60,
      alarms: const [
        ShiftAlarm(minute: 23 * 60, label: '起床'), // 前一天
        ShiftAlarm(minute: 3 * 60, label: '补觉'), // 当天
      ],
    );

    final date = dateOnly(kAnchor).add(const Duration(days: 2));
    expect(find.descendant(of: _alarmBlock(date, 0), matching: find.text(L10n.prevDay)),
        findsOneWidget, reason: '23:00 晚于 00:00 上班钟点、又在窗口外 → 前一天');
    expect(find.descendant(of: _alarmBlock(date, 1), matching: find.text(L10n.prevDay)),
        findsNothing, reason: '03:00 落在值班窗口内 → 当天，不许跟着上一条一起标');

    await _dispose(tester);
  });

  // v0.9.3 修的那条（独立审查抓出来的）：**首条已响、后面还有时，整行不能藏**。
  // 用 24 小时值班的形状，所以两条闹钟都锚在**当天**；
  // 第一条取「一分钟前」（已响）、第二条取「五分钟后」（还等着）。
  //
  // ⚠️ **「现在」必须钉死。** 原来这里读 `DateTime.now()`，于是每天
  // 23:55–23:59 必红：那个钟点 + 5 分钟已经跨到次日 00:0x，而 24 小时值班把闹钟
  // 锚在**当天**，「五分钟后」那个时刻于是成了「今天已经过去」⇒
  // `hasPendingShiftAlarm`（`alarm_service.dart:235`）判「没有待响」⇒
  // `alarm_screen.dart:99` 整行 continue 掉 ⇒ 行没了、`alarm-day-row-*` 找不到。
  // 审查 2026-11-05 23:56 撞上（一天约 0.35% 的窗口），00:01 同一份代码就绿了。
  // 锚点取 `kAnchor`（2026-10-15）往后 9 小时 —— 09:00 前后，离午夜足够远。
  testWidgets('首条已响、后面还有 → 那一行仍然在（连已响的那条也还列着）',
      (tester) async {
    final DateTime now = kAnchor.add(const Duration(hours: 9));
    appNow = () => now;
    addTearDown(() => appNow = DateTime.now);
    final rung = (now.subtract(const Duration(minutes: 1)).hour * 60) +
        now.subtract(const Duration(minutes: 1)).minute;
    final pending = (now.add(const Duration(minutes: 5)).hour * 60) +
        now.add(const Duration(minutes: 5)).minute;

    await _pumpAlarmScreen(
      tester,
      name: '值班',
      startMinute: 8 * 60,
      endMinute: 32 * 60, // 24 小时值班：任何钟点都落在窗口内 → 都是当天
      alarms: [
        ShiftAlarm(minute: rung), // 序号 0：已经响过
        ShiftAlarm(minute: pending), // 序号 1：还等着
      ],
    );

    final today = dateOnly(now);
    expect(_dayRow(today), findsOneWidget,
        reason: '只看第一条的话，这条（已响）会把整行连它的开关一起藏掉');
    // 已响那条也仍然列着（整行是「这一天的闹钟」，不是「还没响的闹钟」）
    expect(find.descendant(of: _alarmBlock(today, 0), matching: find.text(_fmtClock(rung))),
        findsOneWidget);
    expect(
        find.descendant(
            of: _alarmBlock(today, 1), matching: find.text(_fmtClock(pending))),
        findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('英文界面：那一行不露出中文', (tester) async {
    // **界面测试切语言要种偏好，不能只改 `L10n.locale`** —— 页面 watch 的
    // `appSettingsProvider` 会从 SharedPreferences 读回 `language` 再写一次
    // `L10n.locale`，空的偏好就是 'zh'。（纯函数测试没有这层，直接改静态即可，
    // 比如 `shift_alarm_decision_test` 里那组。）
    SharedPreferences.setMockInitialValues({'language': 'en'});
    L10n.locale = 'en';
    await _pumpAlarmScreen(
      tester,
      name: 'Midnight shift',
      startMinute: 0,
      endMinute: 8 * 60,
      alarms: const [ShiftAlarm(minute: 23 * 60)],
    );

    final date = dateOnly(kAnchor).add(const Duration(days: 2));
    expect(find.descendant(of: _alarmBlock(date, 0), matching: find.text(L10n.prevDay)),
        findsOneWidget);
    expect(find.text('前一天'), findsNothing, reason: '英文界面不该出现中文标记');

    await _dispose(tester);
  });

  // 用户 2026-12-16 真机截图：同一天有主轨 + 叠加轨时，只有第一行有开关，
  // 叠加轨那一行挂的是占位空盒，看起来「叠加班次的闹钟没有开关」。修成每一轨
  // 每一行各有独立开关：主轨写 `ShiftAlarmOverrides`，叠加轨写
  // `ShiftOverlayAlarmOverrides`（按 overlayId + 天），互不影响，摘要也跟着变。
  testWidgets('叠加轨每一行都有自己的按天开关，互不影响且摘要同步', (tester) async {
    final db = await _pumpOverlayAlarmScreen(tester);
    final repo = AppRepository(db);
    final overlay = (await repo.listScheduleOverlays()).single;
    final overlayId = overlay.id;
    final date = dateOnly(kAnchor);
    final day = dayNumber(date);

    final primaryRow = find.byKey(Key('alarm-day-row-$day'));
    final overlayRow = find.byKey(Key('alarm-day-row-$day-s1'));
    expect(primaryRow, findsOneWidget);
    expect(overlayRow, findsOneWidget);
    final primarySwitch =
        find.descendant(of: primaryRow, matching: find.byType(GlassSwitch));
    final overlaySwitch =
        find.descendant(of: overlayRow, matching: find.byType(GlassSwitch));
    expect(primarySwitch, findsOneWidget);
    expect(overlaySwitch, findsOneWidget,
        reason: '叠加轨每一行也必须有自己的开关');
    expect(tester.widget<GlassSwitch>(primarySwitch).value, isTrue);
    expect(tester.widget<GlassSwitch>(overlaySwitch).value, isTrue);
    expect(find.textContaining('今天 07:00'), findsOneWidget);

    // 关叠加轨：只写叠加覆盖表，主轨开关和摘要（仍是 07:00）都不受影响。
    await tester.tap(overlaySwitch);
    await _settle(tester, frames: 30);
    expect(await repo.listOverlayAlarmOverrides(), {
      overlayId: {day: false},
    });
    expect(await repo.listShiftAlarmOverrides(), isEmpty);
    expect(tester.widget<GlassSwitch>(overlaySwitch).value, isFalse);
    expect(tester.widget<GlassSwitch>(primarySwitch).value, isTrue);
    expect(find.textContaining('今天 07:00'), findsOneWidget);

    // 再关主轨：只写主轨按天表，两轨当天都关 → 摘要跳到明天主轨。
    await tester.tap(primarySwitch);
    await _settle(tester, frames: 30);
    expect(await repo.listShiftAlarmOverrides(), {day: false});
    expect(await repo.listOverlayAlarmOverrides(), {
      overlayId: {day: false},
    });
    expect(tester.widget<GlassSwitch>(primarySwitch).value, isFalse);
    expect(find.textContaining('明天 07:00'), findsOneWidget,
        reason: '两轨当天都关掉后，摘要不能还停在今天');

    // 只把叠加轨开回来：摘要取今天 19:00 的叠加轨，主轨仍关着。
    await tester.tap(overlaySwitch);
    await _settle(tester, frames: 30);
    expect((await repo.listOverlayAlarmOverrides())[overlayId]![day], isTrue);
    expect(await repo.listShiftAlarmOverrides(), {day: false});
    expect(tester.widget<GlassSwitch>(overlaySwitch).value, isTrue);
    expect(tester.widget<GlassSwitch>(primarySwitch).value, isFalse);
    expect(find.textContaining('今天 19:00'), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('手动临时班次：slot 4 行有独立开关，关掉写回记录并让摘要跳过',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kOverlaySchedulesKey: true,
    });
    final db = await _pumpAlarmScreen(
      tester,
      name: '白班',
      startMinute: 8 * 60,
      endMinute: 20 * 60,
      alarms: const [ShiftAlarm(minute: 7 * 60, label: '主闹钟')],
    );
    final repo = AppRepository(db);
    final date = dateOnly(kAnchor);
    final day = dayNumber(date);
    await repo.saveManualShift(ManualShift(
      day: day,
      name: '临时支援',
      abbr: '支',
      startMinute: 9 * 60,
      endMinute: 17 * 60,
      alarmStart: true,
      alarmEnd: true,
    ));
    await _settle(tester, frames: 30);

    final manualRow = find.byKey(Key('alarm-day-row-$day-s4'));
    expect(manualRow, findsOneWidget);
    expect(find.textContaining(L10n.manualLaneLabel), findsWidgets);
    expect(find.textContaining('临时支援'), findsWidgets);
    expect(find.byKey(Key('alarm-block-$day-s4-0')), findsOneWidget);
    expect(find.byKey(Key('alarm-block-$day-s4-1')), findsOneWidget);

    final manualSwitch =
        find.descendant(of: manualRow, matching: find.byType(GlassSwitch));
    expect(tester.widget<GlassSwitch>(manualSwitch).value, isTrue);

    // 关掉临时轨：写回该条记录的 alarmEnabled，不写主轨按天覆盖表；摘要仍是主轨 07:00。
    await tester.tap(manualSwitch);
    await _settle(tester, frames: 30);
    expect((await repo.listManualShifts())[day]?.alarmEnabled, isFalse);
    expect(await repo.listShiftAlarmOverrides(), isEmpty);
    expect(tester.widget<GlassSwitch>(manualSwitch).value, isFalse);
    expect(find.textContaining('今天 07:00'), findsOneWidget);

    // 再开回来：摘要取更早的临时轨 09:00。主轨 07:00 仍更早 —— 关掉主轨看临时轨。
    await tester.tap(manualSwitch);
    await _settle(tester, frames: 30);
    expect((await repo.listManualShifts())[day]?.alarmEnabled, isTrue);
    final primaryRow = find.byKey(Key('alarm-day-row-$day'));
    final primarySwitch =
        find.descendant(of: primaryRow, matching: find.byType(GlassSwitch));
    await tester.tap(primarySwitch);
    await _settle(tester, frames: 30);
    expect(await repo.listShiftAlarmOverrides(), {day: false});
    expect(find.textContaining('今天 09:00'), findsOneWidget,
        reason: '主轨关掉后，摘要应落到临时轨 09:00 而不是跳过临时轨');

    await _dispose(tester);
  });

  // ── 自定义闹钟：新建的默认值（v0.9.6） ──
  //
  // 默认从「每天」改成「一次性」：新建自定义闹钟十有八九就是「响这一次」，响过
  // 之后由 `deleteExpiredOnceAlarms` 收走，用户不必自己回来删。
  //
  // **但只改那一个默认值会造出一类排不出去的闹钟**：时间默认此刻、日期默认今天，
  // 两个默认叠在一起，触发时刻在按下「添加」之前就已经过去了，而一次性闹钟的排定
  // 判据是 `fire.isAfter(now)` —— 不排，下次进这一页还会被删掉。所以日期一律取
  // 「下一次出现」（`nextOnceDate`，边界在 `once_alarm_date_test.dart` 里逐条钉死）。
  // 下面这两条合起来才算数：一条盯默认值，一条盯「写库的那天在将来」。

  testWidgets('新建闹钟：默认「一次性」，日期行直接就在', (tester) async {
    await _pumpAlarmScreen(
      tester,
      name: '早班',
      startMinute: 8 * 60,
      endMinute: 16 * 60,
      alarms: const [], // 不留班次闹钟行，页面只剩自定义闹钟这一段
    );

    await tester.tap(find.text(L10n.newAlarm));
    await _settle(tester);

    // 日期行只在重复类型是「一次性」时才画（`_showAlarmDialog` 里的
    // `if (repeatType == 0)`），所以「它在」== 默认就是一次性。默认是「每天」的
    // 那几版里，这一行要手动点一下「一次性」才出现。
    expect(find.text(L10n.date), findsOneWidget,
        reason: '默认不是「一次性」的话，日期这一行根本不会画');
    expect(find.text(L10n.once), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('新建闹钟：什么都不动直接「添加」，存下来的是将来那一刻', (tester) async {
    final db = await _pumpAlarmScreen(
      tester,
      name: '早班',
      startMinute: 8 * 60,
      endMinute: 16 * 60,
      alarms: const [],
    );

    await tester.tap(find.text(L10n.newAlarm));
    await _settle(tester);
    await tester.tap(find.text(L10n.add));
    await _settle(tester);

    final alarms = await AppRepository(db).listCustomAlarms();
    expect(alarms, hasLength(1));
    final a = alarms.single;
    expect(a.repeatType, 0, reason: '新建的默认重复类型该是一次性');

    // 默认钟点与默认日期必须是**同一个时钟**上的两个分量。原先钟点读的是
    // `TimeOfDay.now()`（真实时钟），日期读 `dateOnly(appNow())`：两个时钟一旦
    // 不同步，落点就总在「此刻」之后，下面那条顺延断言会变成碰运气 —— 真跑起来
    // 还常常是绿的，等于什么都没验。
    expect(a.hour * 60 + a.minute, appNow().hour * 60 + appNow().minute,
        reason: '新建闹钟的默认钟点该是 appNow() 的钟点（${appNow()}），'
            '不是真实时钟的钟点');

    // 前置断言：先证明这一条**每次都在验顺延**。存下来的钟点与锚点同一个时刻，
    // `nextOnceDate` 就只能走「今天这一支已过 → 顺延一天」。
    final rolled = nextOnceDate(
        now: appNow(), chosen: dateOnly(appNow()), hour: a.hour, minute: a.minute);
    expect(rolled, isNot(dateOnly(appNow())),
        reason: '这条没验到顺延：默认钟点（${a.hour}:${a.minute}）落在锚点'
            '（${appNow()}）之后，`nextOnceDate` 走了「今天还没到」那一支，'
            '「已过 → 顺延一天」根本没走到');

    final od = a.onceDate!;
    expect(dateOnly(od), dateOnly(rolled),
        reason: '卡上写的日期必须等于 nextOnceDate 算出来的那天');
    final fire = DateTime(od.year, od.month, od.day, a.hour, a.minute);
    expect(fire.isAfter(appNow()), isTrue,
        reason: '一次性的触发时刻落在过去 = 这一条排不出去、也不会响，'
            '下次进闹钟页还会被 deleteExpiredOnceAlarms 删掉 —— '
            '新建时的默认时间就是此刻，所以这一条必须靠日期顺延兜住');

    await _dispose(tester);
  });

  testWidgets('未来 30 天没有班次闹钟时：自定义闹钟提到上半屏', (tester) async {
    final db = await _pumpAlarmScreen(
      tester,
      name: '早班',
      startMinute: 8 * 60,
      endMinute: 16 * 60,
      alarms: const [], // 没有班次闹钟
      size: const Size(360, 780),
    );
    await AppRepository(db)
        .addCustomAlarm(hour: 7, minute: 30, repeatType: 1, title: '早起');
    await _settle(tester);

    final shiftEmpty = find.byKey(const Key('alarm-shift-empty'));
    expect(shiftEmpty, findsOneWidget);
    final emptyRect = tester.getRect(shiftEmpty);
    final customTitle = tester.getRect(find.text(L10n.customAlarms));
    final customTile = tester.getRect(find.text('07:30  早起'));

    expect(emptyRect.height, lessThan(140),
        reason: '空态只能占自己的自然高度，不能再用 Expanded 撑满上半屏');
    expect(customTitle.top, lessThan(300),
        reason: '班次闹钟为空时自定义闹钟应紧跟着提到上半屏（实际 ${customTitle.top}）');
    expect(customTitle.top - emptyRect.bottom, lessThan(40),
        reason: '空态与自定义小节之间只该留正常间距');
    expect(customTile.top, lessThan(380),
        reason: '自定义闹钟第一行也应落在上半屏，而不是被空态挤到屏幕中部');

    await _dispose(tester);
  });

  testWidgets('编辑一条「每天」的闹钟：不被新默认值盖成一次性', (tester) async {
    final db = await _pumpAlarmScreen(
      tester,
      name: '早班',
      startMinute: 8 * 60,
      endMinute: 16 * 60,
      alarms: const [],
    );
    await AppRepository(db).addCustomAlarm(hour: 7, minute: 30, repeatType: 1);
    await _settle(tester);

    await tester.tap(find.text(L10n.daily));
    await _settle(tester);

    expect(find.text(L10n.date), findsNothing,
        reason: '编辑既有闹钟要读它自己存的类型；默认值只在新建时说话');

    await _dispose(tester);
  });

  // 与待办页同一个毛病（2026-10-01 用户报的是待办，这里是同一处的另一半）：
  // 底部那条「新建 / 测试」按钮条是 **floatingActionButton**、悬浮在页面最下面
  // 那段列表（自定义闹钟）之上，而删除键也贴右边 —— 闹钟一多，最后一行就被压住。
  //
  // 判据同样是**几何 + 命中测试**：只看「列表 padding 是多少」换个写法就失效。
  testWidgets('自定义闹钟建很多条时：最后一行的删除键不被底部按钮条挡住',
      (tester) async {
    final db = await _pumpAlarmScreen(
      tester,
      name: '早班',
      startMinute: 8 * 60,
      endMinute: 16 * 60,
      alarms: const [],
    );
    // 条数要真的撑破那段列表的视口（少了他就滚不动，这条用例会变成永远为真的空话）。
    for (var i = 0; i < 16; i++) {
      await AppRepository(db).addCustomAlarm(hour: 6, minute: i, repeatType: 1);
    }
    await _settle(tester);

    // 滚到底：自定义闹钟那段是页面上**最后**一个列表。
    await tester.drag(find.byType(ListView).last, const Offset(0, -8000));
    await _settle(tester);

    final barTop =
        tester.getRect(find.widgetWithText(GlassButton, L10n.newAlarm)).top;
    final buttons = find.byType(GlassDeleteButton);
    final last = tester.getRect(buttons.last);

    expect(last.bottom, lessThanOrEqualTo(barTop),
        reason: '最后一行那颗删除键的底边（${last.bottom}）应当在按钮条的顶边'
            '（$barTop）之上 —— 被压住就点不到了');

    final hit = tester.hitTestOnBinding(last.center);
    expect(hit.path.any((e) => e.target == tester.renderObject(buttons.last)),
        isTrue,
        reason: '删除键的中心得真的打得中 —— 被按钮条盖住时命中的是按钮条');

    await _dispose(tester);
  });

  testWidgets('宽屏下底部按钮条跟着 720 的内容栏走，手机上位置不变', (tester) async {
    // 与待办页那颗 FAB 同一处毛病：正文限宽 720 居中，而按钮条原来按**整屏宽**铺满，
    // 在最右边那两台按钮孤零零地挂在屏幕两端（1280 的图上看得一清二楚）。
    Future<void> pump(WidgetTester tester, Size size) => _pumpAlarmScreen(
          tester,
          name: '早班',
          startMinute: 8 * 60,
          endMinute: 16 * 60,
          alarms: const [],
          size: size,
        );

    // ① 手机：与从前逐像素同一条（左缘 16、宽 = 屏宽 − 32）。
    await pump(tester, const Size(420, 1400));
    final phone = tester.getRect(find.byKey(const Key('alarm-action-bar')));
    expect(phone.left, closeTo(16, 0.5));
    expect(phone.width, closeTo(420 - 32, 0.5));
    await _dispose(tester);

    // ② 1280：内容栏是 [280, 1000]，按钮条在它里面再各留 16 → [296, 984]。
    await pump(tester, const Size(1280, 900));
    final wide = tester.getRect(find.byKey(const Key('alarm-action-bar')));
    expect(wide.left, closeTo((1280 - AppLayout.maxContentWidth) / 2 + 16, 0.5));
    expect(wide.width, closeTo(AppLayout.maxContentWidth - 32, 0.5));
    await _dispose(tester);
  });

  // ── 横屏双排（v0.14.10）────────────────────────────────────────────
  //
  // 用户 2026-12-02 在工作机（360×780，横过来 780×360）上报的：单列版式把
  // 288dp 的可用高分给两段列表各 71dp，下面那段还带着 160dp 的按钮条留白，
  // 自定义闹钟实际一个字都露不出来。

  testWidgets('横屏（780×360）双排：两段列表并排，入口收进标题行', (tester) async {
    await _pumpAlarmScreen(
      tester,
      name: '早班',
      startMinute: 8 * 60,
      endMinute: 16 * 60,
      alarms: const [ShiftAlarm(minute: 7 * 60, label: '出门')],
      size: const Size(780, 360),
    );

    final upcoming = tester.getRect(find.text(L10n.upcoming30));
    final custom = tester.getRect(find.text(L10n.customAlarms));

    // 「双排」最直接的可测形态：两个小节标题在**同一行**、一左一右。
    expect(upcoming.top, closeTo(custom.top, 1.0),
        reason: '两列的小节标题必须在同一行（单列时是上下排）');
    expect(upcoming.left, lessThan(custom.left));

    // 底部按钮条不再画 —— 它横跨两列、在 288dp 的可用高里要占掉 148dp。
    // 代价是两颗入口必须改挂标题行：少一颗就是功能丢了。
    expect(find.byKey(const Key('alarm-action-bar')), findsNothing);
    expect(find.text(L10n.newAlarm), findsOneWidget);
    expect(find.text(L10n.testAlarmShort), findsOneWidget);
    // 空态的指路语也得跟着入口走：按钮条没了，「点下方」就是一句错话。
    expect(find.text(L10n.noCustomAlarmsCorner), findsOneWidget);
    expect(find.text(L10n.noCustomAlarms), findsNothing);

    await _dispose(tester);
  });

  // B1（2026-12-30）：整天请假的那一轨不出现在「未来 30 天」列表里（原班次行
  // 不再显示，与 planShiftAlarms 的整天请假抑制同一判据）。
  testWidgets('整天请假：那一轨的未来 30 天行不再显示', (tester) async {
    final db = await _pumpAlarmScreen(
      tester,
      name: '白班',
      startMinute: 8 * 60,
      endMinute: 20 * 60,
      alarms: const [ShiftAlarm(minute: 7 * 60)],
    );
    final date = dateOnly(kAnchor).add(const Duration(days: 2));
    expect(_dayRow(date), findsOneWidget);

    final repo = AppRepository(db);
    final sid = await repo.currentScheduleId() ?? 0;
    await repo.setDayExtra(dayNumber(date), DayExtraKind.leave, 720,
        scheduleId: sid);
    await _settle(tester);
    expect(_dayRow(date), findsNothing);

    await _dispose(tester);
  });

  testWidgets('竖屏（360×780）仍是单列：按钮条照旧在底部', (tester) async {
    await _pumpAlarmScreen(
      tester,
      name: '早班',
      startMinute: 8 * 60,
      endMinute: 16 * 60,
      alarms: const [ShiftAlarm(minute: 7 * 60, label: '出门')],
      size: const Size(360, 780),
    );

    final upcoming = tester.getRect(find.text(L10n.upcoming30));
    final custom = tester.getRect(find.text(L10n.customAlarms));
    expect(upcoming.top, lessThan(custom.top), reason: '竖屏是上下两段，不是双排');
    expect(find.byKey(const Key('alarm-action-bar')), findsOneWidget);

    await _dispose(tester);
  });
}


/// 与 `AlarmScreen` 里那个私有 `_fmt` 同一形状（`HH:mm`）。
String _fmtClock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';
