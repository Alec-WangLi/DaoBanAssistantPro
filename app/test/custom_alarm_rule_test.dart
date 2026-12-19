// app/test/custom_alarm_rule_test.dart
//
// 自定义闹钟的纯规则：标题回落、重复文案、按班次触发时刻。
//
// 抽到 domain 是因为这些规则错了**不会报错**：只会静默不响、响错天、或者界面
// 写的和真正排定的不是一回事。按班次的锚点判据与重复待办 / 班次联动闹钟共用
// 同一个 `alarmDayAnchor`，这里钉住三档（前一天 / 当天 / 次日）在自定义闹钟上
// 的落点。
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/custom_alarm_rule.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';

/// 两天一循环：2026-10-15 白班，10-16 大休，10-17 白班……
ShiftClass? _twoDay(DateTime day) {
  final n = dayNumber(dateOnly(day)) - dayNumber(DateTime.utc(2026, 10, 15));
  return n.isEven
      ? const ShiftClass(
          name: '白班', startMinute: 8 * 60, endMinute: 20 * 60)
      : const ShiftClass(name: '大休', isRest: true);
}

/// 只有 10-15 是上夜班（20:30–次日 08:30，回绕式存法），其余大休。
ShiftClass? _nightOn15(DateTime day) {
  if (dayNumber(dateOnly(day)) == dayNumber(DateTime.utc(2026, 10, 15))) {
    return const ShiftClass(
        name: '上夜班', startMinute: 20 * 60 + 30, endMinute: 8 * 60 + 30);
  }
  return const ShiftClass(name: '大休', isRest: true);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('zh');
  });
  setUp(() => L10n.locale = 'zh');

  group('customAlarmLabel', () {
    test('有标题用标题（trim）；空 / 全空格回落本地化的「自定义闹钟」', () {
      expect(customAlarmLabel('  起床  '), '起床');
      expect(customAlarmLabel(''), L10n.customAlarmTitle);
      expect(customAlarmLabel('   '), L10n.customAlarmTitle);
      L10n.locale = 'en';
      expect(customAlarmLabel(''), 'Custom alarm');
      expect(customAlarmLabel('Wake up'), 'Wake up');
    });
  });

  group('decodeShiftNames / encodeShiftNames', () {
    test('坏 JSON / 非数组 / 非字符串项一律当空，不崩', () {
      expect(decodeShiftNames(null), isEmpty);
      expect(decodeShiftNames(''), isEmpty);
      expect(decodeShiftNames('{bad'), isEmpty);
      expect(decodeShiftNames('{"a":1}'), isEmpty);
      expect(decodeShiftNames('["白班", 3, null, "大休"]'), ['白班', '大休']);
    });

    test('空列表写 null；写入去空白、去重、保序', () {
      expect(encodeShiftNames(const []), isNull);
      expect(encodeShiftNames(const ['  ', '']), isNull);
      final raw = encodeShiftNames(const [' 白班 ', '大休', '白班']);
      expect(decodeShiftNames(raw), ['白班', '大休']);
    });
  });

  group('customAlarmRuleLabel', () {
    test('一次性带日期，每天，每周按「每周一、三」不重复「每周」', () {
      expect(
          customAlarmRuleLabel(
              repeatType: customRepeatOnce,
              onceDate: DateTime.utc(2026, 11, 26)),
          '一次性 · 11月26日');
      // 传了 now 时，今天 / 明天说人话，其余仍按月日。
      expect(
          customAlarmRuleLabel(
              repeatType: customRepeatOnce,
              onceDate: DateTime(2026, 10, 15),
              now: DateTime(2026, 10, 15, 9)),
          '一次性 · 今天');
      expect(
          customAlarmRuleLabel(
              repeatType: customRepeatOnce,
              onceDate: DateTime(2026, 10, 16),
              now: DateTime(2026, 10, 15, 9)),
          '一次性 · 明天');
      expect(
          customAlarmRuleLabel(
              repeatType: customRepeatOnce,
              onceDate: DateTime(2026, 10, 18),
              now: DateTime(2026, 10, 15, 9)),
          '一次性 · 10月18日');
      expect(customAlarmRuleLabel(repeatType: customRepeatDaily), '每天');
      expect(
          customAlarmRuleLabel(
              repeatType: customRepeatWeekly, weekdays: (1 << 0) | (1 << 2)),
          '每周一、三');
    });

    test('按班次列出名字；空名字退回「按班次」', () {
      expect(
          customAlarmRuleLabel(
              repeatType: customRepeatShift,
              shiftNames: const ['白班', '大休']),
          '每次白班、大休');
      expect(customAlarmRuleLabel(repeatType: customRepeatShift), '按班次');
    });

    test('英文界面不混中文', () {
      L10n.locale = 'en';
      expect(customAlarmRuleLabel(repeatType: customRepeatDaily), 'Daily');
      expect(
          customAlarmRuleLabel(
              repeatType: customRepeatWeekly, weekdays: 1 << 0),
          'Every Mon');
      expect(
          customAlarmRuleLabel(
              repeatType: customRepeatShift, shiftNames: const ['Day']),
          'On Day');
    });
  });

  group('upcomingCustomShiftAlarmTimes', () {
    test('只在匹配班次的日子响；升序；已过去的那次跳过', () {
      final times = upcomingCustomShiftAlarmTimes(
        hour: 7,
        minute: 0,
        shiftNames: const ['白班'],
        from: DateTime(2026, 10, 15, 6),
        shiftOn: _twoDay,
      );
      expect(times.take(3).toList(), [
        DateTime(2026, 10, 15, 7),
        DateTime(2026, 10, 17, 7),
        DateTime(2026, 10, 19, 7),
      ]);
      expect(times.every((t) => t.isAfter(DateTime(2026, 10, 15, 6))), isTrue);

      final later = upcomingCustomShiftAlarmTimes(
        hour: 7,
        minute: 0,
        shiftNames: const ['白班'],
        from: DateTime(2026, 10, 15, 8),
        shiftOn: _twoDay,
      );
      expect(later.first, DateTime(2026, 10, 17, 7));
    });

    test('休息班次算当天：大休 07:00 落在当天', () {
      final times = upcomingCustomShiftAlarmTimes(
        hour: 7,
        minute: 0,
        shiftNames: const ['大休'],
        from: DateTime(2026, 10, 15, 6),
        shiftOn: _twoDay,
      );
      expect(times.first, DateTime(2026, 10, 16, 7));
      expect(times[1], DateTime(2026, 10, 18, 7));
    });

    test('跨午夜班次按锚点落点：夜班 00:30 落在次日', () {
      final times = upcomingCustomShiftAlarmTimes(
        hour: 0,
        minute: 30,
        shiftNames: const ['上夜班'],
        from: DateTime(2026, 10, 15, 12),
        shiftOn: _nightOn15,
      );
      expect(times.first, DateTime(2026, 10, 16, 0, 30),
          reason: '00:30 落在 20:30–次日 08:30 值班窗口内 → 次日');
      expect(times, hasLength(1));
    });

    test('扫起点从 from 前一天起：昨天班次落在今天的次日档不会漏', () {
      final times = upcomingCustomShiftAlarmTimes(
        hour: 0,
        minute: 30,
        shiftNames: const ['上夜班'],
        from: DateTime(2026, 10, 16, 0),
        shiftOn: _nightOn15,
      );
      expect(times.first, DateTime(2026, 10, 16, 0, 30),
          reason: '10-15 的上夜班配 00:30 → 10-16 00:30；只从今天起扫会漏掉');
    });

    test('零点班 23:00 落在班次前一天', () {
      const midnight = ShiftClass(
          name: '零点班', startMinute: 0, endMinute: 8 * 60);
      ShiftClass? only(DateTime d) =>
          dayNumber(dateOnly(d)) == dayNumber(DateTime.utc(2026, 10, 15))
              ? midnight
              : null;
      final times = upcomingCustomShiftAlarmTimes(
        hour: 23,
        minute: 0,
        shiftNames: const ['零点班'],
        from: DateTime(2026, 10, 14, 12),
        shiftOn: only,
      );
      expect(times.first, DateTime(2026, 10, 14, 23),
          reason: '23:00 晚于 00:00 上班 → 落在班次前一天');
    });

    test('空班次名 / 缺名 / 没有排班解析器 → 空（不排）', () {
      expect(
          upcomingCustomShiftAlarmTimes(
              hour: 7,
              minute: 0,
              shiftNames: const [],
              from: DateTime(2026, 10, 15),
              shiftOn: _twoDay),
          isEmpty);
      expect(
          upcomingCustomShiftAlarmTimes(
              hour: 7,
              minute: 0,
              shiftNames: const ['不存在的班'],
              from: DateTime(2026, 10, 15),
              shiftOn: _twoDay),
          isEmpty);
      expect(
          upcomingCustomShiftAlarmTimes(
              hour: 7,
              minute: 0,
              shiftNames: const ['白班'],
              from: DateTime(2026, 10, 15),
              shiftOn: null),
          isEmpty);
    });

    test('days / cap 封顶，且不吐 horizon 之后的时刻', () {
      final times = upcomingCustomShiftAlarmTimes(
        hour: 7,
        minute: 0,
        shiftNames: const ['白班'],
        from: DateTime(2026, 10, 15, 6),
        days: 10,
        shiftOn: _twoDay,
      );
      // 10-15 起 10 天 horizon = 10-25 06:00；白班每两天一次：15/17/19/21/23。
      expect(times, hasLength(5));
      expect(times.last, DateTime(2026, 10, 23, 7));

      final capped = upcomingCustomShiftAlarmTimes(
        hour: 7,
        minute: 0,
        shiftNames: const ['白班'],
        from: DateTime(2026, 10, 15, 6),
        cap: 2,
        shiftOn: _twoDay,
      );
      expect(capped, [
        DateTime(2026, 10, 15, 7),
        DateTime(2026, 10, 17, 7),
      ]);
    });
  });
}
