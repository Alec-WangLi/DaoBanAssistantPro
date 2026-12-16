// app/test/overlay_schedule_test.dart
//
// 叠加排班表一期：多轨领域模型、仓库增删改与上限、按方案隔离的按天覆盖，
// 以及「功能开关关闭时一条叠加都不装配」。
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

ShiftSchedule _primary() => ShiftSchedule(
      name: '主方案',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
            id: 1,
            name: '白班',
            abbr: '白',
            startMinute: 8 * 60,
            endMinute: 20 * 60,
            color: 0xFF4C8DFF),
        ShiftClass(
            id: 2,
            name: '休班',
            abbr: '休',
            isRest: true,
            color: 0xFF9AA0B4),
      ],
      cycle: const [0, 1],
    );

ShiftSchedule _extra() => ShiftSchedule(
      name: '副方案',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
            id: 3,
            name: '夜班',
            abbr: '夜',
            startMinute: 20 * 60,
            endMinute: 8 * 60,
            color: 0xFF7A5CFF),
        ShiftClass(
            id: 4,
            name: '副夜休',
            abbr: '副休',
            isRest: true,
            color: 0xFF9AA0B4),
      ],
      cycle: const [0, 1],
    );

ScheduleOverlay _overlay({
  int id = 5,
  int scheduleId = 2,
  bool enabled = true,
  DateTime? start,
  DateTime? end,
  String? label = '兼职',
  int? color = 0xFF00AA00,
  int sortOrder = 0,
  ShiftSchedule? schedule,
}) =>
    ScheduleOverlay(
      id: id,
      scheduleId: scheduleId,
      schedule: schedule ?? _extra(),
      label: label,
      color: color,
      sortOrder: sortOrder,
      enabled: enabled,
      startDate: start ?? DateTime.utc(2026, 1, 1),
      endDate: end ?? DateTime.utc(2026, 1, 31),
    );

Future<(AppDatabase, AppRepository)> _openRepo() async {
  final raw = sqlite3.sqlite3.openInMemory();
  final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  addTearDown(db.close);
  return (db, AppRepository(db));
}

Future<int> _saveSchedule(AppRepository repo, String name,
    {required List<ShiftClass> classes, required bool current}) {
  return repo.saveSchedule(
    name: name,
    anchorDate: DateTime.utc(2026, 1, 1),
    classes: classes,
    cycle: const [0, 1],
    makeCurrent: current,
    teamCount: 1,
    teamNames: const ['我'],
    teamOffsets: const [0],
  );
}

void main() {
  group('ScheduleChain 多轨模型', () {
    test('同一天：主方案 slot 0 + 叠加 slot 1，带上展示名与颜色', () {
      final chain = ScheduleChain(
        fallback: _primary(),
        fallbackId: 1,
        overlays: [_overlay()],
      );
      final lanes = chain.shiftsOn(DateTime(2026, 1, 1));
      expect(lanes, hasLength(2));
      expect(lanes[0].shift.name, '白班');
      expect(lanes[0].slot, 0);
      expect(lanes[0].isOverlay, isFalse);
      expect(lanes[0].sourceLabel, '主方案');
      expect(lanes[0].displayColor, 0xFF4C8DFF);
      expect(lanes[1].shift.name, '夜班');
      expect(lanes[1].slot, 1);
      expect(lanes[1].isOverlay, isTrue);
      expect(lanes[1].sourceLabel, '兼职');
      expect(lanes[1].displayColor, 0xFF00AA00);
      // 休班也算一条（信息卡 / 统计要看到「今天还叠加了一条休班」）。
      final restLanes = chain.shiftsOn(DateTime(2026, 1, 2));
      expect(restLanes.map((e) => e.shift.name), ['休班', '副夜休']);
    });

    test('停用 / 区间外 / 与当天主方案同一套的叠加都不出', () {
      final primary = _primary();
      final chain = ScheduleChain(
        fallback: primary,
        fallbackId: 1,
        overlays: [
          _overlay(enabled: false, label: '停用'),
          _overlay(id: 6, scheduleId: 1, label: '同套', schedule: primary),
          _overlay(
              id: 7,
              scheduleId: 3,
              label: '过期',
              schedule: _extra(),
              start: DateTime.utc(2026, 2, 1),
              end: DateTime.utc(2026, 2, 28)),
          _overlay(id: 8, label: '生效'),
        ],
      );
      final lanes = chain.shiftsOn(DateTime(2026, 1, 1));
      expect(lanes, hasLength(2));
      expect(lanes[1].sourceLabel, '生效');
      expect(lanes[1].slot, 4, reason: 'slot 按链里的顺序保留，停用的那条不挤位');

      // 区间外只剩余主方案。
      expect(chain.shiftsOn(DateTime(2026, 3, 2)).map((e) => e.shift.name),
          ['白班']);
    });

    test('没有主方案只有叠加时 hasScheduleOn 为真，shiftsOn 仍给叠加', () {
      final chain = ScheduleChain(fallback: null, overlays: [_overlay()]);
      expect(chain.hasScheduleOn(DateTime(2026, 1, 1)), isTrue);
      final lanes = chain.shiftsOn(DateTime(2026, 1, 1));
      expect(lanes, hasLength(1));
      expect(lanes.single.isOverlay, isTrue);
      expect(chain.hasOverlayOn(DateTime(2026, 1, 1)), isTrue);
      expect(
          chain.shiftClassesOn(DateTime(2026, 1, 1)).map((c) => c.name),
          ['夜班']);
      // 区间外没有叠加也没有主方案。
      expect(chain.hasScheduleOn(DateTime(2026, 2, 1)), isFalse);
    });

    test('classChoicesFrom 收进已启用叠加的班次，停用的不收', () {
      final chain = ScheduleChain(
        fallback: _primary(),
        fallbackId: 1,
        overlays: [
          _overlay(),
          _overlay(id: 9, scheduleId: 4, label: '停用', enabled: false),
        ],
      );
      final names =
          chain.classChoicesFrom(DateTime(2026, 1, 1)).map((c) => c.name);
      expect(names, containsAll(['白班', '休班', '夜班', '副夜休']));
    });

    test('没有叠加时 cacheKey / rotationKey 与旧链逐字相同，label 不带 +', () {
      final base = ScheduleChain(fallback: _primary(), fallbackId: 1);
      final empty = ScheduleChain(
          fallback: _primary(), fallbackId: 1, overlays: const []);
      expect(empty.cacheKey, base.cacheKey);
      expect(empty.rotationKey, base.rotationKey);
      expect(base.label, '主方案');

      final withOverlay = ScheduleChain(
        fallback: _primary(),
        fallbackId: 1,
        overlays: [_overlay()],
      );
      expect(withOverlay.cacheKey, isNot(base.cacheKey));
      expect(withOverlay.rotationKey, isNot(base.rotationKey));
      expect(withOverlay.label, '主方案 → +兼职');

      final disabled = ScheduleChain(
        fallback: _primary(),
        fallbackId: 1,
        overlays: [_overlay(enabled: false)],
      );
      expect(disabled.label, '主方案',
          reason: '停用的叠加不该出现在方案名里');
    });
  });

  group('AppRepository 叠加配置', () {
    test('增改删、标签 trim、日期按 dayOnly 落库，且功能总闸可关', () async {
      final (_, repo) = await _openRepo();
      final mainId = await _saveSchedule(repo, '主方案',
          classes: const [
            ShiftClass(
                name: '白班',
                abbr: '白',
                startMinute: 8 * 60,
                endMinute: 20 * 60),
          ],
          current: true);
      final extraId = await _saveSchedule(repo, '副方案',
          classes: const [
            ShiftClass(
                name: '夜班',
                abbr: '夜',
                startMinute: 20 * 60,
                endMinute: 8 * 60),
          ],
          current: false);
      expect(mainId, isNot(extraId));

      final id = await repo.addScheduleOverlay(
        scheduleId: extraId,
        label: '  兼职  ',
        color: 0xFF112233,
        startDate: DateTime(2026, 1, 2, 15, 30),
        endDate: DateTime(2026, 1, 10, 23, 59),
      );
      var row = (await repo.listScheduleOverlays()).single;
      expect(row.id, id);
      expect(row.label, '兼职');
      expect(row.color, 0xFF112233);
      expect(row.enabled, isTrue);
      expect(row.startDate, isNotNull);
      expect(dayNumber(row.startDate!), dayNumber(DateTime(2026, 1, 2)));
      expect(row.endDate, isNotNull);
      expect(dayNumber(row.endDate!), dayNumber(DateTime(2026, 1, 10)));

      // 开启总闸：链里带上叠加；关闭：一条都不装配（数据保留）。
      var chain = (await repo.getActiveSchedules())!.chain;
      expect(chain.shiftsOn(DateTime(2026, 1, 2)).map((e) => e.shift.name),
          ['白班', '夜班']);
      final off = AppRepository(repo.db, overlaysEnabled: () => false);
      chain = (await off.getActiveSchedules())!.chain;
      expect(chain.overlays, isEmpty);
      expect(chain.shiftsOn(DateTime(2026, 1, 2)).map((e) => e.shift.name),
          ['白班']);
      // 数据仍在。
      expect(await repo.listScheduleOverlays(), hasLength(1));

      // 只改 enabled 不能把别的字段抹掉。
      await repo.updateScheduleOverlay(id, enabled: false);
      row = (await repo.listScheduleOverlays()).single;
      expect(row.enabled, isFalse);
      expect(row.label, '兼职');
      expect(row.color, 0xFF112233);
      expect(row.startDate, isNotNull);

      // 清空可空字段要显式传 null。
      await repo.updateScheduleOverlay(id,
          label: null, color: null, startDate: null, endDate: null);
      row = (await repo.listScheduleOverlays()).single;
      expect(row.label, isNull);
      expect(row.color, isNull);
      expect(row.startDate, isNull);
      expect(row.endDate, isNull);

      await repo.deleteScheduleOverlay(id);
      expect(await repo.listScheduleOverlays(), isEmpty);
    });

    test('同一套方案只能加一条、最多 3 条，删除方案会连叠加一起删', () async {
      final (_, repo) = await _openRepo();
      final ids = <int>[];
      for (var i = 0; i < 4; i++) {
        ids.add(await _saveSchedule(repo, '方案 $i',
            classes: const [
              ShiftClass(name: '班', abbr: '班', startMinute: 480, endMinute: 1200),
            ],
            current: i == 0));
      }
      await repo.addScheduleOverlay(scheduleId: ids[1], label: '一');
      await expectLater(
          repo.addScheduleOverlay(scheduleId: ids[1], label: '重复'),
          throwsA(isA<StateError>()));
      await repo.addScheduleOverlay(scheduleId: ids[2], label: '二');
      await repo.addScheduleOverlay(scheduleId: ids[3], label: '三');
      await expectLater(
          repo.addScheduleOverlay(scheduleId: ids[0], label: '第四条'),
          throwsA(isA<StateError>()));
      expect(await repo.listScheduleOverlays(), hasLength(3));

      await repo.deleteSchedule(ids[2]);
      expect((await repo.listScheduleOverlays()).map((r) => r.label),
          isNot(contains('二')));
    });

    test('按方案隔离的按天覆盖：叠加轨 adjusted 独立于主轨', () async {
      final (db, repo) = await _openRepo();
      await _saveSchedule(repo, '主方案',
          classes: const [
            ShiftClass(name: '白班', abbr: '白', startMinute: 480, endMinute: 1200),
          ],
          current: true);
      final extraId = await _saveSchedule(repo, '副方案',
          classes: const [
            ShiftClass(name: '夜班', abbr: '夜', startMinute: 1200, endMinute: 480),
            ShiftClass(
                name: '副休', abbr: '副休', isRest: true),
          ],
          current: false);
      await repo.addScheduleOverlay(scheduleId: extraId, label: '兼职');
      final extraClass = await (db.select(db.shiftClassRows)
            ..where((t) => t.scheduleId.equals(extraId))
            ..orderBy([(t) => OrderingTerm.asc(t.order)]))
          .get();
      final day = DateTime(2026, 1, 5);
      await repo.setDayOverridesForSchedule(extraId, [day],
          classId: extraClass.last.id);
      expect(await repo.dayOverrideCountFor(extraId), 1);

      final chain = (await repo.getActiveSchedules())!.chain;
      final lanes = chain.shiftsOn(day);
      expect(lanes[0].adjusted, isFalse, reason: '主方案这天没被调班');
      expect(lanes[1].adjusted, isTrue);
      expect(lanes[1].shift.name, '副休');
      expect(chain.monthHasOverrideHint(DateTime(2026, 1, 1)), isTrue);

      await repo.clearDayOverridesForSchedule(extraId, [day]);
      final after = (await repo.getActiveSchedules())!.chain.shiftsOn(day);
      expect(after[1].adjusted, isFalse);
      expect(after[1].shift.name, '夜班');
    });
  });
}
