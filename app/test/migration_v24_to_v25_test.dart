// app/test/migration_v24_to_v25_test.dart
//
// v24 → v25：`shift_day_extras` 加 `days` 列（年假按天口径，默认 0）。
// 老行原样保留，旧的年假记录（720 分钟等）按 1 天解读；新写入可带 days。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

Future<AppDatabase> _openV24() async {
  final raw = sqlite3.sqlite3.openInMemory();
  raw.execute('''
  CREATE TABLE shift_day_extras (
    schedule_id INTEGER NOT NULL DEFAULT 0,
    day INTEGER NOT NULL,
    kind INTEGER NOT NULL,
    minutes INTEGER NOT NULL,
    leave_kind TEXT,
    note TEXT,
    PRIMARY KEY (schedule_id, day, kind)
  )
  ''');
  raw.execute(
    'INSERT INTO shift_day_extras (schedule_id, day, kind, minutes, leave_kind) '
    "VALUES (5, ?, 0, 720, 'annual')",
    [dayNumber(DateTime.utc(2026, 10, 3))],
  );
  raw.execute(
    'INSERT INTO shift_day_extras (schedule_id, day, kind, minutes, leave_kind) '
    "VALUES (5, ?, 0, 240, 'sick')",
    [dayNumber(DateTime.utc(2026, 10, 5))],
  );
  raw.execute('PRAGMA user_version = 24');
  return AppDatabase.forTesting(NativeDatabase.opened(raw));
}

void main() {
  test('v24 → v25：老行保留；年假 days 默认 0 但按 1 天解读；新写入带 days', () async {
    final db = await _openV24();
    addTearDown(db.close);

    expect(db.schemaVersion, 25);
    final repo = AppRepository(db);
    final d3 = dayNumber(DateTime.utc(2026, 10, 3));
    final d4 = dayNumber(DateTime.utc(2026, 10, 4));
    final d5 = dayNumber(DateTime.utc(2026, 10, 5));
    final extras = await repo.listDayExtras();
    expect(extras[d3]![5]!.leaveKind, 'annual');
    expect(extras[d3]![5]!.leaveMinutes, 720);
    expect(extras[d3]![5]!.leaveDays, 0, reason: '老行没写 days，默认 0');
    expect(extras[d3]![5]!.effectiveLeaveDays, 1, reason: '旧年假按 1 天解读');
    expect(extras[d5]![5]!.leaveKind, 'sick');
    expect(extras[d5]![5]!.effectiveLeaveDays, 0);

    await repo.setDayExtra(d4, DayExtraKind.leave, 1440,
        scheduleId: 5, leaveKind: 'annual', days: 1);
    final after = await repo.listDayExtras();
    expect(after[d4]![5]!.leaveDays, 1);
    expect(after[d4]![5]!.effectiveLeaveDays, 1);
    expect(after[d3]![5]!.leaveMinutes, 720, reason: '老行未被改动');
  });
}
