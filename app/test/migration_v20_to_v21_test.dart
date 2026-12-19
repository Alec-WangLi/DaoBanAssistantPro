// app/test/migration_v20_to_v21_test.dart
//
// v20 → v21：叠加排班轨的按天闹钟覆盖表 `shift_overlay_alarm_overrides`
// （复合主键 `{overlay_id, day}`）。
//
// 纯新增一张表，一行既有数据都不碰 —— 要紧的是它真的建出来了、能写能改能删，
// 以及原有主轨按天覆盖表原样保留。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

Future<AppDatabase> _openV20() async {
  final raw = sqlite3.sqlite3.openInMemory();
  raw.execute('''
  CREATE TABLE shift_alarm_overrides (
    day INTEGER NOT NULL PRIMARY KEY,
    enabled INTEGER NOT NULL DEFAULT 1
  )
  ''');
  final day = dayNumber(DateTime(2026, 1, 5));
  raw.execute(
    'INSERT INTO shift_alarm_overrides (day, enabled) VALUES (?, 0)',
    [day],
  );
  raw.execute('PRAGMA user_version = 20');
  return AppDatabase.forTesting(NativeDatabase.opened(raw));
}

void main() {
  test('v20 → v21：叠加闹钟覆盖表建得出来、能读写覆盖，主轨旧数据保留', () async {
    final db = await _openV20();
    addTearDown(db.close);

    expect(db.schemaVersion, 23);
    final repo = AppRepository(db);
    final day = DateTime(2026, 1, 5);
    final dayNo = dayNumber(day);

    // 老的主轨按天表原样保留。
    expect(await repo.listShiftAlarmOverrides(), {dayNo: false});
    expect(await repo.listOverlayAlarmOverrides(), isEmpty,
        reason: '老库不该凭空有叠加轨覆盖');

    await repo.setOverlayAlarmOverride(day, 3, false);
    expect(await repo.listOverlayAlarmOverrides(), {
      3: {dayNo: false},
    });
    await repo.setOverlayAlarmOverride(day, 3, true);
    expect(await repo.listOverlayAlarmOverrides(), {
      3: {dayNo: true},
    });
  });
}
