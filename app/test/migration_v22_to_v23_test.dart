// app/test/migration_v22_to_v23_test.dart
//
// v22 → v23：两张新东西
//   · `custom_templates.overlays` 列（组合模板保存叠加配置，默认空串）；
//   · `shift_manual_shift_rows` 表（手动临时加一班，按天一条）。
// 老模板行原样保留且 overlays 为空；临时班次表能写能读能删。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

Future<AppDatabase> _openV22() async {
  final raw = sqlite3.sqlite3.openInMemory();
  raw.execute('''
  CREATE TABLE custom_templates (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    classes TEXT NOT NULL,
    cycle TEXT NOT NULL,
    team_count INTEGER NOT NULL,
    team_offsets TEXT NOT NULL,
    monthly INTEGER NOT NULL DEFAULT 0,
    month_segments TEXT NOT NULL DEFAULT '',
    team_seg_offsets TEXT NOT NULL DEFAULT '',
    created_at INTEGER NOT NULL
  )
  ''');
  raw.execute('''
  INSERT INTO custom_templates
    (name, classes, cycle, team_count, team_offsets, monthly, month_segments,
     team_seg_offsets, created_at)
  VALUES (?, ?, ?, ?, ?, 0, '', '', ?)
  ''', [
    '老模板',
    '[{"name":"白","abbr":"白","startMinute":480,"endMinute":1200,"isRest":false,"isNight":false,"color":4284186623,"alarmEnabled":false,"alarms":[]}]',
    '0',
    1,
    '0',
    DateTime.utc(2026, 1, 1).millisecondsSinceEpoch ~/ 1000,
  ]);
  raw.execute('''
  CREATE TABLE shift_alarm_overrides (
    day INTEGER NOT NULL PRIMARY KEY,
    enabled INTEGER NOT NULL DEFAULT 1
  )
  ''');
  raw.execute('PRAGMA user_version = 22');
  return AppDatabase.forTesting(NativeDatabase.opened(raw));
}

void main() {
  test('v22 → v23：老模板保留且 overlays 为空；临时班次表可读写', () async {
    final db = await _openV22();
    addTearDown(db.close);

    expect(db.schemaVersion, 25);
    final repo = AppRepository(db);

    final templates = await repo.listTemplates();
    expect(templates, hasLength(1));
    expect(templates.single.name, '老模板');
    expect(templates.single.overlays, isEmpty);

    expect(await repo.listManualShifts(), isEmpty);
    final day = dayNumber(DateTime(2026, 12, 17));
    await repo.saveManualShift(ManualShift(
      day: day,
      name: '临时替班',
      abbr: '替',
      startMinute: 8 * 60,
      endMinute: 16 * 60,
      color: 0xFFFF9F0A,
    ));
    final saved = (await repo.listManualShifts())[day];
    expect(saved?.name, '临时替班');
    expect(saved?.startMinute, 8 * 60);
    expect(saved?.alarmStart, isTrue);
    expect(saved?.alarmEnd, isFalse);

    await repo.deleteManualShift(day);
    expect(await repo.listManualShifts(), isEmpty);
  });
}
