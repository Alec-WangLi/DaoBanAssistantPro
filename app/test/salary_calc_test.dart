// app/test/salary_calc_test.dart
//
// 工资计算纯函数的边界：四种计薪方式、12 小时班扣休息、工作日超 8h 150%、
// 休息日 200%、法定节假日另付 / 合计、调休抵扣顺序与「法定不可抵」、综合工时
// 超额、夜班按班 / 按小时、三类请假扣款、社保公积金、个税累计预扣、计件、
// 缺时长 / 空白表 / 多轨 scope / 逐日覆盖 / 跨零点夜班、金额取整。
//
// 基础配置：基本工资 4350.00 元（435000 分）→ 21.75 天 × 8h → 25.00 元/小时
// （2500 分）—— 正好整除，期望值能手算。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/piece_work.dart';
import 'package:shiftassistantpro/domain/salary_calc.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_items.dart';
import 'package:shiftassistantpro/domain/salary_tax.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/domain/shift_stats.dart';

const SalaryConfig _base = SalaryConfig(basicCents: 435000);

DateTime _d(int y, int m, int day) => DateTime.utc(y, m, day);
int _n(int y, int m, int day) => dayNumber(_d(y, m, day));

ShiftClass _work8({String name = '白', bool night = false}) => ShiftClass(
    name: name, abbr: '白', startMinute: 8 * 60, endMinute: 16 * 60,
    isNight: night);
ShiftClass _work12({String name = '大', bool night = false}) => ShiftClass(
    name: name, abbr: '大', startMinute: 8 * 60, endMinute: 20 * 60,
    isNight: night);
ShiftClass _rest() => const ShiftClass(name: '休', abbr: '休', isRest: true);

/// 单班次方案（cycle [0] 永远是 [c]）；anchor 为 1970-01-01 则每天同一班。
ShiftSchedule _always(ShiftClass c) => ShiftSchedule(
      name: 't',
      anchorDate: DateTime.utc(1970, 1, 1),
      classes: [c],
      cycle: const [0],
      teamCount: 1,
      teamNames: const ['一班'],
      ourTeamIndex: 0,
      teamOffsets: const [0],
    );

ScheduleChain _chain(ShiftSchedule s) =>
    ScheduleChain(fallback: s, fallbackId: 1);

/// 按天给定班次：`cycle[dayIndex]` 指向 [classes]。
ScheduleChain _cycleChain(
    List<ShiftClass> classes, List<int> cycle, DateTime anchor) {
  return _chain(ShiftSchedule(
    name: 't',
    anchorDate: anchor,
    classes: classes,
    cycle: cycle,
    teamCount: 1,
    teamNames: const ['一班'],
    ourTeamIndex: 0,
    teamOffsets: const [0],
  ));
}

bool _isStat(DateTime d) => d.month == 10 && d.day == 1;

/// 常用注入：只有 10/1 是法定日，其余不是调休补班、不在放假区间。
SalaryResult _calc({
  SalaryConfig config = _base,
  required DateTime from,
  required DateTime to,
  ScheduleChain? chain,
  Map<int, Map<int, DayExtra>> extras = const {},
  StatsScope scope = StatsScope.all,
  bool Function(DateTime)? isStatutory,
  bool Function(DateTime)? isMakeup,
  bool Function(DateTime)? isHolidaySpan,
  SalaryDayOverrides dayOverrides = const {},
  List<PieceEntry> pieceEntries = const [],
}) {
  return salaryFor(
    config: config,
    from: from,
    to: to,
    chain: chain,
    extras: extras,
    scope: scope,
    isStatutory: isStatutory ?? _isStat,
    isMakeup: isMakeup ?? (_) => false,
    isHolidaySpan: isHolidaySpan,
    dayOverrides: dayOverrides,
    pieceEntries: pieceEntries,
  );
}

void main() {
  setUp(() => L10n.locale = 'zh');

  test('小时工资 = 基本工资 ÷ 21.75 ÷ 8（整数除法半进位）', () {
    expect(hourlyWageCentsOf(_base), 2500);
    expect(salaryRoundDiv(5, 2), 3);
    expect(salaryRoundDiv(-5, 2), -3);
    expect(salaryRoundDiv(1, 0), 0);
    expect(
        hourlyWageCentsOf(const SalaryConfig(basicCents: 1000000)), 5747,
        reason: '10000 ÷ 21.75 ÷ 8 = 57.471… 元 → 5747 分');
    // 自定义计薪天数 22 天 / 日标准 7.5h。
    expect(
        hourlyWageCentsOf(const SalaryConfig(
            basicCents: 660000, monthPaidDaysCenti: 2200, dailyStandardMinutes: 450)),
        4000,
        reason: '6600 ÷ 22 ÷ 7.5 = 40 元');
  });

  test('12 小时班扣休息 60 分钟 → 8h 正常 + 3h 按 150%', () {
    final r = _calc(
      config: _base.copyWith(breakMinutesPerShift: 60, basicCents: 435000),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work12())),
    );
    expect(r.baseCents, 435000);
    expect(r.normalWorkedMinutes, 480);
    expect(r.overtimeWorkdayMinutes, 180);
    expect(r.overtimeCents, 11250, reason: '3h × 25 元 × 1.5 = 112.5 元');
    expect(r.grossBeforeTaxCents, 446250);
    expect(r.workDays, 1);
    expect(r.workMinutes, 660);
    expect(r.lines.first.label, L10n.salaryLineBasic);
    expect(r.lines.first.amountCents, 435000);
    final ot = r.lines.firstWhere((l) => l.label == L10n.salaryLineOvertimeWorkday);
    expect(ot.detail, contains('3小时'));
    expect(ot.detail, contains('150%'));
  });

  test('休息日加班按 200%；休假班次条目本身不算上班', () {
    final r = _calc(
      from: _d(2026, 11, 7), // 周六
      to: _d(2026, 11, 7),
      chain: _chain(_always(_rest())),
      extras: {
        _n(2026, 11, 7): {1: const DayExtra(overtimeMinutes: 120)},
      },
    );
    expect(r.baseCents, 435000);
    expect(r.overtimeRestMinutes, 120);
    expect(r.overtimeCents, 10000, reason: '2h × 25 元 × 2 = 100 元');
    expect(r.workDays, 1);
    final ot = r.lines.firstWhere((l) => l.label == L10n.salaryLineOvertimeRest);
    expect(ot.detail, contains('200%'));
  });

  test('法定节假日：另付 300%（默认）与合计 300% 两种口径', () {
    final chain = _chain(_always(_work12()));
    final extra = _calc(
      from: _d(2026, 10, 1),
      to: _d(2026, 10, 1),
      chain: chain,
    );
    expect(extra.overtimeHolidayMinutes, 720);
    expect(extra.overtimeCents, 90000, reason: '12h × 25 × 3 = 900 元');
    expect(extra.statutoryDaysWorked, 1);
    final ex = extra.lines.firstWhere(
        (l) => l.label == L10n.salaryLineOvertimeHoliday);
    expect(ex.detail, contains('300%'));
    expect(extra.grossBeforeTaxCents, 435000 + 90000);

    final total = _calc(
      config: _base.copyWith(holidayTotalMode: true),
      from: _d(2026, 10, 1),
      to: _d(2026, 10, 1),
      chain: chain,
    );
    expect(total.overtimeCents, 60000,
        reason: '合计 300%：月薪里已含 1 倍，额外只补 200% = 12h × 25 × 2');
    expect(
        total.lines
            .firstWhere((l) => l.label == L10n.salaryLineOvertimeHoliday)
            .detail,
        contains('200%'));
  });

  test('放假区间非当日的周六算休息日 200%；调休上班日算工作日', () {
    // 2026-10-03 周六（法定日由注入的 _isStat 排除，但落在放假区间里）。
    final r = _calc(
      from: _d(2026, 10, 3),
      to: _d(2026, 10, 3),
      isHolidaySpan: (d) => d.month == 10 && d.day <= 7,
      extras: {
        _n(2026, 10, 3): {0: const DayExtra(overtimeMinutes: 60)},
      },
    );
    expect(r.overtimeRestMinutes, 60);
    expect(r.overtimeCents, 5000, reason: '1h × 25 × 2 = 50 元');

    // 周日被调成上班日（isMakeup）：8h 班 → 全部算正常工时，不按 200%。
    final makeup = _calc(
      from: _d(2026, 11, 8),
      to: _d(2026, 11, 8),
      chain: _chain(_always(_work8())),
      isMakeup: (d) => d.month == 11 && d.day == 8,
    );
    expect(makeup.overtimeCents, 0);
    expect(makeup.normalWorkedMinutes, 480);
  });

  test('调休抵扣顺序：先抵工作日、再抵休息日，法定节假日不抵', () {
    // 11/2 周一 12h 班（480 正常 + 240 工作日加班）；
    // 11/3 周二 8h 班请调休 480 分钟（整天不来，调休 480 分钟）；
    // 11/4 周三 休息班次 + 另记加班 60 分钟（休息日加班）；
    // 10/1 法定日 12h 班（法定加班 720 分钟，不可抵）。
    final chain = _cycleChain(
      [_work12(), _work8(), _rest()],
      // 周期 1（单班方案按 cycle 循环）：上面三天分别用不同类，改成 3 天周期。
      const [0, 1, 2],
      _d(2026, 11, 2),
    );
    final extras = {
      _n(2026, 11, 3): {1: const DayExtra(leaveMinutes: 480, leaveKind: 'compensatory')},
      _n(2026, 11, 4): {1: const DayExtra(overtimeMinutes: 60)},
    };
    // 调休 480：抵工作日 240，剩 240 → 抵休息日 60 → 剩 180 未抵。
    final r = _calc(
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 4),
      chain: chain,
      extras: extras,
    );
    expect(r.overtimeWorkdayMinutes, 0);
    expect(r.overtimeRestMinutes, 0);
    expect(r.compOffsetWorkdayMinutes, 240);
    expect(r.compOffsetRestMinutes, 60);
    expect(r.uncoveredCompMinutes, 180);
    expect(r.overtimeCents, 0);
    expect(r.warnings, contains(L10n.salaryWarnCompUncovered(180)));
    expect(r.leaveDeductCents, 0, reason: '调休不扣钱');
    expect(r.days[1].workedMinutes, 0, reason: '整天调休，出勤工时 0');

    // 法定日单独算：加一天 10/1 法定班（不在循环里 —— 用单日链）。
    final hol = _calc(
      from: _d(2026, 10, 1),
      to: _d(2026, 10, 1),
      chain: _chain(_always(_work12())),
      extras: {
        _n(2026, 10, 1): {
          1: const DayExtra(leaveMinutes: 0, overtimeMinutes: 0),
        },
      },
    );
    expect(hol.overtimeCents, 90000, reason: '法定日 300% 不受调休影响');
  });

  test('工作日没有加班时，请调休不扣钱、只报「未抵」', () {
    final r = _calc(
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work8())),
      extras: {
        _n(2026, 11, 2): {
          1: const DayExtra(leaveMinutes: 240, leaveKind: 'compensatory'),
        },
      },
    );
    expect(r.compOffsetWorkdayMinutes, 0);
    expect(r.uncoveredCompMinutes, 240);
    expect(r.normalWorkedMinutes, 240, reason: '8h 班请 4h 调休 → 出勤 4h');
    expect(r.leaveDeductCents, 0);
    expect(r.overtimeCents, 0);
    expect(r.warnings, contains(L10n.salaryWarnCompUncovered(240)));
  });

  test('综合工时：超月标准按 150%，休息日不单独 200%，法定日单独 300% 不并入超额', () {
    final cfg = _base.copyWith(
      comprehensive: true,
      monthlyStandardMinutes: 960, // 16h
      breakMinutesPerShift: 0,
    );
    // 11/2 周一 8h 班、11/3 周二 8h 班、11/4 周三休息 + 另记 8h 加班、
    // 10/1 法定日 8h 班（用单日链另测）。
    final chain = _cycleChain(
      [_work8(), _work8(), _rest()],
      const [0, 1, 2],
      _d(2026, 11, 2),
    );
    final r = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 3),
      chain: chain,
    );
    // 16h = 标准 16h → 无超额。
    expect(r.overtimeCents, 0);
    expect(r.overtimeWorkdayMinutes, 0);

    final restDay = _calc(
      config: cfg,
      from: _d(2026, 11, 4),
      to: _d(2026, 11, 4),
      chain: chain,
      extras: {
        _n(2026, 11, 4): {1: const DayExtra(overtimeMinutes: 480)},
      },
    );
    // 单日 8h < 标准 16h → 不超额，休息日也不给 200%。
    expect(restDay.overtimeCents, 0);
    expect(restDay.overtimeRestMinutes, 0);

    // 一个月：8h 工作日 + 8h 休息日加班 + 8h 工作日 = 24h；标准 16h → 超额 8h。
    final month = _calc(
      config: cfg.copyWith(monthlyStandardMinutes: 480), // 8h 标准
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 4),
      chain: chain,
      extras: {
        _n(2026, 11, 4): {1: const DayExtra(overtimeMinutes: 480)},
      },
    );
    // 总 24h − 标准 8h = 16h 超额 × 25 × 1.5 = 600 元。
    expect(month.overtimeWorkdayMinutes, 960);
    expect(month.overtimeRestMinutes, 0);
    expect(month.overtimeCents, 60000);
    expect(month.lines.last.label, L10n.salaryLineOvertimeComprehensive);

    // 法定日 8h：不并入超额（月标准 8h），单独 300% = 600 元。
    final hol = _calc(
      config: cfg.copyWith(monthlyStandardMinutes: 480),
      from: _d(2026, 10, 1),
      to: _d(2026, 10, 1),
      chain: _chain(_always(_work8())),
    );
    expect(hol.overtimeCents, 60000, reason: '8h × 25 × 3 = 600 元');
    expect(hol.overtimeHolidayMinutes, 480);
    expect(hol.overtimeWorkdayMinutes, 0);
    expect(hol.lines.last.label, L10n.salaryLineOvertimeHoliday);
  });

  test('夜班津贴：按班 / 按小时两种', () {
    final night = _cycleChain(
      [_work12(name: '夜', night: true), _rest()],
      const [0, 1],
      _d(2026, 11, 2),
    );
    // 11/2、11/4 两个夜班（周期 2：周一 11/2、周三 11/4）。
    final perShift = _calc(
      config: _base.copyWith(
          nightAllowanceCents: 3000, nightMode: NightAllowanceMode.perShift),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 4),
      chain: night,
    );
    expect(perShift.nightShifts, 2);
    expect(perShift.nightMinutes, 1440);
    expect(perShift.allowanceCents, 6000, reason: '2 班 × 30 元');
    // 12h 班每天还有 4h 工作日加班（4h × 25 × 1.5 = 150 元/天，2 天 300 元）。
    expect(perShift.overtimeCents, 30000);
    expect(perShift.grossBeforeTaxCents, 435000 + 6000 + 30000);

    final perHour = _calc(
      config: _base.copyWith(
          nightAllowanceCents: 500, nightMode: NightAllowanceMode.perHour),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 4),
      chain: night,
    );
    expect(perHour.allowanceCents, 12000, reason: '24h × 5 元');
  });

  test('请假扣款：年假 / 调休 0，事假 100%，病假按设置比例', () {
    final chain = _chain(_always(_work8()));
    SalaryResult withKind(String kind, {int percent = 100}) => _calc(
          config: _base.copyWith(
            leavePersonalPercent: 100,
            leaveSickPercent: percent,
          ),
          from: _d(2026, 11, 2),
          to: _d(2026, 11, 2),
          chain: chain,
          extras: {
            _n(2026, 11, 2): {
              1: DayExtra(leaveMinutes: 240, leaveKind: kind),
            },
          },
        );
    expect(withKind('annual').leaveDeductCents, 0);
    expect(withKind('annual').normalWorkedMinutes, 240);
    expect(withKind('personal').leaveDeductCents, 10000,
        reason: '4h × 25 元 = 100 元');
    expect(withKind('sick', percent: 50).leaveDeductCents, 5000);
    expect(withKind('sick', percent: 50).grossBeforeTaxCents, 435000 - 5000);
    expect(withKind('other').leaveDeductCents, 10000);
    final r = withKind('personal');
    expect(r.lines.last.label, L10n.salaryLineLeaveDeduct);
    expect(r.lines.last.isDeduction, isTrue);
    expect(r.lines.last.detail, contains('4小时'));
  });

  test('时薪制：没有排班也能按记录算；休息日 200%、法定日 300%', () {
    final cfg = const SalaryConfig(
      mode: SalaryPayMode.hourly,
      hourlyRateCents: 3000,
    );
    final r = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 7),
      extras: {
        _n(2026, 11, 2): {0: const DayExtra(overtimeMinutes: 480)}, // 周一
        _n(2026, 11, 7): {0: const DayExtra(overtimeMinutes: 240)}, // 周六
      },
    );
    expect(r.workDays, 2);
    expect(r.workMinutes, 720);
    expect(r.normalWorkedMinutes, 480);
    expect(r.overtimeRestMinutes, 240);
    expect(r.overtimeCents, 48000,
        reason: '8h×30 = 240 元 + 4h×30×2 = 240 元');
    expect(r.lines.single.label, L10n.salaryLineHourlyPay);
    expect(r.lines.single.detail, contains('12小时'));
    expect(r.lines.single.detail, contains('¥30'));
    expect(r.days.where((d) => d.payCents > 0).length, 2);

    final hol = _calc(
      config: cfg,
      from: _d(2026, 10, 1),
      to: _d(2026, 10, 1),
      extras: {
        _n(2026, 10, 1): {0: const DayExtra(overtimeMinutes: 240)},
      },
    );
    expect(hol.overtimeCents, 36000, reason: '4h × 30 × 3 = 360 元');
    expect(hol.overtimeHolidayMinutes, 240);
  });

  test('时薪制：有排班时按排班工时，日标准内 100%、超出按 150%', () {
    final cfg = const SalaryConfig(
      mode: SalaryPayMode.hourly,
      hourlyRateCents: 3000,
    );
    final r = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work12())),
    );
    expect(r.workMinutes, 720);
    expect(r.normalWorkedMinutes, 480);
    expect(r.overtimeWorkdayMinutes, 240);
    expect(r.overtimeCents, 42000, reason: '8h×30 + 4h×30×1.5 = 240+180');
    // 没填时薪时退回「加班基数折算」：基本工资 4350 → 25 元/h。
    final fallback = _calc(
      config: const SalaryConfig(
        mode: SalaryPayMode.hourly,
        basicCents: 435000,
      ),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work8())),
    );
    expect(fallback.overtimeCents, 20000, reason: '8h × 25 元');
    // 没有任何记录：给出「没有工时」提示。
    final empty = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
    );
    expect(empty.warnings, contains(L10n.salaryWarnNoHours));
    expect(empty.grossBeforeTaxCents, 0);
    // 时薪 0：提示去填时薪。
    final noRate = _calc(
      config: const SalaryConfig(mode: SalaryPayMode.hourly),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      extras: {
        _n(2026, 11, 2): {0: const DayExtra(overtimeMinutes: 60)},
      },
    );
    expect(noRate.warnings, contains(L10n.salaryWarnNoHourly));
  });

  test('日薪制：按出勤天计；工作日超时另付；休息日不另加；法定日合计 300%', () {
    const cfg = SalaryConfig(mode: SalaryPayMode.daily, dailyRateCents: 30000);
    final twoDays = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 3),
      extras: {
        _n(2026, 11, 2): {0: const DayExtra(overtimeMinutes: 480)},
        _n(2026, 11, 3): {0: const DayExtra(overtimeMinutes: 480)},
      },
    );
    expect(twoDays.workDays, 2);
    expect(twoDays.baseCents, 60000);
    expect(twoDays.overtimeCents, 0);
    expect(twoDays.lines.single.label, L10n.salaryLineDailyPay);

    final overtime = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      extras: {
        _n(2026, 11, 2): {0: const DayExtra(overtimeMinutes: 600)},
      },
    );
    // 10h：日薪 300 + 超 2h × (300÷8=37.5) × 1.5 = 112.5 元。
    expect(overtime.baseCents, 30000);
    expect(overtime.overtimeCents, 11250);
    expect(overtime.overtimeWorkdayMinutes, 120);
    expect(overtime.lines.map((l) => l.label),
        [L10n.salaryLineDailyPay, L10n.salaryLineOvertimeWorkday]);

    final weekend = _calc(
      config: cfg,
      from: _d(2026, 11, 7),
      to: _d(2026, 11, 7),
      extras: {
        _n(2026, 11, 7): {0: const DayExtra(overtimeMinutes: 480)},
      },
    );
    expect(weekend.baseCents, 30000);
    expect(weekend.overtimeCents, 0, reason: '日薪工按天拿钱，休息日不单独 200%');

    final hol = _calc(
      config: cfg,
      from: _d(2026, 10, 1),
      to: _d(2026, 10, 1),
      extras: {
        _n(2026, 10, 1): {0: const DayExtra(overtimeMinutes: 480)},
      },
    );
    expect(hol.baseCents, 30000);
    expect(hol.overtimeCents, 60000, reason: '日薪之外再补 200% → 合计 300% = 900 元');
    expect(hol.grossBeforeTaxCents, 90000);

    final empty = _calc(config: cfg, from: _d(2026, 11, 2), to: _d(2026, 11, 2));
    expect(empty.warnings, contains(L10n.salaryWarnNoDays));
    final noRate = _calc(
      config: const SalaryConfig(mode: SalaryPayMode.daily),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      extras: {
        _n(2026, 11, 2): {0: const DayExtra(overtimeMinutes: 480)},
      },
    );
    expect(noRate.warnings, contains(L10n.salaryWarnNoDaily));
  });

  test('计件制：工序聚合、单价快照、区间过滤、忽略 0 件', () {
    const cfg = SalaryConfig(mode: SalaryPayMode.piece);
    final entries = [
      PieceEntry(day: _n(2026, 11, 2), processName: '车缝', unitPriceCents: 250, count: 100),
      PieceEntry(day: _n(2026, 11, 2), processName: '包装', unitPriceCents: 400, count: 50),
      PieceEntry(day: _n(2026, 11, 3), processName: '车缝', unitPriceCents: 250, count: 200),
      PieceEntry(day: _n(2026, 11, 3), processName: '车缝', unitPriceCents: 250, count: 0),
      PieceEntry(day: _n(2026, 12, 1), processName: '车缝', unitPriceCents: 250, count: 999),
    ];
    final r = _calc(
      config: cfg,
      from: _d(2026, 11, 1),
      to: _d(2026, 11, 30),
      pieceEntries: entries,
    );
    expect(r.grossBeforeTaxCents, 95000, reason: '300×2.5 + 50×4 = 750 + 200 元');
    expect(r.pieceEntries, hasLength(3));
    expect(r.pieceEntries.first.day, _n(2026, 11, 2));
    final byLabel = {for (final l in r.lines) l.label: l.amountCents};
    expect(byLabel, {'车缝': 75000, '包装': 20000});
    expect(r.overtimeCents, 95000);

    final empty = _calc(
      config: cfg,
      from: _d(2026, 11, 1),
      to: _d(2026, 11, 30),
    );
    expect(empty.warnings, contains(L10n.salaryWarnNoPieces));
    expect(empty.grossBeforeTaxCents, 0);
    expect(empty.isEmpty, isTrue);
  });

  test('社保公积金（个人）：默认比例 8/2/0.5/12%，基数夹上下限', () {
    // 没有排班的 1 月：应发 = 基本工资 10000 元。
    const cfg = SalaryConfig(
      basicCents: 1000000,
      socialEnabled: true,
    );
    final r = _calc(config: cfg, from: _d(2026, 1, 1), to: _d(2026, 1, 31));
    expect(r.grossBeforeTaxCents, 1000000);
    expect(r.socialCents, 105000, reason: '10000 × (8% + 2% + 0.5%) = 1050 元');
    expect(r.housingFundCents, 120000, reason: '10000 × 12% = 1200 元');
    expect(r.netCents, 775000);
    expect(r.hasDeductions, isTrue);

    final capped = _calc(
      config: cfg.copyWith(socialBaseMaxCents: 600000),
      from: _d(2026, 1, 1),
      to: _d(2026, 1, 31),
    );
    expect(capped.socialCents, 63000, reason: '基数封顶 6000 × 10.5%');
    expect(capped.housingFundCents, 72000);
    final floored = _calc(
      config: cfg.copyWith(socialBaseMinCents: 800000, socialBaseMode: SocialBaseMode.manual, socialBaseManualCents: 300000),
      from: _d(2026, 1, 1),
      to: _d(2026, 1, 31),
    );
    expect(floored.socialCents, 84000, reason: '基数抬高到 8000 × 10.5%');
    // 工作日的应发（含加班）参与「按应发」基数。
    final withOt = _calc(
      config: cfg.copyWith(breakMinutesPerShift: 0),
      from: _d(2026, 1, 2), // 周五，8h 班无加班 → 应发仍是 10000
      to: _d(2026, 1, 2),
      chain: _chain(_always(_work8())),
    );
    expect(withOt.grossBeforeTaxCents, 1000000);
  });

  test('个税累计预扣：5000 减除、专项附加、税率表与「此前已预扣」', () {
    expect(cumulativeTaxCents(0), 0);
    expect(cumulativeTaxCents(-100), 0);
    expect(cumulativeTaxCents(500000), 15000, reason: '5000 × 3% = 150 元');
    expect(cumulativeTaxCents(3600000), 108000, reason: '36000 × 3%');
    expect(cumulativeTaxCents(14400000), 1188000,
        reason: '144000 × 10% − 2520');
    expect(cumulativeTaxCents(30000000), 4308000,
        reason: '300000 × 20% − 16920');
    expect(cumulativeTaxCents(100000000), 26808000,
        reason: '100 万 × 45% − 181920 = 268080 元');

    const cfg = SalaryConfig(basicCents: 1000000, taxEnabled: true);
    // 1 月：应发 10000，减除 5000 → 应纳税所得额 5000 → 税 150 元。
    final jan = _calc(config: cfg, from: _d(2026, 1, 1), to: _d(2026, 1, 31));
    expect(jan.taxCents, 15000);
    expect(jan.netCents, 985000);
    expect(jan.lines.last.label, L10n.salaryLineTax);

    // 专项附加扣除 1000 元/月 → 应纳税所得额 4000 → 120 元。
    final special = _calc(
      config: cfg.copyWith(taxSpecialMonthlyCents: 100000),
      from: _d(2026, 1, 1),
      to: _d(2026, 1, 31),
    );
    expect(special.taxCents, 12000);

    // 社保 + 个税一起：应发 10000 − 社保 1050 − 公积金 1200 = 7750 元，
    // 减 5000 → 2750 → 税 82.5 元 = 8250 分。
    final both = _calc(
      config: cfg.copyWith(socialEnabled: true),
      from: _d(2026, 1, 1),
      to: _d(2026, 1, 31),
    );
    expect(both.taxCents, 8250);
    expect(both.netCents, 1000000 - 225000 - 8250);

    // 2 月：用 taxContextForMonth 拿 1 月的应发与预扣 —— 累计 taxable 10000 →
    // 累计税 300 元 − 已预扣 150 元 = 150 元。
    final ctx = taxContextForMonth(config: cfg, monthOf: _d(2026, 2, 1));
    expect(ctx.priorGross, [1000000]);
    expect(ctx.withheld, 15000);
    final feb = salaryFor(
      config: cfg,
      from: _d(2026, 2, 1),
      to: _d(2026, 2, 28),
      priorGross: ctx.priorGross,
      withheldSoFarCents: ctx.withheld,
      isStatutory: _isStat,
      isMakeup: (_) => false,
    );
    expect(feb.taxCents, 15000);

    // 年中开始用：填了「此前已预扣」以它为准（500 元 > 累计 300 元 → 本月不预扣）。
    final mid = salaryFor(
      config: cfg.copyWith(taxPriorWithheldCents: 50000),
      from: _d(2026, 2, 1),
      to: _d(2026, 2, 28),
      isStatutory: _isStat,
      isMakeup: (_) => false,
    );
    expect(mid.taxCents, 0);
    final ctxMid = taxContextForMonth(
        config: cfg.copyWith(taxPriorWithheldCents: 50000),
        monthOf: _d(2026, 2, 1));
    expect(ctxMid.withheld, 50000);
  });

  test('金额按分钟汇总后统一取整到分（半进位）', () {
    final r = _calc(
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work8())),
      extras: {
        _n(2026, 11, 2): {1: const DayExtra(overtimeMinutes: 1)},
      },
    );
    // 1 分钟 × 2500 分 × 150% ÷ 60 = 62.5 → 63 分。
    expect(r.overtimeWorkdayMinutes, 1);
    expect(r.overtimeCents, 63);
  });

  test('缺时长、空白表、未排班：计数与提示', () {
    const noTime = ShiftClass(name: '没设时间');
    final missing = _calc(
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(noTime)),
    );
    expect(missing.missingTimeDays, 1);
    expect(missing.workMinutes, 0);
    expect(missing.warnings, contains(L10n.salaryWarnMissingTime(1)));
    expect(missing.grossBeforeTaxCents, 435000, reason: '月薪照发基本工资');

    final blankSchedule = ShiftSchedule(
      name: '法定',
      anchorDate: _d(2026, 1, 1),
      classes: const [],
      cycle: const [],
      teamCount: 1,
      teamNames: const ['一班'],
      ourTeamIndex: 0,
      teamOffsets: const [0],
    );
    final blank = _calc(
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 3),
      chain: _chain(blankSchedule),
    );
    expect(blank.blankDays, 2);
    expect(blank.unscheduledDays, 0);

    final none = _calc(from: _d(2026, 11, 2), to: _d(2026, 11, 3));
    expect(none.unscheduledDays, 2);
    expect(none.blankDays, 0);
  });

  test('逐日覆盖：手动指定日期性质优先于法定 / 排班', () {
    final chain = _chain(_always(_work12()));
    final r = _calc(
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: chain,
      dayOverrides: const {1: SalaryDayKind.workday},
    );
    // 用真实 dayNumber 作键：这里先拿 11/2 的键重建一次。
    final r2 = _calc(
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: chain,
      dayOverrides: {_n(2026, 11, 2): SalaryDayKind.restday},
    );
    expect(r2.overtimeRestMinutes, 720);
    expect(r2.overtimeWorkdayMinutes, 0);
    expect(r2.overtimeCents, 60000, reason: '12h × 25 × 2 = 600 元');
    expect(r.overtimeWorkdayMinutes, 240, reason: '不存在的键不生效，仍是工作日');
  });

  test('跨零点夜班整段归上班开始那天；跨月也不拆', () {
    final night = ShiftClass(
        name: '夜', abbr: '夜', startMinute: 20 * 60 + 30, endMinute: 8 * 60 + 30, isNight: true);
    // 2026-10-31 周六上夜班，11/1 周日休息。
    final oct31 = _calc(
      from: _d(2026, 10, 31),
      to: _d(2026, 10, 31),
      chain: _chain(_always(night)),
      isStatutory: (_) => false,
    );
    expect(oct31.workMinutes, 720, reason: '12h 班整段归 10/31：8h 正常 + 4h 加班');
    expect(oct31.normalWorkedMinutes, 480);
    expect(oct31.overtimeWorkdayMinutes, 240);
    expect(oct31.nightShifts, 1);
    final nov1 = _calc(
      from: _d(2026, 11, 1),
      to: _d(2026, 11, 1),
      chain: _chain(_always(night)),
      isStatutory: (_) => false,
    );
    expect(nov1.workMinutes, 720, reason: '每天都排了夜班 —— 周日也是新的一班');
    // 用周期排班证实归属：10/31 夜班、11/1 休班。
    final chain = _cycleChain([night, _rest()], const [0, 1], _d(2026, 10, 31));
    final last = _calc(
      from: _d(2026, 10, 31),
      to: _d(2026, 10, 31),
      chain: chain,
      isStatutory: (_) => false,
    );
    final first = _calc(
      from: _d(2026, 11, 1),
      to: _d(2026, 11, 1),
      chain: chain,
      isStatutory: (_) => false,
    );
    expect(last.workMinutes, 720, reason: '10/31 20:30–11/1 08:30 全算 10 月');
    expect(last.nightShifts, 1);
    expect(first.workMinutes, 0, reason: '11/1 是休班，不把前一天夜班的后半段再算一次');
    expect(first.nightShifts, 0);
    expect(first.workDays, 0);
  });

  test('多轨 scope：主排班 / 叠加排班 / 全部各自统计', () {
    final primary = ShiftSchedule(
      name: '主',
      anchorDate: _d(2026, 1, 1),
      classes: [_work8()],
      cycle: const [0],
      teamCount: 1,
      teamNames: const ['一班'],
      ourTeamIndex: 0,
      teamOffsets: const [0],
    );
    final overlaySched = ShiftSchedule(
      name: '兼',
      anchorDate: _d(2026, 1, 1),
      classes: [_work12()],
      cycle: const [0],
      teamCount: 1,
      teamNames: const ['一班'],
      ourTeamIndex: 0,
      teamOffsets: const [0],
    );
    final chain = ScheduleChain(
      fallback: primary,
      fallbackId: 1,
      overlays: [
        ScheduleOverlay(
          id: 7,
          scheduleId: 2,
          schedule: overlaySched,
          enabled: true,
        ),
      ],
    );
    final d = _d(2026, 11, 2);
    final all = _calc(from: d, to: d, chain: chain);
    expect(all.normalWorkedMinutes, 480);
    expect(all.overtimeWorkdayMinutes, 720,
        reason: '主 8h + 兼 12h = 20h：8h 正常 + 12h 加班');
    final mainOnly = _calc(from: d, to: d, chain: chain, scope: StatsScope.primary);
    expect(mainOnly.normalWorkedMinutes, 480);
    expect(mainOnly.overtimeWorkdayMinutes, 0);
    expect(mainOnly.nightShifts, 0);
    final overlayOnly =
        _calc(from: d, to: d, chain: chain, scope: const StatsScope.overlay(7));
    expect(overlayOnly.normalWorkedMinutes, 480);
    expect(overlayOnly.overtimeWorkdayMinutes, 240);
    // 叠加的请假记在叠加自己的方案 id 下。
    final withLeave = _calc(
      from: d,
      to: d,
      chain: chain,
      scope: const StatsScope.overlay(7),
      extras: {
        _n(2026, 11, 2): {
          2: const DayExtra(leaveMinutes: 240, leaveKind: 'personal'),
        },
      },
    );
    expect(withLeave.normalWorkedMinutes, 480,
        reason: '12h 班请 4h → 8h 实际，正好是日标准');
    expect(withLeave.leaveDeductCents, 10000);
  });

  test('salaryDayKindOf：五层优先级', () {
    final sat = _d(2026, 11, 7);
    expect(
        salaryDayKindOf(sat,
            hasShiftEntry: false, hasWorkingShift: false, isStatutory: (_) => false, isMakeup: (_) => false),
        SalaryDayKind.restday);
    expect(
        salaryDayKindOf(sat,
            hasShiftEntry: true, hasWorkingShift: true, isStatutory: (_) => false, isMakeup: (_) => false),
        SalaryDayKind.workday,
        reason: '倒班的人周六排了班就是工作日');
    expect(
        salaryDayKindOf(sat,
            hasShiftEntry: true,
            hasWorkingShift: false,
            isStatutory: (_) => false,
            isMakeup: (_) => false),
        SalaryDayKind.restday);
    expect(
        salaryDayKindOf(sat,
            hasShiftEntry: false,
            hasWorkingShift: false,
            override: SalaryDayKind.workday,
            isStatutory: (_) => true,
            isMakeup: (_) => true),
        SalaryDayKind.workday,
        reason: '手动覆盖最优先');
    expect(
        salaryDayKindOf(sat,
            hasShiftEntry: true, hasWorkingShift: true, isStatutory: (_) => true, isMakeup: (_) => false),
        SalaryDayKind.statutoryHoliday);
    expect(
        salaryDayKindOf(sat,
            hasShiftEntry: false, hasWorkingShift: false, isStatutory: (_) => false, isMakeup: (_) => true),
        SalaryDayKind.workday,
        reason: '调休补班算工作日');
    // 不注入时的真实法定表：2026 国庆 10/1 是法定当天，10/4（周日）是休息日。
    expect(
        salaryDayKindOf(_d(2026, 10, 1),
            hasShiftEntry: false, hasWorkingShift: false),
        SalaryDayKind.statutoryHoliday);
    expect(
        salaryDayKindOf(_d(2026, 10, 4),
            hasShiftEntry: false, hasWorkingShift: false),
        SalaryDayKind.restday);
    expect(
        salaryDayKindOf(_d(2026, 11, 2),
            hasShiftEntry: false, hasWorkingShift: false),
        SalaryDayKind.workday);
  });

  test('combineSalaryResults：年视图按月相加、明细按标签合并', () {
    final jan = _calc(from: _d(2026, 1, 1), to: _d(2026, 1, 31));
    final chain = _chain(_always(_work12()));
    final feb = _calc(
      from: _d(2026, 2, 2),
      to: _d(2026, 2, 2),
      chain: chain,
      config: _base.copyWith(breakMinutesPerShift: 60),
    );
    final sum = combineSalaryResults([jan, feb]);
    expect(sum.grossBeforeTaxCents,
        jan.grossBeforeTaxCents + feb.grossBeforeTaxCents);
    expect(sum.netCents, jan.netCents + feb.netCents);
    expect(sum.overtimeWorkdayMinutes, 180);
    expect(sum.lines.map((l) => l.label), contains(L10n.salaryLineOvertimeWorkday));
    expect(sum.fromDay, jan.fromDay);
    expect(sum.toDay, feb.toDay);
    expect(combineSalaryResults([jan]), jan);
  });

  test('combineSalaryResults：年视图里只要有一个月有记录，就不提示「没有…记录」', () {
    const pieceBase = SalaryConfig(mode: SalaryPayMode.piece);
    final jan =
        _calc(config: pieceBase, from: _d(2026, 1, 1), to: _d(2026, 1, 31));
    final dec = _calc(
      config: pieceBase,
      from: _d(2026, 12, 1),
      to: _d(2026, 12, 31),
      pieceEntries: [
        PieceEntry(
          processId: 1,
          day: _n(2026, 12, 22),
          processName: 'A1',
          unitPriceCents: 250,
          count: 3,
        ),
      ],
    );
    expect(dec.warnings, isNot(contains(L10n.salaryWarnNoPieces)));
    expect(dec.lines.last.detail, L10n.salaryPieceDetail(3, '¥7.50'));
    final sum = combineSalaryResults([jan, dec]);
    expect(sum.grossBeforeTaxCents, 750);
    expect(sum.warnings, isNot(contains(L10n.salaryWarnNoPieces)),
        reason: '12 月有计件记录，1 月的空月提示不该带到年视图');

    final empty = combineSalaryResults([
      jan,
      _calc(config: pieceBase, from: _d(2026, 2, 1), to: _d(2026, 2, 28)),
    ]);
    expect(empty.warnings, contains(L10n.salaryWarnNoPieces),
        reason: '整段时间都没有记录才提示');
  });

  test('parseYuanToCents / formatYuan', () {
    expect(parseYuanToCents('4350'), 435000);
    expect(parseYuanToCents('4350.5'), 435050);
    expect(parseYuanToCents('4,350.50'), 435050);
    expect(parseYuanToCents('¥12.34'), 1234);
    expect(parseYuanToCents(''), 0);
    expect(parseYuanToCents('-1'), isNull);
    expect(parseYuanToCents('abc'), isNull);
    expect(formatYuan(435000), '¥4,350');
    expect(formatYuan(435050), '¥4,350.50');
    expect(formatYuan(435005), '¥4,350.05');
    expect(formatYuan(100, withSymbol: false), '1');
    expect(formatYuan(-150), '-¥1.50');
    expect(formatYuanPlain(435050), '4350.50');
  });

  test('区间颠倒返回空结果；配置未填给出提示', () {
    final bad = _calc(from: _d(2026, 11, 3), to: _d(2026, 11, 2));
    expect(bad.isEmpty, isTrue);
    expect(bad.grossBeforeTaxCents, 0);
    final noBasic = _calc(
      config: const SalaryConfig(),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
    );
    expect(noBasic.warnings, contains(L10n.salaryWarnNoBasic));
  });

  // ── v0.15.7：奖金 / 按月补发补扣 / 企业年金 / 其他税前扣除 / 次月发加班 /
  //    综合工时「当月法定工作日 × 日标准」 / 小时工资整数分子一次算完 ──────────

  test('v0.15.7 小时工资用整数分子一次算完：5000 元 ÷ 21.75 ÷ 8 的 1h 150%', () {
    const cfg = SalaryConfig(basicCents: 500000);
    // 精确：5000 × 1 × 1.5 ÷ (21.75 × 8) = 43.1034… 元 → 4310 分。
    expect(salaryPayCentsForMinutes(cfg, 60, 150), 4310);
    expect(salaryPayCentsForMinutes(cfg, 480, 100), 22989);
    expect(salaryPayCentsForMinutes(cfg, 0, 150), 0);
    expect(salaryPayCentsForMinutes(cfg, 60, 0), 0);
    // 4350 元 → 25 元/小时，整除不受影响。
    expect(salaryPayCentsForMinutes(_base, 180, 150), 11250);

    // 月薪制 1 小时工作日加班：按整数分子算 43.10 元（不是先舍成 28.74 × 1.5）。
    final r = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work8())),
      extras: {
        _n(2026, 11, 2): {1: const DayExtra(overtimeMinutes: 60)},
      },
    );
    expect(r.overtimeWorkdayMinutes, 60);
    expect(r.overtimeCents, 4310);
  });

  test('v0.15.7 奖金进应发与明细；按月补发 / 补扣只作用于对应月份', () {
    final cfg = _base.copyWith(
      bonusCents: 100000,
      monthAdjustments: const {202611: 8000, 202610: -4000},
    );
    final nov = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work8())),
    );
    expect(nov.bonusCents, 100000);
    expect(nov.adjustCents, 8000);
    expect(nov.grossBeforeTaxCents, 435000 + 100000 + 8000);
    expect(nov.lines.firstWhere((l) => l.label == L10n.salaryLineBonus).amountCents,
        100000);
    final back = nov.lines.firstWhere((l) => l.label == L10n.salaryLineBackPay);
    expect(back.amountCents, 8000);
    expect(back.isDeduction, isFalse);

    // 10 月的补扣 -40 元：只影响 10 月，11 月不重复计。
    final oct = _calc(
      config: cfg,
      from: _d(2026, 10, 2),
      to: _d(2026, 10, 2),
      chain: _chain(_always(_work8())),
    );
    expect(oct.adjustCents, -4000);
    expect(oct.grossBeforeTaxCents, 435000 + 100000 - 4000);
    final deduct =
        oct.lines.firstWhere((l) => l.label == L10n.salaryLineBackDeduct);
    expect(deduct.amountCents, 4000);
    expect(deduct.isDeduction, isTrue);
    expect(oct.lines.any((l) => l.label == L10n.salaryLineBackPay), isFalse);

    // 没有配置补发的月份不受影响；跨月区间只叠加落在其中的月份。
    final dec = _calc(
      config: cfg,
      from: _d(2026, 12, 2),
      to: _d(2026, 12, 2),
      chain: _chain(_always(_work8())),
    );
    expect(dec.adjustCents, 0);
    final span = _calc(
      config: cfg,
      from: _d(2026, 10, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work8())),
    );
    expect(span.adjustCents, 4000, reason: '-4000 + 8000');
  });

  test('v0.15.9 月度奖金覆盖：覆盖值生效并标明本月覆盖，0 覆盖不加行', () {
    final cfg = _base.copyWith(
      bonusCents: 100000,
      monthlyBonusOverrides: const {202611: 80000, 202612: 0},
    );
    final chain = _chain(_always(_work8()));
    final nov = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: chain,
    );
    expect(nov.bonusCents, 80000);
    final novBonus =
        nov.lines.firstWhere((l) => l.label == L10n.salaryLineBonus);
    expect(novBonus.amountCents, 80000);
    expect(novBonus.detail, L10n.salaryLineBonusOverrideDetail);
    expect(nov.grossBeforeTaxCents, 435000 + 80000);

    // 12 月覆盖为 0：本月没有奖金，不加行、不进应发。
    final dec = _calc(
      config: cfg,
      from: _d(2026, 12, 2),
      to: _d(2026, 12, 2),
      chain: chain,
    );
    expect(dec.bonusCents, 0);
    expect(dec.lines.any((l) => l.label == L10n.salaryLineBonus), isFalse);
    expect(dec.grossBeforeTaxCents, 435000);

    // 没覆盖的月份仍用默认奖金，且没有「本月覆盖」说明。
    final oct = _calc(
      config: cfg,
      from: _d(2026, 10, 12),
      to: _d(2026, 10, 12),
      chain: chain,
    );
    expect(oct.bonusCents, 100000);
    final octBonus =
        oct.lines.firstWhere((l) => l.label == L10n.salaryLineBonus);
    expect(octBonus.amountCents, 100000);
    expect(octBonus.detail, isNull);

    // 计件制同样按覆盖生效（共用 addBonusLine）。
    final piece = _calc(
      config: cfg.copyWith(mode: SalaryPayMode.piece),
      from: _d(2026, 11, 1),
      to: _d(2026, 11, 30),
      pieceEntries: [
        PieceEntry(
            day: _n(2026, 11, 2),
            processName: '车缝',
            unitPriceCents: 250,
            count: 100),
      ],
    );
    expect(piece.bonusCents, 80000);
    final pieceBonus =
        piece.lines.firstWhere((l) => l.label == L10n.salaryLineBonus);
    expect(pieceBonus.detail, L10n.salaryLineBonusOverrideDetail);
    expect(piece.grossBeforeTaxCents, 25000 + 80000);
  });

  test('v0.15.9 年终奖：四种计薪方式加行并计入应发，开个税时给并入综合所得警告', () {
    final chain = _chain(_always(_work8()));
    final cfg = _base.copyWith(
      taxEnabled: true,
      yearEndBonuses: const {202611: 500000, 202612: 0},
    );
    final nov = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: chain,
    );
    final ye =
        nov.lines.firstWhere((l) => l.label == L10n.salaryLineYearEndBonus);
    expect(ye.amountCents, 500000);
    expect(nov.grossBeforeTaxCents, 435000 + 500000);
    expect(nov.warnings, contains(L10n.salaryWarnYearEndBonusTax));
    // 累计应纳税所得额 = 9350 − 5000 = 4350 元 × 3% = 130.50 元。
    expect(nov.taxCents, 13050);

    // 没开个税：仍然加行、计入应发，但不提示个税警告。
    final noTax = _calc(
      config: _base.copyWith(yearEndBonuses: const {202611: 500000}),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: chain,
    );
    expect(noTax.grossBeforeTaxCents, 935000);
    expect(noTax.warnings, isNot(contains(L10n.salaryWarnYearEndBonusTax)));

    // 没设年终奖的月份不加行。
    final dec = _calc(
      config: cfg,
      from: _d(2026, 12, 2),
      to: _d(2026, 12, 2),
      chain: chain,
    );
    expect(dec.lines.any((l) => l.label == L10n.salaryLineYearEndBonus), isFalse);
    expect(dec.grossBeforeTaxCents, 435000);
    expect(dec.taxCents, 0, reason: '4350 − 5000 < 0，不用交税');

    // 计件制同样加年终奖行。
    final piece = _calc(
      config: _base.copyWith(
        mode: SalaryPayMode.piece,
        yearEndBonuses: const {202611: 500000},
      ),
      from: _d(2026, 11, 1),
      to: _d(2026, 11, 30),
      pieceEntries: [
        PieceEntry(
            day: _n(2026, 11, 2),
            processName: '车缝',
            unitPriceCents: 250,
            count: 100),
      ],
    );
    expect(piece.lines.any((l) => l.label == L10n.salaryLineYearEndBonus),
        isTrue);
    expect(piece.grossBeforeTaxCents, 25000 + 500000);

    // 累计预扣：1 月的年终奖进入 2 月的 priorGross。
    final janCfg = cfg.copyWith(yearEndBonuses: const {202601: 500000});
    final jan = _calc(
      config: janCfg,
      from: _d(2026, 1, 2),
      to: _d(2026, 1, 2),
      chain: chain,
      isMakeup: (_) => false,
      isHolidaySpan: (_) => false,
    );
    expect(jan.grossBeforeTaxCents, 935000);
    final ctx = taxContextForMonth(
      config: janCfg,
      monthOf: _d(2026, 2, 1),
      chain: chain,
      isStatutory: _isStat,
      isMakeup: (_) => false,
      isHolidaySpan: (_) => false,
      pieceEntries: const [],
    );
    expect(ctx.priorGross, [935000]);
  });

  test('v0.15.7 企业年金扣现金也减税；其他税前扣除只减税', () {
    const base20k = SalaryConfig(basicCents: 2000000, taxEnabled: true);
    final chain = _chain(_always(_work8()));
    final none = _calc(
      config: base20k,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: chain,
    );
    // 20000 − 5000 = 15000 元 × 3% = 450 元。
    expect(none.taxCents, 45000);
    expect(none.annuityCents, 0);
    expect(none.netCents, 2000000 - 45000);

    final both = _calc(
      config: base20k.copyWith(
        annuityCents: 20000, // 200 元
        taxOtherMonthlyCents: 30000, // 300 元
      ),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: chain,
    );
    // 应纳税所得额 = 20000 − 5000 − 200 − 300 = 14500 元 × 3% = 435 元。
    expect(both.taxCents, 43500);
    expect(both.annuityCents, 20000);
    expect(both.grossBeforeTaxCents, 2000000, reason: '年金不从应发里扣');
    expect(both.hasDeductions, isTrue);
    expect(both.lines.firstWhere((l) => l.label == L10n.salaryLineAnnuity).amountCents,
        20000);
    expect(both.lines.firstWhere((l) => l.label == L10n.salaryLineAnnuity).isDeduction,
        isTrue);
    expect(both.netCents, 2000000 - 20000 - 43500);
  });

  test('v0.15.7 加班费次月发放：本月加班费按上个月排班算，本月出勤工时不变', () {
    final chain = _cycleChain(
      [_work8(), _work8(), _work8(), _work8(), _work8(), _rest(), _rest()],
      const [0, 1, 2, 3, 4, 5, 6],
      _d(2026, 10, 5), // 周一
    );
    final extras = {
      _n(2026, 10, 6): {1: const DayExtra(overtimeMinutes: 60)},
    };
    final cfg = _base.copyWith(overtimeNextMonth: true);
    final next = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: chain,
      extras: extras,
      isStatutory: (_) => false,
    );
    expect(next.normalWorkedMinutes, 480, reason: '本月仍是 11/2 的 8h');
    expect(next.workDays, 1);
    expect(next.overtimeWorkdayMinutes, 60, reason: '取 10/6 的 1h 加班');
    expect(next.overtimeCents, 3750, reason: '25 元 × 1.5 × 1h');
    final otLine = next.lines
        .firstWhere((l) => l.label == L10n.salaryLineOvertimeWorkday);
    expect(otLine.detail, contains('1小时'));

    // 同一个 11/2，不开次月发放时没有加班费。
    final same = _calc(
      config: _base,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: chain,
      extras: extras,
      isStatutory: (_) => false,
    );
    expect(same.overtimeCents, 0);
    expect(same.overtimeWorkdayMinutes, 0);

    // 1 月会回看上一年 12 月，不越界也不报错。
    final jan = _calc(
      config: cfg,
      from: _d(2027, 1, 4),
      to: _d(2027, 1, 4),
      chain: chain,
      extras: extras,
      isStatutory: (_) => false,
    );
    expect(jan.grossBeforeTaxCents, 435000);
  });

  test('v0.15.7 综合工时「当月法定工作日 × 日标准工时」：11 月 21 天 × 8h = 168h', () {
    expect(
        statutoryWorkdaysInMonth(
          DateTime.utc(2026, 11, 1),
          isStatutory: (_) => false,
          isMakeup: (_) => false,
          isHolidaySpan: (_) => false,
        ),
        21,
        reason: '2026-11 共 21 个周一至周五，无法定节假日与调休');
    expect(
        statutoryWorkdaysInMonth(
          DateTime.utc(2026, 11, 1),
          isStatutory: (d) => d.day == 11,
          isMakeup: (_) => false,
          isHolidaySpan: (_) => false,
        ),
        20,
        reason: '周三 11/11 定为法定节假日 → 少一天');
    expect(
        statutoryWorkdaysInMonth(
          DateTime.utc(2026, 11, 1),
          isStatutory: (d) => d.day == 11,
          isMakeup: (d) => d.day == 7, // 周六 11/7 调休上班
          isHolidaySpan: (_) => false,
        ),
        21);
    expect(
        statutoryWorkdaysInMonth(
          DateTime.utc(2026, 10, 1),
          isStatutory: (d) => d.month == 10 && d.day == 1,
          isMakeup: (_) => false,
          isHolidaySpan: (_) => false,
        ),
        21,
        reason: '2026-10 共 22 个工作日，10/1 周四法定 → 21');

    final chain = _chain(_always(_work12()));
    final workdaysCfg = _base.copyWith(
      comprehensive: true,
      monthlyStandardMode: MonthlyStandardMode.statutoryWorkdays,
    );
    bool noStat(DateTime d) => false;
    // 单日 12h（720 分钟）< 168h 月标准 → 不超额。
    final one = _calc(
      config: workdaysCfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: chain,
      isStatutory: noStat,
      isHolidaySpan: noStat,
    );
    expect(one.overtimeCents, 0);
    // 同样一天，固定月标准 8h → 超额 4h × 25 元 × 1.5 = 150 元。
    final fixed = _calc(
      config: _base.copyWith(
        comprehensive: true,
        monthlyStandardMinutes: 480,
        monthlyStandardMode: MonthlyStandardMode.fixed,
      ),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: chain,
      isStatutory: noStat,
      isHolidaySpan: noStat,
    );
    expect(fixed.overtimeCents, 15000);

    // 11/2..11/30 全部 12h 班：29 天 × 720 = 20880 分钟；标准 21 × 480 = 10080；
    // 超额 10800 分钟（180h）→ 200 × 10800 × 150 ÷ 480 = 675000 分。
    final month = _calc(
      config: workdaysCfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 30),
      chain: chain,
      isStatutory: noStat,
      isHolidaySpan: noStat,
    );
    expect(month.overtimeWorkdayMinutes, 10800);
    expect(month.overtimeCents, 675000);

    // 把 11/11 当法定节假日：标准 20 × 480 = 9600；且当天 720 分钟走法定 300%。
    final withHol = _calc(
      config: workdaysCfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 30),
      chain: chain,
      isStatutory: (d) => d.day == 11,
      isHolidaySpan: noStat,
    );
    // 28 天合计 20160 − 9600 = 10560 分钟超额 → 200 × 10560 × 150 ÷ 480 = 660000；
    // 法定日 720 分钟 × 25 × 3 = 90000。
    expect(withHol.overtimeWorkdayMinutes, 10560);
    expect(withHol.overtimeHolidayMinutes, 720);
    expect(withHol.overtimeCents, 660000 + 90000);
  });

  test('v0.15.7 次月发加班 + 综合工时按上月法定工作日：月标准取上个月', () {
    final chain = _chain(_always(_work12()));
    bool noStat(DateTime d) => false;
    final cfg = _base.copyWith(
      comprehensive: true,
      overtimeNextMonth: true,
      monthlyStandardMode: MonthlyStandardMode.statutoryWorkdays,
    );
    // 11 月 11/2..11/30 排 12h 班；加班费看 10 月（10/1 法定）：
    //   10 月其它 30 天 × 720 = 21600 分钟，10/1 法定 720；
    //   标准 = 10 月 21 个法定工作日 × 480 = 10080 → 超额 11520 分钟。
    //   超额 = 200 × 11520 × 150 ÷ 480 = 720000；法定 = 720 × 25 × 3 = 90000。
    final r = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 30),
      chain: chain,
      isStatutory: (d) => d.month == 10 && d.day == 1,
      isHolidaySpan: noStat,
    );
    expect(r.overtimeWorkdayMinutes, 11520);
    expect(r.overtimeHolidayMinutes, 720);
    expect(r.overtimeCents, 720000 + 90000);
  });

  test('明细行归属勾项 itemId：12 个 id 各自映射，核心行 / 年终奖收入不受控',
      () {
    final cfg = _base.copyWith(
      fixedCents: 30000,
      bonusCents: 50000,
      otherAllowanceCents: 10000,
      otherAddCents: 5000,
      otherDeductCents: 4000,
      nightAllowanceCents: 3000,
      annuityCents: 5000,
      socialEnabled: true,
      taxEnabled: true,
      monthAdjustments: const {202611: 20000},
      yearEndBonuses: const {202611: 120000},
      customAddItems: const [
        SalaryCustomItem(id: 'c1', label: '岗位工资', amountCents: 60000),
      ],
      customDeductItems: const [
        SalaryCustomItem(id: 'c1', label: '住宿费', amountCents: 15000),
      ],
    );
    final r = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work12(night: true))),
      extras: {
        _n(2026, 11, 2): {
          1: const DayExtra(leaveMinutes: 60, leaveKind: 'personal'),
        },
      },
    );
    String? idOf(String label) =>
        r.lines.firstWhere((l) => l.label == label).itemId;
    // 不受勾项控制的行（核心收入 / 年终奖收入 / 其他加项扣项）。
    expect(idOf(L10n.salaryLineBasic), isNull);
    expect(idOf(L10n.salaryLineYearEndBonus), isNull);
    expect(idOf(L10n.salaryLineOtherAdd), isNull);
    expect(idOf(L10n.salaryLineOtherDeduct), isNull);
    // 12 个勾项 id 的归属。
    expect(idOf(L10n.salaryLineFixed), 'fixed');
    expect(idOf(L10n.salaryLineBonus), 'bonus');
    expect(idOf(L10n.salaryLineOtherAllowance), 'allowance');
    expect(idOf(L10n.salaryLineNightAllowance), 'night');
    expect(idOf(L10n.salaryLineOvertimeWorkday), 'overtime');
    expect(idOf(L10n.salaryLineLeaveDeduct), 'leave');
    expect(idOf(L10n.salaryLineSocial), 'social');
    expect(idOf(L10n.salaryLineHousingFund), 'social');
    expect(idOf(L10n.salaryLineAnnuity), 'social');
    expect(idOf(L10n.salaryLineTax), 'tax');
    expect(idOf('岗位工资'), 'customAdd');
    expect(idOf('住宿费'), 'customDeduct');
    expect(idOf(L10n.salaryLineBackPay), 'monthAdjust');
    // 年终奖个税行归 tax（单独计税时出现）。
    final separate = _calc(
      config: cfg.copyWith(yearEndTaxMode: YearEndBonusTaxMode.separate),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work12(night: true))),
    );
    expect(
        separate.lines
            .firstWhere((l) => l.label == L10n.salaryLineYearEndTax)
            .itemId,
        'tax');

    // 过滤只影响显示：空 shownItems = 全部；itemId 为 null 的行始终保留。
    expect(visibleSalaryLines(r.lines, const []), same(r.lines));
    final onlyBonus = visibleSalaryLines(r.lines, const ['bonus']);
    expect(onlyBonus.every((l) => l.itemId == null || l.itemId == 'bonus'),
        isTrue);
    expect(onlyBonus.any((l) => l.label == L10n.salaryLineFixed), isFalse);
    expect(onlyBonus.any((l) => l.label == L10n.salaryLineBonus), isTrue);
    expect(onlyBonus.any((l) => l.label == L10n.salaryLineBasic), isTrue);
    expect(onlyBonus.any((l) => l.label == L10n.salaryLineYearEndBonus), isTrue);
    // 年视图合并后 itemId 保留，隐藏规则与月视图一致。
    final merged = combineSalaryResults([r, r]);
    expect(visibleSalaryLines(merged.lines, const ['bonus'])
        .any((l) => l.label == L10n.salaryLineFixed), isFalse);
    expect(visibleSalaryLines(merged.lines, const ['fixed'])
        .any((l) => l.label == L10n.salaryLineFixed), isTrue);
  });

  test('年视图合并：同名自定义项与系统行 itemId 不一致时置 null（全显），相同则保留',
      () {
    final cfg = _base.copyWith(
      bonusCents: 50000,
      customAddItems: [
        SalaryCustomItem(
            id: 'c1', label: L10n.salaryLineBonus, amountCents: 60000),
      ],
    );
    final withCustom = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work8())),
    );
    // 同月内两条同名「奖金」：系统 bonus 行 + 自定义 customAdd 行。
    final sameMonth = withCustom.lines
        .where((l) => l.label == L10n.salaryLineBonus)
        .map((l) => l.itemId)
        .toSet();
    expect(sameMonth, {'bonus', 'customAdd'});

    final merged = combineSalaryResults([withCustom, withCustom]);
    final bonusLine =
        merged.lines.singleWhere((l) => l.label == L10n.salaryLineBonus);
    expect(bonusLine.itemId, isNull,
        reason: '两侧归属不一致 → 不受任何勾项控制（全显），不把两行捆绑到一项');
    expect(bonusLine.amountCents, 2 * (50000 + 60000),
        reason: '合并金额照常相加');
    expect(visibleSalaryLines(merged.lines, const ['bonus']),
        contains(bonusLine));
    expect(visibleSalaryLines(merged.lines, const ['customAdd']),
        contains(bonusLine));

    // 既有行为不回归：两侧 itemId 相同（普通奖金行）合并后仍保留归属。
    final plain = _calc(
      config: _base.copyWith(bonusCents: 50000),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work8())),
    );
    final mergedPlain = combineSalaryResults([plain, plain]);
    final plainBonus = mergedPlain.lines
        .singleWhere((l) => l.label == L10n.salaryLineBonus);
    expect(plainBonus.itemId, 'bonus');
    expect(plainBonus.amountCents, 100000);
    expect(visibleSalaryLines(mergedPlain.lines, const ['tax']),
        isNot(contains(plainBonus)));
  });

  // ── 2026-12-30：加班倍率 0 + 日薪独立加班基数 ──────────────────────────

  test('加班倍率 0：月薪工作日 / 休息日 / 法定节假日加班费均为 0，不除零', () {
    final cfg = _base.copyWith(
      overtimeWorkdayPercent: 0,
      overtimeRestPercent: 0,
      overtimeHolidayPercent: 0,
    );
    final wd = _calc(
      config: cfg,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work12())),
    );
    expect(wd.overtimeWorkdayMinutes, 240);
    expect(wd.overtimeCents, 0);
    expect(wd.grossBeforeTaxCents, 435000);

    final rd = _calc(
      config: cfg,
      from: _d(2026, 11, 7),
      to: _d(2026, 11, 7),
      chain: _chain(_always(_rest())),
      extras: {
        _n(2026, 11, 7): {1: const DayExtra(overtimeMinutes: 120)},
      },
    );
    expect(rd.overtimeRestMinutes, 120);
    expect(rd.overtimeCents, 0);

    final hd = _calc(
      config: cfg,
      from: _d(2026, 10, 1),
      to: _d(2026, 10, 1),
      chain: _chain(_always(_work12())),
    );
    expect(hd.overtimeHolidayMinutes, 720);
    expect(hd.overtimeCents, 0);

    // 综合工时超额也走工作日倍率 0。
    final comp = _calc(
      config: cfg.copyWith(comprehensive: true, monthlyStandardMinutes: 60),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work12())),
    );
    expect(comp.overtimeWorkdayMinutes, 660);
    expect(comp.overtimeCents, 0);
  });

  test('加班倍率 0：时薪 / 日薪模式也不除零，倍率 0 的部分为 0', () {
    // 时薪：显式时薪 30 元/小时，正常段照付，超时 / 休息日 / 法定按 0%。
    const hourly = SalaryConfig(
      mode: SalaryPayMode.hourly,
      hourlyRateCents: 3000,
      overtimeWorkdayPercent: 0,
      overtimeRestPercent: 0,
      overtimeHolidayPercent: 0,
    );
    final excess = _calc(
      config: hourly,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      extras: {
        _n(2026, 11, 2): {0: const DayExtra(overtimeMinutes: 600)},
      },
    );
    expect(excess.overtimeCents, 24000,
        reason: '10h：8h × 30 = 240 元正常 + 2h × 0% = 0');
    final rest = _calc(
      config: hourly,
      from: _d(2026, 11, 7),
      to: _d(2026, 11, 7),
      extras: {
        _n(2026, 11, 7): {1: const DayExtra(overtimeMinutes: 120)},
      },
    );
    expect(rest.overtimeCents, 0);
    final hol = _calc(
      config: hourly,
      from: _d(2026, 10, 1),
      to: _d(2026, 10, 1),
      extras: {
        _n(2026, 10, 1): {0: const DayExtra(overtimeMinutes: 480)},
      },
    );
    expect(hol.overtimeCents, 0);

    // 日薪：出勤日照拿日薪；超时 / 法定补差 0 元。工作日加班明细行照月薪制
    // 做法仍出（金额 0），法定补差 extraPct 为 0 时不出行。
    const daily = SalaryConfig(
      mode: SalaryPayMode.daily,
      dailyRateCents: 30000,
      overtimeWorkdayPercent: 0,
      overtimeHolidayPercent: 0,
    );
    final ot = _calc(
      config: daily,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      extras: {
        _n(2026, 11, 2): {0: const DayExtra(overtimeMinutes: 600)},
      },
    );
    expect(ot.baseCents, 30000);
    expect(ot.overtimeCents, 0);
    final zeroLine = ot.lines
        .singleWhere((l) => l.label == L10n.salaryLineOvertimeWorkday);
    expect(zeroLine.amountCents, 0);
    expect(zeroLine.detail, contains('0%'));
    final hd = _calc(
      config: daily,
      from: _d(2026, 10, 1),
      to: _d(2026, 10, 1),
      extras: {
        _n(2026, 10, 1): {0: const DayExtra(overtimeMinutes: 480)},
      },
    );
    expect(hd.baseCents, 30000);
    expect(hd.overtimeCents, 0);
    expect(hd.lines.map((l) => l.label),
        isNot(contains(L10n.salaryLineOvertimeHoliday)),
        reason: '法定补差 extraPct 为 0 时不出行');
  });

  test('日薪加班基数：默认按日薪 = 旧行为；自定义时加班费 / 法定补差 / 明细小时工资用加班基数', () {
    const base = SalaryConfig(mode: SalaryPayMode.daily, dailyRateCents: 30000);
    const custom = SalaryConfig(
      mode: SalaryPayMode.daily,
      dailyRateCents: 30000,
      dailyOvertimeBaseMode: DailyOvertimeBaseMode.custom,
      dailyOvertimeBaseCustomCents: 20000,
    );

    // 默认：和旧口径逐分一致（10h → 超 2h × 37.5 × 1.5 = 112.5 元）。
    final dflt = _calc(
      config: base,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      extras: {
        _n(2026, 11, 2): {0: const DayExtra(overtimeMinutes: 600)},
      },
    );
    expect(dflt.baseCents, 30000);
    expect(dflt.overtimeCents, 11250);
    final dfltLine = dflt.lines
        .firstWhere((l) => l.label == L10n.salaryLineOvertimeWorkday);
    expect(dfltLine.detail, contains('¥37.5'));

    // 自定义 200 元/天：日薪仍是 300，加班按 200 ÷ 8 = 25 元/小时算。
    final ot = _calc(
      config: custom,
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      extras: {
        _n(2026, 11, 2): {0: const DayExtra(overtimeMinutes: 600)},
      },
    );
    expect(ot.baseCents, 30000, reason: '基本日薪不变');
    expect(ot.overtimeCents, 7500, reason: '2h × 25 元 × 1.5 = 75 元');
    expect(ot.grossBeforeTaxCents, 37500);
    final otLine = ot.lines
        .firstWhere((l) => l.label == L10n.salaryLineOvertimeWorkday);
    expect(otLine.amountCents, 7500);
    expect(otLine.detail, contains('¥25'), reason: '明细小时工资用加班基数');
    expect(otLine.detail, isNot(contains('¥37.5')));

    // 法定节假日：日薪 300 + 补差 200 × 200% = 400 → 700 元。
    final hd = _calc(
      config: custom,
      from: _d(2026, 10, 1),
      to: _d(2026, 10, 1),
      extras: {
        _n(2026, 10, 1): {0: const DayExtra(overtimeMinutes: 480)},
      },
    );
    expect(hd.baseCents, 30000);
    expect(hd.overtimeCents, 40000);
    expect(hd.grossBeforeTaxCents, 70000);
    final hdLine = hd.lines
        .firstWhere((l) => l.label == L10n.salaryLineOvertimeHoliday);
    expect(hdLine.detail, contains('¥200'));

    // 时薪 / 月薪不受日薪加班基数影响。
    final monthly = _calc(
      config: _base.copyWith(
          dailyOvertimeBaseMode: DailyOvertimeBaseMode.custom,
          dailyOvertimeBaseCustomCents: 100),
      from: _d(2026, 11, 2),
      to: _d(2026, 11, 2),
      chain: _chain(_always(_work12())),
    );
    expect(monthly.overtimeCents, 15000,
        reason: '月薪仍按月度加班基数：4h × 25 × 1.5 = 150 元');
  });
}
