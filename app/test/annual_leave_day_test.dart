// app/test/annual_leave_day_test.dart
//
// 年假按「天」计 + 跨天夜班两天覆盖（2026-12-25 用户口径）：
//   · 年假最小 1 天（24 小时 = 1440 分钟），每个被勾选的日期记 1 天，不可拆；
//   · 跨天夜班的次日（「下夜班」= 休班）也要能落年假记录；
//   · 其他假别仍按分钟口径，原行为不变。
// 排班与数字均为虚构示例，不含任何真实工资信息。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/salary_calc.dart'
    show salaryForCalendarMonth;
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/domain/shift_stats.dart';
import 'package:shiftassistantpro/features/alarm/alarm_service.dart';

/// 四班两倒：白班 → 上夜班 → 下夜班（休）→ 大休；anchor 2026-09-28 使
/// 10/2 白班、10/3 上夜班（20:30–08:30）、10/4 下夜班（休）。
ShiftSchedule _fourShift() => ShiftSchedule(
      name: '四班两倒',
      anchorDate: DateTime.utc(2026, 9, 28),
      classes: const [
        ShiftClass(
            id: 1,
            name: '白班',
            abbr: '白',
            startMinute: 8 * 60 + 30,
            endMinute: 20 * 60 + 30,
            alarmEnabled: true,
            alarms: [ShiftAlarm(minute: 7 * 60 + 30)]),
        ShiftClass(
            id: 2,
            name: '上夜班',
            abbr: '夜',
            startMinute: 20 * 60 + 30,
            endMinute: 8 * 60 + 30,
            isNight: true,
            alarmEnabled: true,
            alarms: [ShiftAlarm(minute: 7 * 60 + 30)]),
        ShiftClass(id: 3, name: '下夜班', abbr: '休', isRest: true),
        ShiftClass(id: 4, name: '大休', abbr: '休', isRest: true),
      ],
      cycle: const [0, 1, 2, 3],
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );

const _sid = 77;

void main() {
  setUp(() => L10n.locale = 'zh');
  tearDown(() => L10n.locale = 'zh');

  final d3 = dayNumber(DateTime.utc(2026, 10, 3));
  final d4 = dayNumber(DateTime.utc(2026, 10, 4));

  test('年假写入值：每个日期 1 天 1440 分钟，休班 / 无班次也照写', () {
    expect(
        leaveWriteValues(
            leaveKind: 'annual',
            isFullDay: true,
            minutes: 0,
            shiftMinutes: 720),
        (minutes: 1440, days: 1));
    expect(
        leaveWriteValues(
            leaveKind: 'annual',
            isFullDay: false,
            minutes: 0,
            shiftMinutes: null),
        (minutes: 1440, days: 1),
        reason: '下夜班（休班）没有时长，年假仍按 1 天写');
    // 其他假别保持原分钟口径。
    expect(
        leaveWriteValues(
            leaveKind: 'sick',
            isFullDay: true,
            minutes: 0,
            shiftMinutes: 720),
        (minutes: 720, days: 0));
    expect(
        leaveWriteValues(
            leaveKind: 'personal',
            isFullDay: false,
            minutes: 240,
            shiftMinutes: 720),
        (minutes: 240, days: 0));
    expect(leaveWriteValues(leaveKind: 'sick', isFullDay: true, minutes: 0,
        shiftMinutes: null), isNull, reason: '休班整天分钟算不出 → 不写');
  });

  test('旧数据兼容：无 days 列的年假记录（720 / 1440 分钟）按 1 天解读', () {
    const legacy720 = DayExtra(
        leaveMinutes: 720, leaveKind: 'annual', leaveNote: null);
    expect(legacy720.effectiveLeaveDays, 1);
    const legacy1440 = DayExtra(leaveMinutes: 1440, leaveKind: 'annual');
    expect(legacy1440.effectiveLeaveDays, 1);
    const sick = DayExtra(leaveMinutes: 240, leaveKind: 'sick');
    expect(sick.effectiveLeaveDays, 0, reason: '非年假不按天');
    expect(annualLeaveDaysFromMinutes(720), 1);
    expect(annualLeaveDaysFromMinutes(2880), 2);
  });

  test('仓库：年假 days 随行落库，旧行读回 days=0 但 effectiveLeaveDays=1',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = AppRepository(db);
    await repo.setDayExtra(d3, DayExtraKind.leave, 1440,
        scheduleId: _sid, leaveKind: 'annual', days: 1);
    await repo.setDayExtra(d4, DayExtraKind.leave, 1440,
        scheduleId: _sid, leaveKind: 'annual', days: 1);
    var extras = await repo.listDayExtras();
    expect(extras[d3]![_sid]!.leaveDays, 1);
    expect(extras[d3]![_sid]!.effectiveLeaveDays, 1);
    expect(extras[d4]![_sid]!.leaveMinutes, 1440);
    expect(extras[d4]![_sid]!.leaveDays, 1);

    // 旧格式行（未写 days，默认 0）：按老 SQL 列插入模拟升级前的行。
    await db.customStatement(
      'INSERT INTO shift_day_extras (schedule_id, day, kind, minutes, leave_kind) '
      'VALUES (78, ?, 0, 720, ?)',
      [d3, 'annual'],
    );
    extras = await repo.listDayExtras();
    expect(extras[d3]![78]!.leaveDays, 0);
    expect(extras[d3]![78]!.effectiveLeaveDays, 1);
  });

  test('信息卡文案：年假显示「年假 N 天」，其他假别仍是小时（中英）', () {
    expect(L10n.extraLeaveLine(720, kind: 'annual'), '年假 1 天');
    expect(L10n.extraLeaveLine(1440, kind: 'annual', days: 1), '年假 1 天');
    expect(L10n.extraLeaveLine(1440, kind: 'annual', days: 2), '年假 2 天');
    expect(L10n.extraLeaveLine(240, kind: 'sick'), '病假 4小时');
    expect(L10n.dayExtraLine(1440, 0, leaveKind: 'annual'), '年假 1 天');
    expect(L10n.annualLeaveHint, contains('同时选中班次开始日与次日'));
    L10n.locale = 'en';
    expect(L10n.extraLeaveLine(1440, kind: 'annual', days: 1),
        'Annual leave 1 day');
    expect(L10n.extraLeaveLine(2880, kind: 'annual', days: 2),
        'Annual leave 2 days');
    expect(L10n.extraLeaveLine(240, kind: 'sick'), 'Sick leave 4h');
    expect(L10n.annualLeaveHint, contains('start day and the next day'));
  });

  test('统计与工资：11/4 上夜 + 11/5 下夜各休 1 天年假 → 整天请假不扣夜班计价',
      () {
    final chain = ScheduleChain(fallbackId: _sid, fallback: _fourShift());
    final d4 = dayNumber(DateTime.utc(2026, 11, 4));
    final d5 = dayNumber(DateTime.utc(2026, 11, 5));
    final extras = <int, Map<int, DayExtra>>{
      d4: {
        _sid: const DayExtra(
            leaveMinutes: 1440, leaveKind: 'annual', leaveDays: 1),
      },
      d5: {
        _sid: const DayExtra(
            leaveMinutes: 1440, leaveKind: 'annual', leaveDays: 1),
      },
    };
    final stats = shiftStatsFor(
      chain: chain,
      from: DateTime.utc(2026, 11, 1),
      to: DateTime.utc(2026, 11, 5),
      extras: extras,
    );
    expect(stats.fullLeaveDays, 1, reason: '11/4 上夜整天年假');
    expect(stats.leaveMinutes, 2880);
    expect(stats.leaveMinutesByKind['annual'], 2880);
    expect(stats.nightShiftDays, 0);
    expect(stats.workDays, 1, reason: '只有 11/3 白班出勤');

    // 日标准工时按 12 小时算，避免 12 小时班的工作日加班混进计价断言。
    const cfg = SalaryConfig(basicCents: 500000, dailyStandardMinutes: 720);
    final res = salaryForCalendarMonth(
      config: cfg,
      month: DateTime.utc(2026, 11, 1),
      chain: chain,
      extras: extras,
    );
    // 11 月共 14 个出勤日（白班 7 + 上夜 7）：11/4 上夜休年假 → 少 1 天出勤，
    // 11/5 下夜班本来就是休班、年假不重复扣。
    expect(res.workDays, 13);
    expect(res.nightShifts, 6, reason: '11/4 年假不算夜班出勤');
    final withoutLeave = salaryForCalendarMonth(
      config: cfg,
      month: DateTime.utc(2026, 11, 1),
      chain: chain,
    );
    expect(withoutLeave.workDays, 14);
    expect(withoutLeave.nightShifts, 7);
    // 年假扣款比例 100%：只按当天班次时长（上夜 720 分钟）扣 1 天，不是 1440 分钟。
    // 日标准工时 720 分钟下 1 天 = 1 天标准工资：
    // 500000 × 720 × 100 ÷ (2175 × 720) = 229.89 元 → 22989 分。
    final deducted = salaryForCalendarMonth(
      config: cfg.copyWith(leaveAnnualPercent: 100),
      month: DateTime.utc(2026, 11, 1),
      chain: chain,
      extras: extras,
    );
    expect(deducted.leaveDeductCents, 22989);
    expect(deducted.grossBeforeTaxCents,
        withoutLeave.grossBeforeTaxCents - 22989);
    final leaveLine = deducted.lines
        .firstWhere((l) => l.label == L10n.salaryLineLeaveDeduct);
    expect(leaveLine.detail, '年假 1 天');
    L10n.locale = 'en';
    final enDeducted = salaryForCalendarMonth(
      config: cfg.copyWith(leaveAnnualPercent: 100),
      month: DateTime.utc(2026, 11, 1),
      chain: chain,
      extras: extras,
    );
    expect(
      enDeducted.lines
          .firstWhere((l) => l.label == L10n.salaryLineLeaveDeduct)
          .detail,
      'Annual leave 1 day',
    );
    expect(L10n.salaryLeaveDetail(720), 'Leave 12h');
    L10n.locale = 'zh';
    expect(L10n.salaryLeaveDetail(720), '请假 12小时');
    expect(L10n.salaryLeaveDetail(720, annualDays: 1), '年假 1 天');
    expect(L10n.salaryLeaveDetail(1440, annualDays: 2), '年假 2 天');
  });

  test('混合假别明细：8h 白班年假（事实 480 分钟）+ 8h 事假 → 两段并列显示（中英）',
      () {
    // 八小时白班：11/2、11/3 白班，11/4 休（loop [0,0,1]）。
    final sched = ShiftSchedule(
      name: '八小时',
      anchorDate: DateTime.utc(2026, 11, 2),
      classes: const [
        ShiftClass(
            id: 1,
            name: '白班',
            abbr: '白',
            startMinute: 8 * 60,
            endMinute: 16 * 60),
        ShiftClass(id: 2, name: '休', abbr: '休', isRest: true),
      ],
      cycle: const [0, 0, 1],
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
    );
    final chain = ScheduleChain(fallbackId: _sid, fallback: sched);
    final extras = <int, Map<int, DayExtra>>{
      dayNumber(DateTime.utc(2026, 11, 2)): {
        _sid: const DayExtra(
            leaveMinutes: 1440, leaveKind: 'annual', leaveDays: 1),
      },
      dayNumber(DateTime.utc(2026, 11, 3)): {
        _sid: const DayExtra(leaveMinutes: 480, leaveKind: 'personal'),
      },
    };
    const cfg = SalaryConfig(
        basicCents: 500000,
        dailyStandardMinutes: 480,
        leaveAnnualPercent: 100);
    final res = salaryForCalendarMonth(
      config: cfg,
      month: DateTime.utc(2026, 11, 1),
      chain: chain,
      extras: extras,
    );
    final line =
        res.lines.firstWhere((l) => l.label == L10n.salaryLineLeaveDeduct);
    // 年假封顶后只占 480 分钟，剩下的 480 分钟是事假，不能被吞掉。
    expect(line.detail, '年假 1 天 · 请假 8小时');
    // 两段各按 480 分钟 × 100% 计：500000×480×100÷(2175×480) = 22988.5 → 22989 分。
    expect(res.leaveDeductCents, 22989 * 2);

    L10n.locale = 'en';
    final en = salaryForCalendarMonth(
      config: cfg,
      month: DateTime.utc(2026, 11, 1),
      chain: chain,
      extras: extras,
    );
    expect(en.lines.firstWhere((l) => l.label == L10n.salaryLineLeaveDeduct).detail,
        'Annual leave 1 day · Leave 8h');
  });

  test('闹钟抑制：10/3 上夜休年假（1440 分钟）→ 10/4 早间延续段闹钟也不排', () {
    final chain = ScheduleChain(fallbackId: _sid, fallback: _fourShift());
    List<ShiftAlarmPlan> plan(Map<int, Map<int, int>> leave) =>
        planShiftAlarms(
          chain,
          from: DateTime(2026, 10, 3),
          days: 3,
          leaveMinutes: leave,
        );
    final none = plan(const {});
    expect(none.any((p) => p.fireAt.day == 4 && p.fireAt.hour == 7),
        isTrue, reason: '不请假时 10/3 上夜班的 07:30 闹钟落在 10/4 早间');
    final leave = plan({
      d3: {_sid: 1440},
      d4: {_sid: 1440},
    });
    expect(leave.any((p) => p.fireAt.day == 4 && p.fireAt.hour == 7),
        isFalse, reason: '10/3 整天年假抑制该班次含次日的全部闹钟');
  });
}
