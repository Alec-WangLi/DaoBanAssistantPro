// app/test/recurring_advance_hooks_test.dart
//
// 生成器要在三个时点跑：App 启动、回到前台、进待办页（改完系列是第四个，
// 由编辑路径自己负责 —— 见 `_EventFields.commit` 里那段对齐）。
//
// 漏掉「回到前台」的后果最隐蔽：App 一直没关、跨过午夜之后列表不会动 ——
// 因为列表是 drift 流，**不写库就不会重发**。用户看到的是「昨天的日期还在那儿」。
import 'dart:async';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/recurring_todo.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/schedule/schedule_screen.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;
import 'support/fixed_clock.dart';

Future<void> _settle(WidgetTester tester, {int frames = 24}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

void _stubPluginChannels() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final name in const [
    'dexterous.com/flutter/local_notifications',
    'com.daoban.shiftassistantpro/settings',
  ]) {
    messenger.setMockMethodCallHandler(MethodChannel(name), (call) async => null);
    addTearDown(
        () => messenger.setMockMethodCallHandler(MethodChannel(name), null));
  }
}

/// 模拟「App 回到前台」。
///
/// 走 `SystemChannels.lifecycle` 的平台消息，而不是 `binding.
/// handleAppLifecycleStateChanged` —— 后者是 `@protected`，测试里调它会被
/// analyzer 拦下。
Future<void> _resume(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.lifecycle.name,
    SystemChannels.lifecycle.codec.encodeMessage('AppLifecycleState.resumed'),
    (_) {},
  );
}

/// 把生成器卡住的仓库：模拟「写库还没回来，用户已经切走 / 页面被销毁」。
class _GatedRepo extends AppRepository {
  _GatedRepo(super.db, this.gate);

  final Completer<void> gate;

  @override
  Future<void> advanceRecurringTodos({required DateTime today}) async {
    await gate.future;
    await super.advanceRecurringTodos(today: today);
  }
}

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;
  late AppRepository repo;

  setUp(() async {
    L10n.locale = 'zh';
    _stubPluginChannels();
    db = AppDatabase.forTesting(
        NativeDatabase.opened(sqlite3.sqlite3.openInMemory()));
    repo = AppRepository(db);
    await repo.ensureSeeded();
  });
  tearDown(() => db.close());

  Future<void> mount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: ScheduleScreen()),
    ));
    await _settle(tester);
  }

  /// 每天、一周前起效的系列。
  Future<int> seedDaily() async {
    final t = kAnchor;
    return repo.addRecurringTodo(
      title: '每天交班',
      repeat: RecurRepeat.daily,
      startDate: dateOnly(DateTime(t.year, t.month, t.day - 7)),
      timeMinute: 7 * 60,
      advanceRemindMinutes: 0,
    );
  }

  testWidgets('进待办页会把「当前这一次」补齐', (tester) async {
    final id = await seedDaily();
    // 进页面前：库里一条行都没有
    expect(await repo.listEvents(), isEmpty);

    await mount(tester);

    final rows = await repo.listEvents();
    expect(rows.length, 1, reason: '进页面就该看到今天这一条');
    expect(rows.single.seriesId, id);
    expect(dayNumber(rows.single.date), dayNumber(kAnchor));
    await _dispose(tester);
  });

  testWidgets('回到前台会再跑一次（跨过午夜那条路径）', (tester) async {
    await seedDaily();
    await mount(tester);
    final row = (await repo.listEvents()).single;

    // 模拟「App 一直开着、跨过了午夜」：把那条行挪回昨天
    final t = kAnchor;
    final yesterday = DateTime(t.year, t.month, t.day - 1);
    await repo.setEventDate(row.id, dateOnly(yesterday));
    expect(dayNumber((await repo.listEvents()).single.date),
        dayNumber(yesterday));

    await _resume(tester);
    await _settle(tester);

    expect(dayNumber((await repo.listEvents()).single.date),
        dayNumber(kAnchor),
        reason: '回到前台要顺延到今天，否则界面上一直挂着昨天的日期');
    expect((await repo.listEvents()).single.id, row.id, reason: '就地顺延');
    await _dispose(tester);
  });

  testWidgets('生成器 await 期间页面被销毁：重排照跑，不再碰已失效的 ref', (tester) async {
    // 真机（API 30 模拟器冒烟）复现：进待办页 → `_advanceRecurring` 正在 await
    // `advanceRecurringTodos` → 切走页面（State dispose）→ await 回来后再
    // `ref.read(appRepositoryProvider)` 抛 `Bad state: Cannot use "ref" after
    // the widget was disposed`。修法：仓库实例在第一个 await 之前取好，后续
    // 重排直接传仓库，不再读 ref。
    final gate = Completer<void>();
    final gated = _GatedRepo(db, gate);
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.daoban.shiftassistantpro/settings'),
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    addTearDown(() => messenger.setMockMethodCallHandler(
        const MethodChannel('com.daoban.shiftassistantpro/settings'), null));

    tester.view.physicalSize = const Size(420, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appRepositoryProvider.overrideWithValue(gated),
      ],
      child: const MaterialApp(home: ScheduleScreen()),
    ));
    // 第一帧结束后 post-frame 已经进 `_advanceRecurring`，卡在 gate 上。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    // 页面被销毁（切去别的 tab / 退出待办页），随后写库才回来。
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
    gate.complete();
    await _settle(tester);

    expect(tester.takeException(), isNull,
        reason: '销毁后重排不该再读 ref（Cannot use "ref" after the widget was disposed）');
    expect(calls, contains('reconcileNativeAlarms'),
        reason: '重排仍要落下去：页面销毁只是界面没了，待办提醒不能漏排');
  });
}
