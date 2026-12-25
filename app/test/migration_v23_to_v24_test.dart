// app/test/migration_v23_to_v24_test.dart
//
// v23 → v24：工资计算 · 计件两张新表（`salary_processes` 工序表、
// `salary_piece_entries` 件数记录表）。纯新增，既有数据原样保留；空库升级后
// 两张表可写可读可删；`clearAll` 把两张表清空。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/piece_work.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

Future<AppDatabase> _openV23() async {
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
    overlays TEXT NOT NULL DEFAULT '',
    created_at INTEGER NOT NULL
  )
  ''');
  raw.execute('''
  INSERT INTO custom_templates
    (name, classes, cycle, team_count, team_offsets, created_at)
  VALUES ('老模板', ?, '0', 1, '0', ?)
  ''', [
    '[{"name":"白","abbr":"白","startMinute":480,"endMinute":1200,"isRest":false,"isNight":false,"color":4284186623,"alarmEnabled":false,"alarms":[]}]',
    DateTime.utc(2026, 1, 1).millisecondsSinceEpoch ~/ 1000,
  ]);
  raw.execute('''
  CREATE TABLE shift_schedule_rows (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    anchor_date INTEGER NOT NULL,
    is_current INTEGER NOT NULL DEFAULT 0,
    team_count INTEGER NOT NULL DEFAULT 4,
    team_names TEXT NOT NULL DEFAULT '一班,二班,三班,四班',
    our_team_index INTEGER NOT NULL DEFAULT 0,
    team_offsets TEXT NOT NULL DEFAULT '',
    monthly INTEGER NOT NULL DEFAULT 0,
    team_seg_offsets TEXT NOT NULL DEFAULT ''
  )
  ''');
  raw.execute(
      "INSERT INTO shift_schedule_rows (name, anchor_date, is_current) "
      "VALUES ('老方案', 0, 1)");
  raw.execute('PRAGMA user_version = 23');
  return AppDatabase.forTesting(NativeDatabase.opened(raw));
}

void main() {
  test('v23 → v24：老数据保留；计件工序与记录表可增删改查', () async {
    final db = await _openV23();
    addTearDown(db.close);

    expect(db.schemaVersion, 25);
    final repo = AppRepository(db);

    expect(await repo.listSchedules(), hasLength(1));
    expect((await repo.listTemplates()).single.name, '老模板');
    expect(await repo.listPieceProcesses(), isEmpty);
    expect(await repo.listPieceEntries(), isEmpty);

    final pid = await repo.savePieceProcess(
        const PieceProcess(name: '车缝', unitPriceCents: 250));
    final pid2 = await repo.savePieceProcess(
        const PieceProcess(name: '包装', unitPriceCents: 400, order: 1));
    final processes = await repo.listPieceProcesses();
    expect(processes.map((p) => p.name), ['车缝', '包装']);
    expect(processes.first.id, pid);
    expect(processes.first.unitPriceCents, 250);

    await repo.savePieceProcess(
        PieceProcess(id: pid2, name: '包装', unitPriceCents: 450, order: 1));
    expect((await repo.listPieceProcesses()).last.unitPriceCents, 450);

    final day = dayNumber(DateTime.utc(2026, 11, 2));
    final e1 = await repo.addPieceEntry(PieceEntry(
      processId: pid,
      day: day,
      processName: '车缝',
      unitPriceCents: 250,
      count: 100,
      note: '上午',
    ));
    await repo.addPieceEntry(PieceEntry(
      processId: pid2,
      day: day,
      processName: '包装',
      unitPriceCents: 450,
      count: 30,
    ));
    final entries = await repo.listPieceEntries();
    expect(entries, hasLength(2));
    expect(entries.first.count, 100);
    expect(entries.first.note, '上午');
    expect(entries.first.amountCents, 25000);

    await repo.updatePieceEntry(
        entries.first.copyWith(count: 120, clearNote: true));
    final afterUpdate = (await repo.listPieceEntries()).first;
    expect(afterUpdate.count, 120);
    expect(afterUpdate.note, isNull);
    expect(afterUpdate.unitPriceCents, 250, reason: '改件数不动单价快照');

    // 删工序不动历史记录。
    await repo.deletePieceProcess(pid2);
    expect((await repo.listPieceProcesses()).map((p) => p.name), ['车缝']);
    expect(await repo.listPieceEntries(), hasLength(2));

    await repo.deletePieceEntry(e1);
    expect((await repo.listPieceEntries()).single.processName, '包装');

  });

  test('clearAll 清空计件两张表并恢复默认方案', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = AppRepository(db);
    final pid = await repo.savePieceProcess(
        const PieceProcess(name: '车缝', unitPriceCents: 250));
    await repo.addPieceEntry(PieceEntry(
      processId: pid,
      day: dayNumber(DateTime.utc(2026, 11, 2)),
      processName: '车缝',
      unitPriceCents: 250,
      count: 10,
    ));
    expect(await repo.listPieceProcesses(), hasLength(1));
    expect(await repo.listPieceEntries(), hasLength(1));

    await repo.clearAll();
    expect(await repo.listPieceProcesses(), isEmpty);
    expect(await repo.listPieceEntries(), isEmpty);
    expect(await repo.listSchedules(), isNotEmpty, reason: '清空后重新播种默认方案');
  });
}
