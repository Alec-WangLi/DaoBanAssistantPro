// app/test/migration_v21_to_v22_test.dart
//
// v21 → v22：请假 / 加班与调班备注从「全局按天」拆成「按方案（scheduleId）记」。
//
// 要紧的断言：
//   · 老记录不丢，并落到当天主方案名下（有主方案时）；
//   · 新主键允许同一天、不同方案各记一份；
//   · 没有当前方案的极老/空库夹具落到哨兵 0，不抛异常。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

Future<AppDatabase> _openV21({required bool withSchedules}) async {
  final raw = sqlite3.sqlite3.openInMemory();
  raw.execute('''
  CREATE TABLE shift_schedule_rows (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    is_current INTEGER NOT NULL DEFAULT 0
  )
  ''');
  raw.execute('''
  CREATE TABLE schedule_span_rows (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    schedule_id INTEGER NOT NULL,
    start_date INTEGER NULL,
    end_date INTEGER NULL
  )
  ''');
  raw.execute('''
  CREATE TABLE shift_day_extras (
    day INTEGER NOT NULL,
    kind INTEGER NOT NULL,
    minutes INTEGER NOT NULL,
    leave_kind TEXT NULL,
    note TEXT NULL,
    PRIMARY KEY (day, kind)
  )
  ''');
  raw.execute('''
  CREATE TABLE shift_day_notes (
    day INTEGER NOT NULL,
    note TEXT NOT NULL,
    PRIMARY KEY (day)
  )
  ''');
  final d1 = dayNumber(DateTime.utc(2026, 11, 1));
  final d2 = dayNumber(DateTime.utc(2026, 11, 10));
  final d3 = dayNumber(DateTime.utc(2026, 11, 20));
  if (withSchedules) {
    raw.execute(
        'INSERT INTO shift_schedule_rows (id, name, is_current) VALUES (1, ?, 1)',
        ['主方案']);
    raw.execute(
        'INSERT INTO shift_schedule_rows (id, name, is_current) VALUES (2, ?, 0)',
        ['旧方案']);
    // 11/10–11/20 归旧方案（id=2），其余归当前方案（id=1）。
    raw.execute(
      'INSERT INTO schedule_span_rows (id, schedule_id, start_date, end_date) '
      'VALUES (1, 2, ?, ?)',
      [d2 * Duration.secondsPerDay, d3 * Duration.secondsPerDay],
    );
  }
  raw.execute(
    'INSERT INTO shift_day_extras (day, kind, minutes, leave_kind, note) '
    'VALUES (?, ?, 240, ?, ?)',
    [d1, DayExtraKind.leave.index, 'annual', '主方案假'],
  );
  raw.execute(
    'INSERT INTO shift_day_extras (day, kind, minutes, leave_kind, note) '
    'VALUES (?, ?, 120, NULL, ?)',
    [d2, DayExtraKind.overtime.index, '旧方案加班'],
  );
  raw.execute(
    'INSERT INTO shift_day_notes (day, note) VALUES (?, ?)',
    [d2, '跟张三换了班'],
  );
  raw.execute('PRAGMA user_version = 21');
  return AppDatabase.forTesting(NativeDatabase.opened(raw));
}

void main() {
  test('v21 → v22：旧记录落到当天主方案名下，新主键支持同日多方案并存', () async {
    final db = await _openV21(withSchedules: true);
    addTearDown(db.close);

    expect(db.schemaVersion, 22);
    final repo = AppRepository(db);
    final d1 = dayNumber(DateTime.utc(2026, 11, 1));
    final d2 = dayNumber(DateTime.utc(2026, 11, 10));

    final extras = await repo.listDayExtras();
    expect(extras[d1]?[1]?.leaveMinutes, 240);
    expect(extras[d1]?[1]?.leaveKind, 'annual');
    expect(extras[d1]?[1]?.leaveNote, '主方案假');
    expect(extras[d2]?[2]?.overtimeMinutes, 120);
    expect(extras[d2]?[2]?.overtimeNote, '旧方案加班');

    final notes = await repo.listDayNotes();
    expect(notes[d2]?[2], '跟张三换了班');

    // 同一天再给另一套方案记一条，不得覆盖原方案那条。
    await repo.setDayExtra(d1, DayExtraKind.leave, 480,
        scheduleId: 2, leaveKind: 'sick', note: '副方案请假');
    final after = await repo.listDayExtras();
    expect(after[d1]?[1]?.leaveMinutes, 240);
    expect(after[d1]?[2]?.leaveMinutes, 480);
    expect(after[d1]?[2]?.leaveKind, 'sick');

    await repo.setDayNote(d1, '主方案备注', scheduleId: 1);
    await repo.setDayNote(d1, '副方案备注', scheduleId: 2);
    final notesAfter = await repo.listDayNotes();
    expect(notesAfter[d1]?[1], '主方案备注');
    expect(notesAfter[d1]?[2], '副方案备注');

    await repo.clearDayExtra(d1, DayExtraKind.leave, scheduleId: 1);
    expect((await repo.listDayExtras())[d1]?[1], isNull);
    expect((await repo.listDayExtras())[d1]?[2]?.leaveMinutes, 480);
  });

  test('v21 → v22：没有当前方案时老记录落到哨兵 0，不丢不崩', () async {
    final db = await _openV21(withSchedules: false);
    addTearDown(db.close);

    final d1 = dayNumber(DateTime.utc(2026, 11, 1));
    final extras = await AppRepository(db).listDayExtras();
    expect(extras[d1]?[0]?.leaveMinutes, 240);
  });
}
