// 叠加二期 P0-3：统计页按方案筛选（全部 / 主方案 / 某条叠加）与 CSV 逐轨导出。
//
// 统计口径与导出口径必须一致：同一轨自己的请假 / 加班只扣它自己的工时；
// 叠加层不在生效区间内的日子不计入该层；CSV 每条轨一行并标明来源。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/domain/shift_stats.dart';
import 'package:shiftassistantpro/domain/stats_export.dart';

ShiftSchedule _daySched() => ShiftSchedule(
      name: '主方案',
      anchorDate: DateTime.utc(2026, 11, 1),
      classes: const [
        ShiftClass(
            name: '白班', abbr: '白', startMinute: 480, endMinute: 1200),
      ],
      cycle: const [0],
    );

ShiftSchedule _nightSched() => ShiftSchedule(
      name: '副方案',
      anchorDate: DateTime.utc(2026, 11, 1),
      classes: const [
        ShiftClass(
            name: '夜班',
            abbr: '夜',
            startMinute: 1200,
            endMinute: 240,
            isNight: true),
      ],
      cycle: const [0],
    );

ScheduleChain _chain({bool enabled = true}) => ScheduleChain(
      fallback: _daySched(),
      fallbackId: 1,
      overlays: [
        ScheduleOverlay(
          id: 7,
          scheduleId: 2,
          label: '兼职',
          enabled: enabled,
          schedule: _nightSched(),
          startDate: DateTime.utc(2026, 11, 1),
          endDate: DateTime.utc(2026, 11, 2),
        ),
      ],
    );

DateTime _d(int day) => DateTime.utc(2026, 11, day);

void main() {
  setUp(() => L10n.locale = 'zh');

  // 11/1：主方案整天请假 720，叠加夜班正常 480；
  // 11/2：主方案正常 720，叠加夜班请 240（实际 240）；
  // 11/3：叠加不在生效区间，只剩主方案 720。
  final extras = <int, Map<int, DayExtra>>{
    dayNumber(_d(1)): const {
      1: DayExtra(leaveMinutes: 720, leaveKind: 'annual'),
    },
    dayNumber(_d(2)): const {
      2: DayExtra(leaveMinutes: 240),
    },
  };

  test('统计范围：全部层各轨分别扣自己的请假', () {
    final r = shiftStatsFor(
      chain: _chain(),
      from: _d(1),
      to: _d(3),
      extras: extras,
      isHoliday: (_) => false,
    );
    expect(r.workDays, 3, reason: '11/1 叠加轨仍出勤；11/2、11/3 也出勤');
    expect(r.normalMinutes, 480 + (720 + 240) + 720);
    expect(r.leaveMinutes, 720 + 240);
    expect(r.fullLeaveDays, 0, reason: '只有一轨整日请假不算整天请假');
    expect(r.nightShiftDays, 2, reason: '叠加夜班只在 11/1、11/2 生效');
    expect(r.classDayCounts, {'白': 3, '夜': 2});
  });

  test('统计范围：主方案只算主轨；叠加只算叠加生效日', () {
    final primary = shiftStatsFor(
      chain: _chain(),
      from: _d(1),
      to: _d(3),
      extras: extras,
      scope: StatsScope.primary,
      isHoliday: (_) => false,
    );
    expect(primary.workDays, 2);
    expect(primary.fullLeaveDays, 1);
    expect(primary.normalMinutes, 1440);
    expect(primary.leaveMinutes, 720);
    expect(primary.classDayCounts, {'白': 3});

    final overlay = shiftStatsFor(
      chain: _chain(),
      from: _d(1),
      to: _d(3),
      extras: extras,
      scope: const StatsScope.overlay(7),
      isHoliday: (_) => false,
    );
    expect(overlay.workDays, 2, reason: '11/3 不在叠加生效区间，不计入该层');
    expect(overlay.unscheduledDays, 0,
        reason: '区间外不是未排班，而是这层不存在');
    expect(overlay.blankDays, 0);
    expect(overlay.normalMinutes, 480 + 240);
    expect(overlay.leaveMinutes, 240);
    expect(overlay.nightShiftDays, 2);
    expect(overlay.classDayCounts, {'夜': 2});

    // 不存在的叠加 id = 空统计。
    final missing = shiftStatsFor(
      chain: _chain(),
      from: _d(1),
      to: _d(3),
      extras: extras,
      scope: const StatsScope.overlay(999),
      isHoliday: (_) => false,
    );
    expect(missing.isEmpty, isTrue);
  });

  test('统计范围：两条出勤轨都整天请假才算整天请假', () {
    final both = <int, Map<int, DayExtra>>{
      dayNumber(_d(1)): const {
        1: DayExtra(leaveMinutes: 720),
        2: DayExtra(leaveMinutes: 480),
      },
    };
    final all = shiftStatsFor(
      chain: _chain(),
      from: _d(1),
      to: _d(1),
      extras: both,
      isHoliday: (_) => false,
    );
    expect(all.workDays, 0);
    expect(all.fullLeaveDays, 1);
    expect(all.normalMinutes, 0);
    expect(all.leaveMinutes, 1200);
  });

  test('CSV 逐轨一行：来源列、各轨自己的状态 / 工时 / 请假 / 备注', () {
    final csvExtras = <int, Map<int, DayExtra>>{
      dayNumber(_d(1)): const {
        1: DayExtra(leaveMinutes: 720, leaveKind: 'annual', leaveNote: '主假'),
        2: DayExtra(overtimeMinutes: 120, overtimeNote: '副加'),
      },
      dayNumber(_d(2)): const {
        2: DayExtra(leaveMinutes: 240, leaveNote: '副假'),
      },
    };
    final r = buildStatsCsv(
      chain: _chain(),
      extras: csvExtras,
      from: _d(1),
      to: _d(3),
      fields: {...StatsExportField.values},
    );
    final lines = r.csv.substring(1).trim().split('\r\n');
    final header = lines.first.split(',');
    expect(header, [
      for (final f in StatsExportField.values) statsExportHeader(f),
    ]);
    expect(StatsExportField.values.indexOf(StatsExportField.source), 2);
    expect(header[2], L10n.exportFieldSource);
    expect(r.rowCount, 5, reason: '11/1 两行、11/2 两行、11/3 一行');

    final rows = lines.skip(1).toList();
    final day1 = rows.where((l) => l.startsWith('2026-11-01,')).toList();
    expect(day1, hasLength(2));
    final day1Main = day1.firstWhere(
        (l) => l.contains(L10n.statsSourcePrimary('主方案')));
    final day1Overlay = day1.firstWhere(
        (l) => l.contains(L10n.statsSourceOverlay('兼职')));
    expect(day1Main, contains(',${L10n.exportStatusFullLeave},'));
    expect(day1Main, contains(L10n.leaveKindLabel('annual')!));
    expect(day1Main, contains(L10n.dayExtraNoteLine('主假', null)!));
    expect(day1Overlay, contains(',${L10n.exportStatusWork},'));
    expect(day1Overlay, contains(',8,'));
    expect(day1Overlay, contains(',2,'));
    expect(day1Overlay, contains(L10n.dayExtraNoteLine(null, '副加')!));

    final day2Overlay = rows
        .where((l) =>
            l.startsWith('2026-11-02,') &&
            l.contains(L10n.statsSourceOverlay('兼职')))
        .single;
    expect(day2Overlay, contains(',${L10n.exportStatusWork},'));
    expect(day2Overlay, contains(',4,'));
    expect(day2Overlay, contains(L10n.dayExtraNoteLine('副假', null)!));

    // 11/3 叠加不在区间：只有主方案一行。
    final day3 = rows.where((l) => l.startsWith('2026-11-03,')).toList();
    expect(day3, hasLength(1));
    expect(day3.single, contains(L10n.statsSourcePrimary('主方案')));
    expect(day3.single, isNot(contains(L10n.statsSourceOverlay('兼职'))));
  });

  test('CSV 按统计范围筛选：主方案 3 行，叠加只有生效的 2 天', () {
    final primary = buildStatsCsv(
      chain: _chain(),
      extras: extras,
      from: _d(1),
      to: _d(3),
      fields: {StatsExportField.date, StatsExportField.source, StatsExportField.status},
      scope: StatsScope.primary,
    );
    final pLines = primary.csv.substring(1).trim().split('\r\n').skip(1).toList();
    expect(pLines, hasLength(3));
    expect(pLines.every((l) => l.contains(L10n.statsSourcePrimary('主方案'))),
        isTrue);
    expect(pLines.first, contains(L10n.exportStatusFullLeave));

    final overlay = buildStatsCsv(
      chain: _chain(),
      extras: extras,
      from: _d(1),
      to: _d(3),
      fields: {StatsExportField.date, StatsExportField.source, StatsExportField.status},
      scope: const StatsScope.overlay(7),
    );
    final oLines = overlay.csv.substring(1).trim().split('\r\n').skip(1).toList();
    expect(oLines, hasLength(2));
    expect(oLines.every((l) => l.contains(L10n.statsSourceOverlay('兼职'))),
        isTrue);
    expect(overlay.rowCount, 2);
  });
}
