// 手动临时加一班：领域模型、仓库读写、闹钟排定、统计 / CSV 与功能开关。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/domain/shift_stats.dart';
import 'package:shiftassistantpro/domain/stats_export.dart';
import 'package:shiftassistantpro/features/alarm/alarm_service.dart';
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
          color: 0xFF4C8DFF,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 7 * 60)],
        ),
        ShiftClass(
          id: 2,
          name: '休班',
          abbr: '休',
          isRest: true,
          color: 0xFF9AA0B4,
        ),
      ],
      cycle: const [0, 1],
    );

ManualShift _manual({
  int day = 0,
  String name = '临时支援',
  String? abbr = '支',
  int start = 9 * 60,
  int end = 17 * 60,
  int color = 0xFFFF9F0A,
  bool isNight = false,
  bool alarmStart = true,
  bool alarmEnd = true,
  bool alarmEnabled = true,
}) =>
    ManualShift(
      day: day,
      name: name,
      abbr: abbr,
      startMinute: start,
      endMinute: end,
      color: color,
      isNight: isNight,
      alarmStart: alarmStart,
      alarmEnd: alarmEnd,
      alarmEnabled: alarmEnabled,
    );

Future<(AppDatabase, AppRepository)> _openRepo() async {
  final raw = sqlite3.sqlite3.openInMemory();
  final db = AppDatabase.forTesting(NativeDatabase.opened(raw));
  addTearDown(db.close);
  return (db, AppRepository(db));
}

Future<int> _saveMain(AppRepository repo) => repo.saveSchedule(
      name: '主方案',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
          name: '白班',
          abbr: '白',
          startMinute: 8 * 60,
          endMinute: 20 * 60,
          color: 0xFF4C8DFF,
          alarmEnabled: true,
          alarms: [ShiftAlarm(minute: 7 * 60)],
        ),
        ShiftClass(
          name: '休班',
          abbr: '休',
          isRest: true,
          color: 0xFF9AA0B4,
        ),
      ],
      cycle: const [0, 1],
      makeCurrent: true,
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );

void main() {
  setUp(() => L10n.locale = 'zh');

  group('领域模型', () {
    test('临时班次合成单班次定义：起止锚点闹钟与夜班标记', () {
      final m = _manual(isNight: true);
      final c = m.toShiftClass();
      expect(c.name, '临时支援');
      expect(c.shortLabel, '支');
      expect(c.startMinute, 9 * 60);
      expect(c.endMinute, 17 * 60);
      expect(c.isNight, isTrue);
      expect(c.alarmEnabled, isTrue);
      expect(c.alarms, const [
        ShiftAlarm(minute: 0, anchor: ShiftAlarmAnchor.shiftStart),
        ShiftAlarm(minute: 0, anchor: ShiftAlarmAnchor.shiftEnd),
      ]);
    });

    test('关掉开始 / 结束提醒后只剩对应那条；总开关关闭时仍保留闹钟列表供开关行显示',
        () {
      final onlyEnd = _manual(alarmStart: false).toShiftClass();
      expect(onlyEnd.alarms,
          const [ShiftAlarm(minute: 0, anchor: ShiftAlarmAnchor.shiftEnd)]);
      final off = _manual(alarmEnabled: false).toShiftClass();
      expect(off.alarmEnabled, isTrue,
          reason: '闹钟页那行要保留并按天开关显示为关，不能整行消失');
      expect(off.alarms, hasLength(2));
    });

    test('当天只有临时班次时 hasScheduleOn 为真，shiftsOn 给出 slot 4 手动轨', () {
      final day = DateTime(2026, 1, 3);
      final chain = ScheduleChain(
        fallback: _primary(),
        fallbackId: 1,
        manualShifts: {dayNumber(day): _manual(day: dayNumber(day))},
      );
      // 1/3 周日（1/1 起第 3 天）主方案是白班；叠加一条手动轨。
      final lanes = chain.shiftsOn(day);
      expect(lanes, hasLength(2));
      expect(lanes[1].isManual, isTrue);
      expect(lanes[1].isOverlay, isFalse);
      expect(lanes[1].slot, kManualLaneSlot);
      expect(lanes[1].slot, 4);
      expect(lanes[1].scheduleId, kManualLaneScheduleId);
      expect(lanes[1].sourceLabel, L10n.manualLaneLabel);
      expect(lanes[1].shift.name, '临时支援');
      expect(lanes[1].displayColor, 0xFFFF9F0A);
      expect(chain.manualShiftOn(day)?.name, '临时支援');
      expect(chain.manualShiftOn(DateTime(2026, 1, 4)), isNull);
      // 其他日子不受影响。
      expect(chain.shiftsOn(DateTime(2026, 1, 4)), hasLength(1));
      // 没有主方案的日子里只有临时轨也要算「有班表在管」。
      final onlyManual = ScheduleChain(
        manualShifts: {dayNumber(day): _manual(day: dayNumber(day))},
      );
      expect(onlyManual.shiftsOn(day), hasLength(1));
      expect(onlyManual.hasScheduleOn(day), isTrue);
      expect(onlyManual.hasAnySchedule, isTrue);
      expect(onlyManual.hasCycle, isTrue);
    });

    test('cacheKey / rotationKey 随临时班次内容变化', () {
      final day = DateTime(2026, 1, 3);
      final a = ScheduleChain(
        fallback: _primary(),
        manualShifts: {dayNumber(day): _manual(day: dayNumber(day))},
      );
      final b = ScheduleChain(
        fallback: _primary(),
        manualShifts: {
          dayNumber(day): _manual(day: dayNumber(day), end: 18 * 60),
        },
      );
      expect(a.cacheKey, isNot(b.cacheKey));
      expect(a.rotationKey, isNot(b.rotationKey));
      final none = ScheduleChain(fallback: _primary());
      expect(none.cacheKey, isNot(a.cacheKey));
    });
  });

  group('仓库读写', () {
    test('保存 / 更新 / 删除 / 按天开关，链装配包含临时轨', () async {
      final (db, repo) = await _openRepo();
      await _saveMain(repo);
      final day = DateTime(2026, 1, 3);
      final n = dayNumber(day);
      await repo.saveManualShift(_manual(day: n));
      expect((await repo.listManualShifts())[n]?.name, '临时支援');

      final schedules = await repo.getActiveSchedules();
      var lanes = schedules!.chain.shiftsOn(day);
      expect(lanes.map((e) => e.shift.name), ['白班', '临时支援']);
      expect(lanes.last.isManual, isTrue);

      await repo.saveManualShift(_manual(day: n, name: '临时替班', end: 18 * 60));
      expect((await repo.listManualShifts())[n]?.name, '临时替班');
      expect((await repo.getActiveSchedules())!.chain.manualShiftOn(day)!.name,
          '临时替班');

      await repo.setManualShiftAlarmEnabled(n, false);
      expect((await repo.listManualShifts())[n]?.alarmEnabled, isFalse);

      await repo.deleteManualShift(n);
      expect(await repo.listManualShifts(), isEmpty);
      expect((await repo.getActiveSchedules())!.chain.shiftsOn(day),
          hasLength(1));

      // 清空重置连临时班次一起清掉。
      await repo.saveManualShift(_manual(day: n));
      await repo.clearAll();
      expect(await repo.listManualShifts(), isEmpty);
      expect(db.schemaVersion, AppDatabase.schemaVersionNumber);
    });

    test('功能开关关闭时不装配临时班次，但库里数据保留', () async {
      final (db, repo) = await _openRepo();
      await _saveMain(repo);
      final day = DateTime(2026, 1, 3);
      final n = dayNumber(day);
      await repo.saveManualShift(_manual(day: n));

      final off = AppRepository(db, overlaysEnabled: () => false);
      final chain = (await off.getActiveSchedules())!.chain;
      expect(chain.manualShifts, isEmpty);
      expect(chain.shiftsOn(day), hasLength(1));
      expect(await off.listManualShifts(), hasLength(1));
    });
  });

  group('闹钟排定', () {
    test('临时班次的起止闹钟走 slot 4，且不受主轨按天覆盖 / 请假影响', () {
      final day = DateTime(2026, 1, 3);
      final n = dayNumber(day);
      final chain = ScheduleChain(
        fallback: _primary(),
        fallbackId: 1,
        manualShifts: {n: _manual(day: n)},
      );
      final plans = planShiftAlarms(
        chain,
        from: DateTime(2026, 1, 2, 23),
        days: 5,
        overrides: {n: false},
        leaveMinutes: {
          n: {1: 12 * 60},
        },
      );
      final manualPlans = plans.where((p) => p.isManual).toList();
      expect(manualPlans, hasLength(2));
      expect(manualPlans.every((p) => p.slot == 4), isTrue);
      expect(manualPlans.every((p) => p.sourceLabel == L10n.manualLaneLabel),
          isTrue);
      expect(manualPlans.map((p) => p.fireAt).toSet(), {
        DateTime(2026, 1, 3, 9, 0),
        DateTime(2026, 1, 3, 17, 0),
      });
      final ids = manualPlans.map(AlarmService.shiftAlarmNativeIdOf).toList();
      expect(ids.toSet(), hasLength(2));
      expect(ids.every((id) => id >= 4 * 600), isTrue);
      // 主轨的按天开关与请假都不压临时轨。
      expect(plans.where((p) => !p.isManual), isNotEmpty,
          reason: '主轨白班自己的 07:00 闹钟仍受主轨规则影响');
      expect(
        plans.where((p) => !p.isManual && p.offset == 2),
        isEmpty,
        reason: '主轨当天被按天关闭 + 请假，白班 07:00 不排；临时班不受影响',
      );
    });

    test('总开关关闭时不响；同刻与主轨合并时标题与说明都带来源', () {
      final day = DateTime(2026, 1, 3);
      final n = dayNumber(day);
      final offChain = ScheduleChain(
        fallback: _primary(),
        manualShifts: {
          n: _manual(
            day: n,
            start: 8 * 60,
            alarmStart: true,
            alarmEnd: false,
            alarmEnabled: false,
          ),
        },
      );
      final offPlans = planShiftAlarms(
        offChain,
        from: DateTime(2026, 1, 2, 23),
        days: 5,
      );
      expect(offPlans.where((p) => p.isManual), isEmpty);

      // 主方案 1/1 白班 08:00 上班；把临时班次也设成 1/1 08:00 只排开始提醒，
      // 同时让主班次 07:00 的闹钟不响（改主班次闹钟到 08:00 更直接）。
      final clash = ScheduleChain(
        fallback: ShiftSchedule(
          name: '主方案',
          anchorDate: DateTime.utc(2026, 1, 1),
          classes: const [
            ShiftClass(
              id: 1,
              name: '白班',
              abbr: '白',
              startMinute: 8 * 60,
              endMinute: 20 * 60,
              alarmEnabled: true,
              alarms: [ShiftAlarm(minute: 8 * 60)],
            ),
          ],
          cycle: const [0],
        ),
        manualShifts: {
          dayNumber(DateTime(2026, 1, 1)): _manual(
            day: dayNumber(DateTime(2026, 1, 1)),
            start: 8 * 60,
            alarmStart: true,
            alarmEnd: false,
          ),
        },
      );
      final merged = mergeShiftAlarmPlans(planShiftAlarms(
        clash,
        from: DateTime(2026, 1, 1, 7),
        days: 2,
      ));
      final req = merged.singleWhere((r) => r.fireAt == DateTime(2026, 1, 1, 8));
      expect(req.merged, isTrue);
      expect(req.label, contains('${L10n.manualLaneLabel} · '));
      expect(req.label, contains('白班'));
      expect(req.detail, contains(L10n.manualLaneLabel));
      expect(req.detail, contains('白班'));
    });
  });

  group('统计与 CSV', () {
    test('统计全部层含临时班次工时；主方案 / 叠加层范围不含', () {
      final day = DateTime(2026, 1, 1);
      final n = dayNumber(day);
      final chain = ScheduleChain(
        fallback: _primary(),
        fallbackId: 1,
        manualShifts: {n: _manual(day: n, start: 9 * 60, end: 17 * 60)},
      );
      // 1/1 主方案白班（12h）+ 临时班（8h）= 20h；主方案当天有 6h 事假，
      // 只该扣主方案那条的 12h，不能把临时班次也扣掉。
      final extras = <int, Map<int, DayExtra>>{
        n: {
          1: const DayExtra(leaveMinutes: 6 * 60, leaveKind: 'personal'),
        },
      };
      final all = shiftStatsFor(
        chain: chain,
        from: day,
        to: day,
        extras: extras,
        isHoliday: (_) => false,
      );
      expect(all.workDays, 1);
      // 主方案白班 12h 扣掉 6h 事假 = 6h，加临时班 8h = 14h。
      expect(all.normalMinutes, 6 * 60 + 8 * 60);
      expect(all.leaveMinutes, 6 * 60);
      expect(all.classDayCounts['白'], 1);
      expect(all.classDayCounts['支'], 1);

      final primary = shiftStatsFor(
        chain: chain,
        from: day,
        to: day,
        extras: extras,
        scope: StatsScope.primary,
        isHoliday: (_) => false,
      );
      expect(primary.normalMinutes, 6 * 60);
      expect(primary.classDayCounts['支'], isNull);

      final csv = buildStatsCsv(
        chain: chain,
        extras: extras,
        from: day,
        to: day,
        fields: {
          StatsExportField.source,
          StatsExportField.shift,
          StatsExportField.hours,
        },
      );
      expect(csv.rowCount, 2);
      expect(csv.csv, contains('临时班'));
      expect(csv.csv, contains('临时支援'));
      expect(csv.csv, contains('8'));

      final primaryCsv = buildStatsCsv(
        chain: chain,
        extras: extras,
        from: day,
        to: day,
        fields: {StatsExportField.shift},
        scope: StatsScope.primary,
      );
      expect(primaryCsv.rowCount, 1);
      expect(primaryCsv.csv, isNot(contains('临时支援')));
    });
  });
}
