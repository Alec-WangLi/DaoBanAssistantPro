// app/test/next_alarm_summary_test.dart
//
// 闹钟页顶部那条「下一次响铃 · 今天 15:00 · 白班 巡视 · 还有 1 小时 12 分」。
//
// 钉两件事：
//  1. **下一次的算法只有一份** —— `nextAlarmInfo` 必须与真正排定走同一批纯函数
//     （`planShiftAlarms` / `_customAlarmRequests`）。另写一份的后果是摘要说 15:00、
//     系统里排的却是别的时间：不报错，比不显示更糟。
//  2. 倒计时的分档文案（分钟 / 小时 / 天）与日期写法（今天 / 明天 / 月日）。
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/alarm/alarm_service.dart';

/// 白班 08:30–16:30（闹钟 08:00）+ 大休，两天一轮，基准日 10-15 是白班。
ShiftSchedule _schedule() => ShiftSchedule(
      name: '测试排班',
      anchorDate: DateTime.utc(2026, 10, 15),
      classes: const <ShiftClass>[
        ShiftClass(
          name: '白班',
          startMinute: 510,
          endMinute: 990,
          alarmEnabled: true,
          alarms: <ShiftAlarm>[ShiftAlarm(minute: 480, label: '上班')],
        ),
        ShiftClass(name: '大休', isRest: true),
      ],
      cycle: const <int>[0, 1],
    );

CustomAlarm _daily(int hour, int minute, {String title = ''}) => CustomAlarm(
      id: 1,
      hour: hour,
      minute: minute,
      repeatType: 1,
      weekdays: 0,
      title: title,
      enabled: true,
    );

void main() {
  setUpAll(() async {
    // `L10n.monthDay` 走 `DateFormat`，没初始化语言数据会抛
    // UninitializedLocaleData（与 `alarm_plan_test.dart` 同一条）。
    await initializeDateFormatting('zh');
  });

  group('nextAlarmInfo：下一次响铃', () {
    test('当天还没到：取今天那条班次闹钟', () {
      final info = nextAlarmInfo(_schedule(), const <CustomAlarm>[],
          now: DateTime(2026, 10, 15, 6, 0));
      expect(info, isNotNull);
      expect(info!.fireAt, DateTime(2026, 10, 15, 8, 0));
      expect(info.label, '白班 · 上班');
    });

    test('今天那条已经过去：跳到下一个上班日（跨过一个休息日）', () {
      final info = nextAlarmInfo(_schedule(), const <CustomAlarm>[],
          now: DateTime(2026, 10, 15, 9, 0));
      expect(info!.fireAt, DateTime(2026, 10, 17, 8, 0));
    });

    test('自定义闹钟更近时取自定义', () {
      final info = nextAlarmInfo(
        _schedule(),
        <CustomAlarm>[_daily(7, 0)],
        now: DateTime(2026, 10, 15, 6, 0),
      );
      expect(info!.fireAt, DateTime(2026, 10, 15, 7, 0));
      expect(info.label, L10n.customAlarmTitle);
    });

    test('自定义闹钟有标题时摘要显示标题', () {
      final info = nextAlarmInfo(
        _schedule(),
        <CustomAlarm>[_daily(7, 0, title: '起床')],
        now: DateTime(2026, 10, 15, 6, 0),
      );
      expect(info!.label, '起床');
    });

    test('没有排班链时仍能算出自定义闹钟的下一跳', () {
      final info = nextAlarmInfo(
        null,
        <CustomAlarm>[_daily(7, 0, title: '起床')],
        now: DateTime(2026, 10, 15, 6, 0),
      );
      expect(info, isNotNull);
      expect(info!.fireAt, DateTime(2026, 10, 15, 7, 0));
      expect(info.label, '起床');
    });

    test('按班次自定义闹钟：摘要与真正排定同一套算法', () {
      // 两天一循环：10-15 白班、10-16 大休……
      final info = nextAlarmInfo(
        _schedule(),
        <CustomAlarm>[
          CustomAlarm(
            id: 2,
            hour: 7,
            minute: 0,
            repeatType: 3,
            weekdays: 0,
            title: '大休提醒',
            shiftNames: '["大休"]',
            enabled: true,
          ),
        ],
        now: DateTime(2026, 10, 15, 9, 0),
      );
      expect(info, isNotNull);
      expect(info!.fireAt, DateTime(2026, 10, 16, 7, 0));
      expect(info.label, '大休提醒');
    });

    test('班次闹钟更近时取班次（同样在 6 点整比较）', () {
      final info = nextAlarmInfo(
        _schedule(),
        <CustomAlarm>[_daily(9, 0)],
        now: DateTime(2026, 10, 15, 6, 0),
      );
      expect(info!.fireAt, DateTime(2026, 10, 15, 8, 0));
      expect(info.label, '白班 · 上班');
    });

    test('一条都没有时返回 null（空白表 / 全关）', () {
      final blank = ShiftSchedule(
        name: '空白',
        anchorDate: DateTime.utc(2026, 10, 15),
        classes: const <ShiftClass>[],
        cycle: const <int>[],
      );
      expect(nextAlarmInfo(blank, const <CustomAlarm>[],
              now: DateTime(2026, 10, 15, 6, 0)),
          isNull);
    });

    test('某天被「按天开关」关掉：跳到下一条（2026-11-25 用户实测）', () {
      // 闹钟页那一行的开关写的就是这张表；不传进来摘要会停在关掉的那条上。
      final off = <int, bool>{dayNumber(DateTime(2026, 10, 15)): false};
      final info = nextAlarmInfo(_schedule(), const <CustomAlarm>[],
          now: DateTime(2026, 10, 15, 6, 0), overrides: off);
      expect(info!.fireAt, DateTime(2026, 10, 17, 8, 0));
    });

    test('那天的班次闹钟被关掉、还有自定义闹钟：取自定义那条', () {
      final off = <int, bool>{dayNumber(DateTime(2026, 10, 15)): false};
      final info = nextAlarmInfo(
        _schedule(),
        <CustomAlarm>[_daily(9, 0)],
        now: DateTime(2026, 10, 15, 6, 0),
        overrides: off,
      );
      expect(info!.fireAt, DateTime(2026, 10, 15, 9, 0));
      expect(info.label, L10n.customAlarmTitle);
    });

    test('叠加轨按天关掉：摘要跳过那一轨，主轨照常参与', () {
      final overlay = ScheduleOverlay(
        id: 7,
        scheduleId: 2,
        label: '兼职',
        schedule: ShiftSchedule(
          name: '副方案',
          anchorDate: DateTime.utc(2026, 10, 15),
          classes: const <ShiftClass>[
            ShiftClass(
              name: '早班',
              startMinute: 7 * 60,
              endMinute: 15 * 60,
              alarmEnabled: true,
              alarms: <ShiftAlarm>[ShiftAlarm(minute: 6 * 60, label: '早起')],
            ),
          ],
          cycle: const <int>[0],
        ),
      );
      final chain = ScheduleChain(
        fallback: _schedule(),
        fallbackId: 1,
        overlays: <ScheduleOverlay>[overlay],
      );
      final day = dayNumber(DateTime(2026, 10, 15));

      final base = nextAlarmInfo(chain, const <CustomAlarm>[],
          now: DateTime(2026, 10, 15, 5));
      expect(base!.fireAt, DateTime(2026, 10, 15, 6));

      final overlayOff = nextAlarmInfo(
        chain,
        const <CustomAlarm>[],
        now: DateTime(2026, 10, 15, 5),
        overlayOverrides: <int, Map<int, bool>>{
          7: <int, bool>{day: false},
        },
      );
      expect(overlayOff!.fireAt, DateTime(2026, 10, 15, 8),
          reason: '叠加轨关掉后摘要应落到主轨 08:00，不能停在关掉的 06:00');

      final primaryOff = nextAlarmInfo(
        chain,
        const <CustomAlarm>[],
        now: DateTime(2026, 10, 15, 5),
        overrides: <int, bool>{day: false},
      );
      expect(primaryOff!.fireAt, DateTime(2026, 10, 15, 6),
          reason: '主轨关掉不影响叠加轨参与摘要');
    });

    test('整天请假按轨抑制摘要：主轨请假跳到叠加轨，叠加请假退回主轨', () {
      final overlay = ScheduleOverlay(
        id: 7,
        scheduleId: 2,
        label: '兼职',
        schedule: ShiftSchedule(
          name: '副方案',
          anchorDate: DateTime.utc(2026, 10, 15),
          classes: const <ShiftClass>[
            ShiftClass(
              name: '早班',
              startMinute: 7 * 60,
              endMinute: 15 * 60,
              alarmEnabled: true,
              alarms: <ShiftAlarm>[ShiftAlarm(minute: 6 * 60, label: '早起')],
            ),
          ],
          cycle: const <int>[0],
        ),
      );
      final chain = ScheduleChain(
        fallback: _schedule(),
        fallbackId: 1,
        overlays: <ScheduleOverlay>[overlay],
      );
      final day = dayNumber(DateTime(2026, 10, 15));

      final mainLeave = nextAlarmInfo(
        chain,
        const <CustomAlarm>[],
        now: DateTime(2026, 10, 15, 5),
        leaveMinutes: {
          day: {1: 720},
        },
      );
      expect(mainLeave!.fireAt, DateTime(2026, 10, 15, 6),
          reason: '主方案整天请假后，最近的一条应是叠加轨的 06:00');

      final overlayLeave = nextAlarmInfo(
        chain,
        const <CustomAlarm>[],
        now: DateTime(2026, 10, 15, 5),
        leaveMinutes: {
          day: {2: 480},
        },
      );
      expect(overlayLeave!.fireAt, DateTime(2026, 10, 15, 8),
          reason: '叠加轨整天请假后应落到主轨 08:00');

      final partial = nextAlarmInfo(
        chain,
        const <CustomAlarm>[],
        now: DateTime(2026, 10, 15, 5),
        leaveMinutes: {
          day: {1: 60, 2: 60},
        },
      );
      expect(partial!.fireAt, DateTime(2026, 10, 15, 6),
          reason: '部分请假不抑制闹钟');
    });
  });

  group('倒计时文案', () {
    test('一分钟内说「马上」', () {
      expect(L10n.alarmCountdown(Duration.zero), '马上响');
      expect(L10n.alarmCountdown(const Duration(seconds: 40)), '马上响');
    });

    test('一小时内说分钟', () {
      expect(L10n.alarmCountdown(const Duration(minutes: 5)), '还有 5 分钟');
      expect(L10n.alarmCountdown(const Duration(minutes: 59)), '还有 59 分钟');
    });

    test('一天内说小时 + 分（整点不写 0 分）', () {
      expect(
        L10n.alarmCountdown(const Duration(hours: 1, minutes: 12)),
        '还有 1 小时 12 分',
      );
      expect(L10n.alarmCountdown(const Duration(hours: 2)), '还有 2 小时');
    });

    test('更远只说天 + 小时', () {
      expect(
        L10n.alarmCountdown(const Duration(days: 1, hours: 3)),
        '还有 1 天 3 小时',
      );
      expect(L10n.alarmCountdown(const Duration(days: 2)), '还有 2 天');
    });
  });

  group('日期写法', () {
    final now = DateTime(2026, 10, 15, 9, 0);

    test('今天 / 明天 / 更远给月日', () {
      expect(L10n.alarmDayLabel(DateTime(2026, 10, 15, 20, 0), now), '今天');
      expect(L10n.alarmDayLabel(DateTime(2026, 10, 16, 7, 0), now), '明天');
      expect(L10n.alarmDayLabel(DateTime(2026, 10, 18, 7, 0), now), '10月18日');
    });
  });

  test('摘要整行的拼法', () {
    final line = L10n.nextAlarmLine('今天', '15:00', '白班 · 巡视', '还有 1 小时 12 分');
    expect(line, '下一次响铃 · 今天 15:00 · 白班 · 巡视 · 还有 1 小时 12 分');
  });
}
