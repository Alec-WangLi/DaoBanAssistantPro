// app/test/salary_ai_brief_auto_test.dart
//
// 「我的工资资料」第三组自动带入（v0.15.11）：排班方式 / 每班时长 / 上班与
// 夜班班数 / 口径来自当前排班与工资配置。统计与工资页同一口径（逐日事实）。
// 所有排班与数字均为虚构示例，不含任何真实工资信息。
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/monthly_pattern.dart';
import 'package:shiftassistantpro/domain/salary_ai_brief.dart';
import 'package:shiftassistantpro/domain/salary_ai_brief_auto.dart';
import 'package:shiftassistantpro/domain/salary_calc.dart'
    show salaryForCalendarMonth;
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';

ShiftSchedule _fourShift({
  String name = '四班两倒',
  List<ShiftClass>? classes,
  List<int> cycle = const [0, 1, 2, 2],
  bool monthly = false,
  List<MonthlySegment> monthlySegments = const [],
}) =>
    ShiftSchedule(
      name: name,
      anchorDate: DateTime.utc(2026, 9, 1),
      classes: classes ??
          const [
            ShiftClass(name: '白班', startMinute: 480, endMinute: 1200),
            ShiftClass(
                name: '夜班', startMinute: 1200, endMinute: 480, isNight: true),
            ShiftClass(name: '休息', isRest: true),
          ],
      cycle: cycle,
      teamCount: 1,
      teamNames: const ['我'],
      teamOffsets: const [0],
      monthly: monthly,
      monthlySegments: monthlySegments,
    );

const _config = SalaryConfig(
  mode: SalaryPayMode.monthly,
  basicCents: 435000,
  fixedCents: 30000,
  comprehensive: true,
  monthlyStandardMode: MonthlyStandardMode.fixed,
  monthlyStandardMinutes: 9920,
  overtimeNextMonth: true,
  overtimeBaseMode: OvertimeBaseMode.custom,
  overtimeBaseCustomCents: 500000,
  breakMinutesPerShift: 60,
  socialEnabled: true,
  socialBaseMode: SocialBaseMode.manual,
  socialBaseManualCents: 600000,
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('zh');
    await initializeDateFormatting('en');
  });
  setUp(() => L10n.locale = 'zh');
  tearDown(() => L10n.locale = 'zh');

  test('周期排班：自动生成排班方式 / 每班时长 / 班数，口径全部来自配置', () {
    final schedule = _fourShift();
    final chain = ScheduleChain(fallbackId: 1, fallback: schedule);
    final auto = deriveSalaryBriefAuto(
      config: _config,
      month: DateTime(2026, 9, 1),
      chain: chain,
    );

    expect(
        auto.shiftPattern,
        '四班两倒：白班 / 夜班 / 休息 / 休息'
        '（周期 4 天；白班 08:00–20:00、夜班 20:00–08:00）');
    expect(auto.shiftHours, 12, reason: '每班时长是班次起止跨度，不扣休息');
    expect(auto.breakMinutesPerShift, 60);
    expect(auto.workShifts, 16);
    expect(auto.nightShifts, 8);

    // 与工资页同一套逐日统计口径。
    final calc = salaryForCalendarMonth(
      config: _config,
      month: DateTime.utc(2026, 9, 1),
      chain: chain,
    );
    expect(auto.workShifts, calc.workDays);
    expect(auto.nightShifts, calc.nightShifts);

    expect(auto.overtimeNextMonth, isTrue);
    expect(auto.comprehensive, isTrue);
    expect(auto.monthlyStandardMode, MonthlyStandardMode.fixed);
    expect(auto.monthlyStandardHours, 165.33);
    expect(auto.overtimeBase, SalaryBriefOvertimeBase.custom);
    expect(auto.overtimeBaseCustomYuan, 5000);
    expect(auto.socialBaseYuan, 6000);
    expect(auto.housingFundBaseYuan, 6000);
  });

  test('请假与工资页一致扣减；默认配置只来自默认口径', () {
    final schedule = _fourShift();
    final chain = ScheduleChain(fallbackId: 1, fallback: schedule);
    final day1 = dayNumber(DateTime.utc(2026, 9, 1));
    final extras = <int, Map<int, DayExtra>>{
      day1: {1: const DayExtra(leaveMinutes: 720)},
    };
    final auto = deriveSalaryBriefAuto(
      config: _config,
      month: DateTime(2026, 9, 1),
      chain: chain,
      extras: extras,
    );
    final calc = salaryForCalendarMonth(
      config: _config,
      month: DateTime.utc(2026, 9, 1),
      chain: chain,
      extras: extras,
    );
    expect(auto.workShifts, calc.workDays);
    expect(auto.workShifts, 15, reason: '9/1 整班请假不算上班');
    expect(auto.nightShifts, 8);

    final plain = deriveSalaryBriefAuto(
      config: const SalaryConfig(),
      month: DateTime(2026, 9, 1),
      chain: chain,
    );
    expect(plain.breakMinutesPerShift, isNull);
    expect(plain.overtimeNextMonth, isFalse);
    expect(plain.comprehensive, isFalse);
    expect(plain.monthlyStandardMode, isNull);
    expect(plain.monthlyStandardHours, isNull);
    expect(plain.overtimeBase, SalaryBriefOvertimeBase.basic);
    expect(plain.socialBaseYuan, isNull);
    expect(plain.housingFundBaseYuan, isNull);
  });

  test('按月排班：列出每段起始日与班次，每班时长取实际用到的班次', () {
    final schedule = _fourShift(
      name: '按月轮换',
      classes: const [
        ShiftClass(name: '白班', startMinute: 480, endMinute: 960),
        ShiftClass(name: '夜班', startMinute: 1200, endMinute: 480, isNight: true),
        ShiftClass(name: '休息', isRest: true),
      ],
      cycle: const [],
      monthly: true,
      monthlySegments: const [
        MonthlySegment(startDay: 1, classIndex: 0),
        MonthlySegment(startDay: 16, classIndex: 2),
      ],
    );
    final auto = deriveSalaryBriefAuto(
      config: _config,
      month: DateTime(2026, 9, 1),
      chain: ScheduleChain(fallbackId: 1, fallback: schedule),
    );
    expect(auto.shiftPattern, '按月轮换（每月 1 日起 白班、每月 16 日起 休息）');
    expect(auto.shiftHours, 8);
    expect(auto.workShifts, 15);
    expect(auto.nightShifts, 0);
  });

  test('空白表：只写跟随法定节假日，不编造班数与时长', () {
    final schedule = _fourShift(name: '法定日历', cycle: const []);
    final auto = deriveSalaryBriefAuto(
      config: const SalaryConfig(),
      month: DateTime(2026, 9, 1),
      chain: ScheduleChain(fallbackId: 1, fallback: schedule),
    );
    expect(auto.shiftPattern, '法定日历：跟随法定节假日（空白表）');
    expect(auto.shiftHours, isNull);
    expect(auto.workShifts, isNull);
    expect(auto.nightShifts, isNull);
  });

  test('无排班：排班方式与班数都留空，只带配置口径', () {
    final auto = deriveSalaryBriefAuto(
      config: _config,
      month: DateTime(2026, 9, 1),
      chain: null,
    );
    expect(auto.shiftPattern, '');
    expect(auto.shiftHours, isNull);
    expect(auto.workShifts, isNull);
    expect(auto.nightShifts, isNull);
    expect(auto.comprehensive, isTrue);
    expect(auto.overtimeBase, SalaryBriefOvertimeBase.custom);
  });

  test('多个工作班次时长不同：每班时长留空，不瞎填', () {
    final schedule = _fourShift(
      classes: const [
        ShiftClass(name: '白班', startMinute: 480, endMinute: 960),
        ShiftClass(
            name: '夜班', startMinute: 1200, endMinute: 480, isNight: true),
        ShiftClass(name: '休息', isRest: true),
      ],
    );
    final auto = deriveSalaryBriefAuto(
      config: _config,
      month: DateTime(2026, 9, 1),
      chain: ScheduleChain(fallbackId: 1, fallback: schedule),
    );
    expect(auto.shiftHours, isNull);
  });

  test('月份中途换方案：写明两套方案名称与生效区间', () {
    final a = _fourShift(name: 'A方案', cycle: const [0, 2]);
    final b = _fourShift(name: 'B方案', cycle: const [1, 2]);
    final chain = ScheduleChain(spans: [
      ScheduleSpan(
        scheduleId: 1,
        schedule: a,
        from: DateTime.utc(2026, 9, 1),
        to: DateTime.utc(2026, 9, 15),
      ),
      ScheduleSpan(
        scheduleId: 2,
        schedule: b,
        from: DateTime.utc(2026, 9, 16),
        to: DateTime.utc(2026, 9, 30),
      ),
    ]);
    final auto = deriveSalaryBriefAuto(
      config: _config,
      month: DateTime(2026, 9, 1),
      chain: chain,
    );
    expect(auto.shiftPattern, 'A方案（9月1日–9月15日）、B方案（9月16日–9月30日）');
    expect(auto.workShifts, 15);
    expect(auto.nightShifts, 7);
  });

  test('附加排班：排班方式后面带上生效的附加排班名称', () {
    final chain = ScheduleChain(
      fallbackId: 1,
      fallback: _fourShift(),
      overlays: [
        ScheduleOverlay(
          id: 5,
          scheduleId: 2,
          schedule: _fourShift(name: '兼职方案', cycle: const [0, 2]),
          label: '兼职',
          startDate: DateTime.utc(2026, 9, 1),
          endDate: DateTime.utc(2026, 9, 30),
        ),
      ],
    );
    final auto = deriveSalaryBriefAuto(
      config: _config,
      month: DateTime(2026, 9, 1),
      chain: chain,
    );
    expect(auto.shiftPattern, contains('；附加排班：兼职'));
  });

  test('英文界面：排班方式走英文模板', () {
    L10n.locale = 'en';
    final schedule = _fourShift(
      name: 'Four-shift',
      classes: const [
        ShiftClass(name: 'Day', startMinute: 480, endMinute: 1200),
        ShiftClass(
            name: 'Night', startMinute: 1200, endMinute: 480, isNight: true),
        ShiftClass(name: 'Rest', isRest: true),
      ],
    );
    final auto = deriveSalaryBriefAuto(
      config: _config,
      month: DateTime(2026, 9, 1),
      chain: ScheduleChain(fallbackId: 1, fallback: schedule),
    );
    expect(
        auto.shiftPattern,
        'Four-shift: Day / Night / Rest / Rest'
        ' (cycle 4 days; Day 08:00–20:00, Night 20:00–08:00)');
  });

  test('v0.15.17 口径：公积金基数优先用单独手填值；模板 / 用工性质 / 个税口径带入',
      () {
    const cfg = SalaryConfig(
      socialEnabled: true,
      socialBaseMode: SocialBaseMode.manual,
      socialBaseManualCents: 500000,
      housingBaseManualCents: 600000,
      templateId: 'timed',
      employmentType: SalaryEmploymentType.dispatch,
      taxMode: SalaryIncomeTaxMode.labor,
      yearEndTaxMode: YearEndBonusTaxMode.separate,
    );
    final auto = deriveSalaryBriefAuto(
      config: cfg,
      month: DateTime(2026, 9, 1),
    );
    expect(auto.socialBaseYuan, 5000);
    expect(auto.housingFundBaseYuan, 6000, reason: '读 housingBaseManualCents');
    expect(auto.templateId, 'timed');
    expect(auto.employmentType, SalaryEmploymentType.dispatch);
    expect(auto.taxMode, SalaryIncomeTaxMode.labor);
    expect(auto.yearEndTaxMode, YearEndBonusTaxMode.separate);

    // 公积金未单独填 → 跟随社保手填基数；默认配置不写模板与用工性质。
    final plain = deriveSalaryBriefAuto(
      config: const SalaryConfig(),
      month: DateTime(2026, 9, 1),
    );
    expect(plain.housingFundBaseYuan, isNull);
    expect(plain.templateId, isNull);
    expect(plain.employmentType, isNull);
    expect(plain.taxMode, SalaryIncomeTaxMode.wage);
    expect(plain.yearEndTaxMode, YearEndBonusTaxMode.combined);

    final follow = deriveSalaryBriefAuto(
      config: const SalaryConfig(
        socialEnabled: true,
        socialBaseMode: SocialBaseMode.manual,
        socialBaseManualCents: 500000,
      ),
      month: DateTime(2026, 9, 1),
    );
    expect(follow.housingFundBaseYuan, 5000);
  });
}
