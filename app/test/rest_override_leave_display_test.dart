// app/test/rest_override_leave_display_test.dart
//
// 批次 B（2026-12-30）：
//   B1 整天请假在显示层替换班次（判据 isFullDayLeave）；
//   B2 无休班方案的「休息」选项：覆盖表 classId=-1 哨兵、shiftOn 返回内置休班、
//      saveSchedule 悬空清理豁免 -1、恢复轮转清掉、统计按休息日、闹钟不响。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/day_leave_display.dart';
import 'package:shiftassistantpro/domain/salary_calc.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/domain/shift_stats.dart';
import 'package:shiftassistantpro/features/alarm/alarm_service.dart';

import 'support/fixed_clock.dart';

/// 没有休班班次的方案：只有白班（08:00–20:00，720 分钟）。
ShiftSchedule _noRest() => ShiftSchedule(
      name: '无休',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
            name: '白班',
            abbr: '白',
            startMinute: 8 * 60,
            endMinute: 20 * 60,
            alarmEnabled: true,
            alarms: [ShiftAlarm(minute: 7 * 60)]),
      ],
      cycle: const [0],
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );

ShiftSchedule _withRest() => ShiftSchedule(
      name: '有休',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
            id: 1,
            name: '白班',
            abbr: '白',
            startMinute: 8 * 60,
            endMinute: 20 * 60),
        ShiftClass(id: 2, name: '休息', abbr: '休', isRest: true),
      ],
      cycle: const [0, 1],
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
  });
  setUp(() => L10n.locale = 'zh');

  final day = DateTime(2026, 1, 2);

  group('B1 判据 isFullDayLeave', () {
    final shift = _noRest().classes.first;
    test('整天（分钟 = 班次时长）替换', () {
      expect(isFullDayLeave(shift, const DayExtra(leaveMinutes: 720)), isTrue);
    });
    test('超过班次时长也替换', () {
      expect(isFullDayLeave(shift, const DayExtra(leaveMinutes: 1440)), isTrue);
    });
    test('部分请假不替换', () {
      expect(isFullDayLeave(shift, const DayExtra(leaveMinutes: 240)), isFalse);
    });
    test('没有请假记录不替换', () {
      expect(isFullDayLeave(shift, null), isFalse);
      expect(isFullDayLeave(shift, const DayExtra(overtimeMinutes: 60)), isFalse);
    });
    test('休班 / 无班次不替换（年假落休班日保留休+年）', () {
      final rest = _withRest().classes.last;
      expect(
          isFullDayLeave(
              rest, const DayExtra(leaveMinutes: 1440, leaveKind: 'annual')),
          isFalse);
      expect(isFullDayLeave(null, const DayExtra(leaveMinutes: 720)), isFalse);
    });
    test('展示类：名称/简称/颜色/无起止时间', () {
      const e = DayExtra(leaveMinutes: 720, leaveKind: 'annual');
      final c = leaveDisplayClass(e);
      expect(c.name, L10n.leaveKindLabel('annual'));
      expect(c.shortLabel, L10n.leaveKindShort('annual'));
      expect(c.color, kLeaveDisplayColor);
      expect(c.startMinute, isNull);
      expect(c.endMinute, isNull);
      expect(leaveDisplayClass(const DayExtra(leaveMinutes: 720)).name,
          L10n.leave);
    });
  });

  group('B2 「休息」哨兵 -1', () {
    test('shiftOn 遇 -1 返回内置休班；空白表仍返回 null', () {
      final s = _noRest();
      final n = dayNumber(day);
      final d = ShiftSchedule(
        name: s.name,
        anchorDate: s.anchorDate,
        classes: s.classes,
        cycle: s.cycle,
        dayOverrides: {n: kRestOverrideClassId},
      );
      final r = d.shiftOn(day)!;
      expect(r.isRest, isTrue);
      expect(r.name, L10n.rest);
      expect(r.shortLabel, L10n.restShort);
      expect(r.startMinute, isNull);

      final blank = ShiftSchedule(
        name: '空白',
        anchorDate: s.anchorDate,
        classes: const [],
        cycle: const [],
        dayOverrides: {n: kRestOverrideClassId},
      );
      expect(blank.shiftOn(day), isNull, reason: '空白表不放开');
    });

    test('仓库层：写 -1、装配保留、shiftOn 命中、saveSchedule 不清掉、恢复轮转清掉',
        () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = AppRepository(db);
      final d = _noRest();
      final id = await repo.saveSchedule(
        name: d.name,
        anchorDate: d.anchorDate,
        classes: d.classes,
        cycle: d.cycle,
        makeCurrent: true,
        teamCount: 1,
        teamNames: d.teamNames,
        ourTeamIndex: 0,
        teamOffsets: d.teamOffsets,
      );
      await repo.setDayOverrides([day], classId: kRestOverrideClassId);
      var domain = (await repo.getActiveSchedule())!;
      expect(domain.dayOverrides[dayNumber(day)], kRestOverrideClassId);
      expect(domain.shiftOn(day)!.isRest, isTrue);
      expect(domain.shiftOn(day)!.name, L10n.rest);

      // saveSchedule 收尾的悬空清理不能把 -1 清掉。
      await repo.saveSchedule(
        name: d.name,
        anchorDate: d.anchorDate,
        classes: d.classes,
        cycle: d.cycle,
        makeCurrent: true,
        teamCount: 1,
        teamNames: d.teamNames,
        ourTeamIndex: 0,
        teamOffsets: d.teamOffsets,
        scheduleId: id,
      );
      domain = (await repo.getActiveSchedule())!;
      expect(domain.dayOverrides[dayNumber(day)], kRestOverrideClassId);
      expect(domain.shiftOn(day)!.isRest, isTrue);

      // 恢复轮转清掉。
      await repo.clearDayOverrides([day]);
      domain = (await repo.getActiveSchedule())!;
      expect(domain.dayOverrides.containsKey(dayNumber(day)), isFalse);
      expect(domain.shiftOn(day)!.isRest, isFalse);
    });

    test('工资 salaryFor 对 -1 覆盖不计出勤', () {
      final s = _noRest();
      final n = dayNumber(day);
      final d = ShiftSchedule(
        name: s.name,
        anchorDate: s.anchorDate,
        classes: s.classes,
        cycle: s.cycle,
        teamCount: 1,
        teamNames: s.teamNames,
        teamOffsets: s.teamOffsets,
        dayOverrides: {n: kRestOverrideClassId},
      );
      final chain = ScheduleChain(fallback: d, fallbackId: 9);
      final res = salaryFor(
        config: const SalaryConfig(basicCents: 435000),
        from: DateTime.utc(2026, 1, 2),
        to: DateTime.utc(2026, 1, 2),
        chain: chain,
        isStatutory: (_) => false,
        isMakeup: (_) => false,
        isHolidaySpan: (_) => false,
      );
      expect(res.workDays, 0, reason: '-1 覆盖是休息日，不计出勤');
      expect(res.workMinutes, 0);
    });

    test('叠加轨写 -1 后 clearDayOverridesForSchedule 能清掉', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = AppRepository(db);
      final d = _noRest();
      await repo.saveSchedule(
        name: '主',
        anchorDate: d.anchorDate,
        classes: d.classes,
        cycle: d.cycle,
        makeCurrent: true,
        teamCount: 1,
        teamNames: d.teamNames,
        ourTeamIndex: 0,
        teamOffsets: d.teamOffsets,
      );
      final overlaySid = await repo.saveSchedule(
        name: '副',
        anchorDate: d.anchorDate,
        classes: const [
          ShiftClass(
              name: '夜班',
              abbr: '夜',
              startMinute: 20 * 60,
              endMinute: 8 * 60),
        ],
        cycle: const [0],
        makeCurrent: false,
        teamCount: 1,
        teamNames: d.teamNames,
        ourTeamIndex: 0,
        teamOffsets: d.teamOffsets,
      );
      await repo.addScheduleOverlay(scheduleId: overlaySid, label: '兼职');
      await repo.setDayOverridesForSchedule(overlaySid, [day],
          classId: kRestOverrideClassId);
      var chain = (await repo.getActiveSchedules())!.chain;
      expect(chain.overlays.single.shiftOn(day)!.isRest, isTrue);
      expect(chain.overlays.single.shiftOn(day)!.name, L10n.rest);
      // 主轨不受影响。
      expect(chain.shiftOn(day)!.isRest, isFalse);

      await repo.clearDayOverridesForSchedule(overlaySid, [day]);
      chain = (await repo.getActiveSchedules())!.chain;
      expect(chain.overlays.single.shiftOn(day)!.isRest, isFalse);
    });

    test('统计按休息日、闹钟不响', () async {
      final s = _noRest();
      final n = dayNumber(day);
      final d = ShiftSchedule(
        name: s.name,
        anchorDate: s.anchorDate,
        classes: s.classes,
        cycle: s.cycle,
        teamCount: 1,
        teamNames: s.teamNames,
        teamOffsets: s.teamOffsets,
        dayOverrides: {n: kRestOverrideClassId},
      );
      final chain = ScheduleChain(fallback: d, fallbackId: 9);
      final stats = shiftStatsFor(chain: chain, from: day, to: day);
      expect(stats.restDays, 1);
      expect(stats.workDays, 0);

      // 计划从起点前一天（offset 0 = 12/31）起算：1/2 对应 offset 2。
      final plan = planShiftAlarms(
        chain,
        from: DateTime(2026, 1, 1, 0),
        days: 4,
      );
      expect(plan.where((p) => p.offset == 2), isEmpty,
          reason: '休息日不排班次闹钟');
      expect(plan.where((p) => p.offset == 1), isNotEmpty);
    });
  });
}
