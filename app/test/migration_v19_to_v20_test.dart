// app/test/migration_v19_to_v20_test.dart
//
// v19 → v20：叠加排班表（新表 `schedule_overlay_rows`）+ 班次闹钟锚点列
// `shift_class_alarms.anchor`（默认 0 = 固定时刻）。
//
// 新增表能写能清，老闹钟行原样保留且锚点默认固定。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

Future<AppDatabase> _openV19() async {
  final raw = sqlite3.sqlite3.openInMemory();
  raw.execute('''
  CREATE TABLE shift_class_alarms (
    class_id INTEGER NOT NULL,
    "order" INTEGER NOT NULL,
    minute INTEGER NOT NULL,
    label TEXT,
    PRIMARY KEY (class_id, "order")
  )
  ''');
  raw.execute(
    "INSERT INTO shift_class_alarms (class_id, \"order\", minute, label) "
    "VALUES (1, 0, 450, '起床')",
  );
  raw.execute('PRAGMA user_version = 19');
  return AppDatabase.forTesting(NativeDatabase.opened(raw));
}

void main() {
  test('v19 → v20：老闹钟行保留且锚点为固定，叠加表能增删改', () async {
    final db = await _openV19();
    addTearDown(db.close);

    expect(db.schemaVersion, 20);
    final alarms = await db.select(db.shiftClassAlarms).get();
    expect(alarms, hasLength(1));
    expect(alarms.single.minute, 450);
    expect(alarms.single.label, '起床');
    expect(alarms.single.anchor, ShiftAlarmAnchor.absolute.index);

    final repo = AppRepository(db);
    expect(await repo.listScheduleOverlays(), isEmpty);
    final id = await repo.addScheduleOverlay(
      scheduleId: 7,
      label: ' 兼职 ',
      color: 0xFF123456,
      startDate: DateTime.utc(2026, 12, 1),
      endDate: DateTime.utc(2026, 12, 31),
    );
    final row = (await repo.listScheduleOverlays()).single;
    expect(row.id, id);
    expect(row.scheduleId, 7);
    expect(row.label, '兼职');
    expect(row.enabled, isTrue);
    expect(dayNumber(row.startDate!), dayNumber(DateTime(2026, 12, 1)));
    expect(dayNumber(row.endDate!), dayNumber(DateTime(2026, 12, 31)));

    // 只改 enabled 的局部更新不能把 label/color/日期清掉。
    await repo.updateScheduleOverlay(id, enabled: false);
    final updated = (await repo.listScheduleOverlays()).single;
    expect(updated.enabled, isFalse);
    expect(updated.label, '兼职');
    expect(updated.color, 0xFF123456);
    expect(updated.startDate, isNotNull);
    expect(updated.endDate, isNotNull);

    // 显式传 null 才清空。
    await repo.updateScheduleOverlay(id, label: null, color: null, startDate: null, endDate: null);
    final cleared = (await repo.listScheduleOverlays()).single;
    expect(cleared.label, isNull);
    expect(cleared.color, isNull);
    expect(cleared.startDate, isNull);
    expect(cleared.endDate, isNull);

    await repo.deleteScheduleOverlay(id);
    expect(await repo.listScheduleOverlays(), isEmpty);
  });
}
