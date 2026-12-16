// app/test/support/migration_fixtures.dart
//
// 迁移 fixture 的共享 DDL。
//
// `shift_class_rows` 从 v10 起不再有 `alarm_minute`。所有 `from >= 6` 且
// `< 16` 的 fixture 都必须建这张表：`from < 16` 会给它加 `is_night`，而迁移
// 分支按**倒序**跑 —— 只建「本条迁移要碰的表」会在 `ALTER TABLE` 上抛
// `no such table: shift_class_rows`（真机不会，只有这个仓库的最小 fixture 会）。
//
// 5 个 fixture 共用这一份，避免把同一段 DDL 抄五遍。
const String v10ShiftClassRowsDdl = '''
CREATE TABLE shift_class_rows (
  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  schedule_id INTEGER NOT NULL,
  "order" INTEGER NOT NULL,
  name TEXT NOT NULL,
  abbr TEXT,
  start_minute INTEGER,
  end_minute INTEGER,
  is_rest INTEGER NOT NULL DEFAULT 0,
  color INTEGER NOT NULL DEFAULT 4284186623,
  alarm_enabled INTEGER NOT NULL DEFAULT 0
)
''';

/// v3~v18 的 `custom_alarms` 表（v18→v19 之前还没有 `title` / `shift_names`）。
///
/// 所有 `from >= 3` 且 `< 19` 的迁移 fixture 都必须建它：`from < 19` 那段会
/// 给这张表加两列，而分支按**倒序**跑 —— 只建「本条迁移要碰的表」会在
/// `ALTER TABLE` 上抛 `no such table: custom_alarms`（真机不会，只有最小 fixture 会，
/// 与 [v10ShiftClassRowsDdl] 同一条理由）。
const String v3CustomAlarmsDdl = '''
CREATE TABLE custom_alarms (
  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  hour INTEGER NOT NULL,
  minute INTEGER NOT NULL,
  repeat_type INTEGER NOT NULL DEFAULT 1,
  once_date INTEGER,
  weekdays INTEGER NOT NULL DEFAULT 0,
  enabled INTEGER NOT NULL DEFAULT 1
)
''';

/// v10~v19 的 `shift_class_alarms` 表（v19→v20 加 `anchor` 列之前）。
///
/// 所有 `from >= 10` 且 `< 20` 的迁移 fixture 都必须建它：`from < 20` 那段会
/// 给这张表加 `anchor` 列，而分支按倒序跑 —— 少了它会报 `no such table`。
const String v10ShiftClassAlarmsDdl = '''
CREATE TABLE shift_class_alarms (
  class_id INTEGER NOT NULL,
  "order" INTEGER NOT NULL,
  minute INTEGER NOT NULL,
  label TEXT,
  PRIMARY KEY (class_id, "order")
)
''';
