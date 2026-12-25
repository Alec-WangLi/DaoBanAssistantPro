// app/test/migration_v18_to_v19_test.dart
//
// v18 → v19：自定义闹钟加 `title`（非空默认空串）与 `shift_names`（可空 JSON）。
//
// 纯新增两列，既有数据一行都不该动 —— 要紧的是**老行原样可读**、新列有正确
// 默认值、新功能能写能清，以及 v5→v6 那类旧夹具（custom_alarms 已存在）上
// `from >= 3` 的守卫与 addColumn 真的走得通。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

import 'support/migration_fixtures.dart';

int _sec(DateTime d) => d.toUtc().millisecondsSinceEpoch ~/ 1000;

Future<AppDatabase> _openV18() async {
  final raw = sqlite3.sqlite3.openInMemory();
  raw.execute('''
  CREATE TABLE custom_alarms (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    hour INTEGER NOT NULL,
    minute INTEGER NOT NULL,
    repeat_type INTEGER NOT NULL DEFAULT 1,
    once_date INTEGER,
    weekdays INTEGER NOT NULL DEFAULT 0,
    enabled INTEGER NOT NULL DEFAULT 1
  )
  ''');
  raw.execute(
    "INSERT INTO custom_alarms (hour, minute, repeat_type, once_date, weekdays, enabled) "
    "VALUES (7, 30, 0, ?, 0, 1)",
    [_sec(DateTime.utc(2026, 12, 20))],
  );
  raw.execute(
    "INSERT INTO custom_alarms (hour, minute, repeat_type, weekdays, enabled) "
    "VALUES (22, 0, 2, 1, 1)",
  );
  raw.execute(v10ShiftClassAlarmsDdl);
  raw.execute('PRAGMA user_version = 18');
  return AppDatabase.forTesting(NativeDatabase.opened(raw));
}

void main() {
  test('v18 → v19：老行原样保留，新列默认 title 空串 / shiftNames null', () async {
    final db = await _openV18();
    addTearDown(db.close);

    expect(db.schemaVersion, 25);
    final repo = AppRepository(db);
    final rows = await repo.listCustomAlarms();
    expect(rows, hasLength(2));
    // listCustomAlarms 按 小时+分钟+id 排序：22:00 在后、07:30 在前。
    expect(rows[0].hour, 7);
    expect(rows[0].minute, 30);
    expect(rows[0].repeatType, 0);
    expect(rows[0].onceDate, isNotNull);
    expect(rows[0].title, '', reason: '老行加列由默认值兜底，读的地方不用处理 null');
    expect(rows[0].shiftNames, isNull);
    expect(rows[1].repeatType, 2);
    expect(rows[1].weekdays, 1);
    expect(rows[1].title, '');
  });

  test('新列能写能清：标题 trim、按班次存 JSON、切回每周清空 shift_names', () async {
    final db = await _openV18();
    addTearDown(db.close);
    final repo = AppRepository(db);

    final id = await repo.addCustomAlarm(
      hour: 7,
      minute: 0,
      repeatType: 3,
      title: '  大休出门  ',
      shiftNames: const ['大休', '白班', '大休'],
    );
    var row = (await repo.listCustomAlarms()).firstWhere((a) => a.id == id);
    expect(row.title, '大休出门');
    expect(row.shiftNames, isNotNull);
    expect(row.shiftNames, contains('大休'));
    expect(row.shiftNames, isNot(contains(' 大休 ')));

    await repo.updateCustomAlarm(
      row,
      hour: 8,
      minute: 15,
      repeatType: 2,
      weekdays: 1 << 2,
      title: '   ',
      shiftNames: const ['大休'],
    );
    row = (await repo.listCustomAlarms()).firstWhere((a) => a.id == id);
    expect(row.hour, 8);
    expect(row.minute, 15);
    expect(row.repeatType, 2);
    expect(row.weekdays, 1 << 2);
    expect(row.title, '');
    expect(row.shiftNames, isNull, reason: '切回其他重复方式不能留着过期班次名');
  });
}
