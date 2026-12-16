// app/test/overlay_alarm_test.dart
//
// 多轨闹钟：上下班锚点、按 slot 分号、同刻合并、以及按班次规则跨叠加轨匹配。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/custom_alarm_rule.dart';
import 'package:shiftassistantpro/domain/recurring_todo.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/alarm/alarm_service.dart';

ShiftClass _primaryClass() => const ShiftClass(
      id: 1,
      name: '白班',
      abbr: '白',
      startMinute: 8 * 60,
      endMinute: 20 * 60,
      color: 0xFF4C8DFF,
      alarmEnabled: true,
      alarms: [ShiftAlarm(minute: 7 * 60, label: '起床')],
    );

ShiftClass _extraClass() => const ShiftClass(
      id: 3,
      name: '夜班',
      abbr: '夜',
      startMinute: 20 * 60,
      endMinute: 8 * 60,
      color: 0xFF7A5CFF,
      alarmEnabled: true,
      alarms: [ShiftAlarm(minute: 19 * 60, label: '上班')],
    );

ScheduleChain _chain() => ScheduleChain(
      fallback: ShiftSchedule(
        name: '主方案',
        anchorDate: DateTime.utc(2026, 1, 1),
        classes: [_primaryClass()],
        cycle: const [0],
      ),
      fallbackId: 1,
      overlays: [
        ScheduleOverlay(
          id: 3,
          scheduleId: 2,
          label: '兼职',
          schedule: ShiftSchedule(
            name: '副方案',
            anchorDate: DateTime.utc(2026, 1, 1),
            classes: [_extraClass()],
            cycle: const [0],
          ),
        ),
      ],
    );

void main() {
  setUp(() => L10n.locale = 'zh');

  group('上下班锚点', () {
    test('跨午夜班次：anchor start / end 落在真实起止时刻（下班次日）', () {
      const mid = ShiftClass(
        name: '中班',
        abbr: '中',
        startMinute: 16 * 60 + 30,
        endMinute: 30,
      );
      final win = shiftActualWindow(mid);
      expect(win, isNotNull);
      expect(win!.start, 16 * 60 + 30);
      expect(win.end, 24 * 60 + 30);
      final date = DateTime(2026, 1, 5);
      expect(
        shiftAlarmFireAt(date, mid,
            const ShiftAlarm(minute: 0, anchor: ShiftAlarmAnchor.shiftStart)),
        DateTime(2026, 1, 5, 16, 30),
      );
      expect(
        shiftAlarmFireAt(date, mid,
            const ShiftAlarm(minute: 0, anchor: ShiftAlarmAnchor.shiftEnd)),
        DateTime(2026, 1, 6, 0, 30),
      );
      expect(alarmDayAnchor(mid, const ShiftAlarm(minute: 0, anchor: ShiftAlarmAnchor.shiftEnd)),
          AlarmDayAnchor.same);
    });

    test('累计值 24 小时值班：anchor end 落到次日 08:00', () {
      const duty = ShiftClass(
        name: '值班',
        abbr: '值',
        startMinute: 8 * 60,
        endMinute: 32 * 60,
      );
      expect(
        shiftAlarmFireAt(
            DateTime(2026, 1, 5),
            duty,
            const ShiftAlarm(minute: 0, anchor: ShiftAlarmAnchor.shiftEnd)),
        DateTime(2026, 1, 6, 8),
      );
    });

    test('没有起止时间时锚点退回固定钟点，不至于完全不响', () {
      const noTime = ShiftClass(name: '空白', abbr: '空');
      expect(
        shiftAlarmFireAt(
            DateTime(2026, 1, 5),
            noTime,
            const ShiftAlarm(minute: 7 * 60, anchor: ShiftAlarmAnchor.shiftStart)),
        DateTime(2026, 1, 5, 7),
      );
      expect(shiftActualWindow(noTime), isNull);
    });
  });

  group('多轨排定与同刻合并', () {
    test('planShiftAlarms 给叠加轨带 slot / sourceLabel / isOverlay，id 按轨不撞', () {
      final plans = planShiftAlarms(
        _chain(),
        from: DateTime(2026, 1, 5),
        days: 2,
      );
      final primary = plans.where((p) => p.slot == 0).toList();
      final overlay = plans.where((p) => p.slot == 1).toList();
      expect(primary, isNotEmpty);
      expect(overlay, isNotEmpty);
      expect(overlay.first.isOverlay, isTrue);
      expect(overlay.first.sourceLabel, '兼职');
      expect(primary.first.isOverlay, isFalse);
      final ids = {
        for (final p in [...primary.take(1), ...overlay.take(1)])
          AlarmService.shiftAlarmNativeIdOf(p),
      };
      expect(ids, hasLength(2), reason: '同一天主轨与叠加轨的 id 不能撞号');
      expect(ids.every((id) => id >= 0 && id < 9600), isTrue);
    });

    test('同一时刻不同轨的闹钟合并成一条：规范 id 取主轨，标题与说明合起来', () {
      final t = DateTime(2026, 1, 5, 8);
      final primary = ShiftAlarmPlan(
        offset: 1,
        shift: _primaryClass(),
        alarm: const ShiftAlarm(minute: 8 * 60, label: '起床'),
        alarmIndex: 0,
        fireAt: t,
        slot: 0,
        sourceLabel: '主方案',
      );
      final overlayClass = _extraClass();
      final overlay = ShiftAlarmPlan(
        offset: 1,
        shift: overlayClass,
        alarm: const ShiftAlarm(minute: 8 * 60, label: '起床'),
        alarmIndex: 0,
        fireAt: t,
        slot: 1,
        sourceLabel: '兼职',
        isOverlay: true,
      );
      final later = ShiftAlarmPlan(
        offset: 1,
        shift: overlayClass,
        alarm: const ShiftAlarm(minute: 9 * 60),
        alarmIndex: 1,
        fireAt: DateTime(2026, 1, 5, 9),
        slot: 1,
        sourceLabel: '兼职',
        isOverlay: true,
      );

      final merged = mergeShiftAlarmPlans([overlay, later, primary]);
      expect(merged, hasLength(2));
      final first = merged.firstWhere((r) => r.fireAt == t);
      expect(first.merged, isTrue);
      expect(first.id, AlarmService.shiftAlarmNativeIdOf(primary));
      expect(first.label, '白班 · 起床 / 兼职 · 夜班 · 起床');
      expect(first.detail, '白班 / 兼职 · 夜班');
      expect(first.plans, hasLength(2));

      final single = merged.firstWhere((r) => r.fireAt == DateTime(2026, 1, 5, 9));
      expect(single.merged, isFalse);
      expect(single.label, '兼职 · 夜班提醒');
      expect(single.id, AlarmService.shiftAlarmNativeIdOf(later));
    });

    test('合并后 id 稳定：输入顺序打乱仍是同一个规范 id', () {
      final t = DateTime(2026, 1, 5, 8);
      final p0 = ShiftAlarmPlan(
        offset: 1,
        shift: _primaryClass(),
        alarm: const ShiftAlarm(minute: 8 * 60),
        alarmIndex: 0,
        fireAt: t,
        slot: 0,
        sourceLabel: '主方案',
      );
      final p1 = ShiftAlarmPlan(
        offset: 1,
        shift: _extraClass(),
        alarm: const ShiftAlarm(minute: 8 * 60),
        alarmIndex: 0,
        fireAt: t,
        slot: 1,
        sourceLabel: '兼职',
        isOverlay: true,
      );
      expect(mergeShiftAlarmPlans([p0, p1]).single.id,
          mergeShiftAlarmPlans([p1, p0]).single.id);
    });
  });

  group('按轨按天开关', () {
    test('主轨与叠加轨各自独立：关一轨不连带另一轨，隔天不串', () {
      final chain = _chain();
      final from = DateTime(2026, 1, 5);
      final day1 = DateTime(2026, 1, 5);
      final day2 = DateTime(2026, 1, 6);
      final d1 = dayNumber(day1);
      final d2 = dayNumber(day2);

      bool primaryOn(List<ShiftAlarmPlan> plans, DateTime day) =>
          plans.any((p) => p.slot == 0 && p.fireAt == DateTime(day.year, day.month, day.day, 7));
      bool overlayOn(List<ShiftAlarmPlan> plans, DateTime day) =>
          plans.any((p) => p.slot == 1 && p.fireAt == DateTime(day.year, day.month, day.day, 19));

      // 对照组：默认两轨都在。
      final base = planShiftAlarms(chain, from: from, days: 4);
      expect(primaryOn(base, day1), isTrue);
      expect(overlayOn(base, day1), isTrue);
      expect(primaryOn(base, day2), isTrue);
      expect(overlayOn(base, day2), isTrue);

      // 关主轨的 day1：主轨当天没了，叠加轨仍在；day2 主轨仍在。
      final primaryOff = planShiftAlarms(chain,
          from: from, days: 4, overrides: {d1: false});
      expect(primaryOn(primaryOff, day1), isFalse);
      expect(overlayOn(primaryOff, day1), isTrue,
          reason: '按天关主轨不能把同一天的叠加轨一起关掉');
      expect(primaryOn(primaryOff, day2), isTrue);

      // 关叠加轨的 day1：叠加当天没了，主轨仍在；day2 叠加仍在。
      final overlayOff = planShiftAlarms(chain,
          from: from, days: 4, overlayOverrides: {3: {d1: false}});
      expect(overlayOn(overlayOff, day1), isFalse);
      expect(primaryOn(overlayOff, day1), isTrue,
          reason: '按天关叠加轨不能把同一天的主轨一起关掉');
      expect(overlayOn(overlayOff, day2), isTrue);

      // 别的叠加 id 的覆盖不影响这一条叠加。
      final otherId = planShiftAlarms(chain,
          from: from, days: 4, overlayOverrides: {99: {d1: false}});
      expect(overlayOn(otherId, day1), isTrue);
      expect(primaryOn(otherId, day1), isTrue);
      expect(d2, isNot(d1));
    });
  });

  group('按方案各自抑制整天请假', () {
    test('主方案整日请假只压主轨；叠加轨请假只压叠加轨；部分请假不压', () {
      final chain = _chain();
      final from = DateTime(2026, 1, 5);
      final day = dayNumber(from);
      bool primaryOn(List<ShiftAlarmPlan> p) =>
          p.any((x) => x.slot == 0 && x.fireAt == DateTime(2026, 1, 5, 7));
      bool overlayOn(List<ShiftAlarmPlan> p) =>
          p.any((x) => x.slot == 1 && x.fireAt == DateTime(2026, 1, 5, 19));

      final base = planShiftAlarms(chain, from: from, days: 2);
      expect(primaryOn(base), isTrue);
      expect(overlayOn(base), isTrue);

      final mainLeave = planShiftAlarms(chain,
          from: from,
          days: 2,
          leaveMinutes: {
            day: {1: 720},
          });
      expect(primaryOn(mainLeave), isFalse, reason: '主方案整天请假要压主轨');
      expect(overlayOn(mainLeave), isTrue, reason: '主轨请假不能连带压叠加轨');

      final overlayLeave = planShiftAlarms(chain,
          from: from,
          days: 2,
          leaveMinutes: {
            day: {2: 720},
          });
      expect(overlayOn(overlayLeave), isFalse, reason: '叠加轨整天请假要压叠加轨');
      expect(primaryOn(overlayLeave), isTrue, reason: '叠加轨请假不能连带压主轨');

      final partial = planShiftAlarms(chain,
          from: from,
          days: 2,
          leaveMinutes: {
            day: {1: 60, 2: 60},
          });
      expect(primaryOn(partial), isTrue, reason: '部分请假不抑制闹钟');
      expect(overlayOn(partial), isTrue);

      final otherDay = planShiftAlarms(chain,
          from: from,
          days: 2,
          leaveMinutes: {
            day + 1: {1: 720, 2: 720},
          });
      expect(primaryOn(otherDay), isTrue, reason: '别的日子的请假不串到这天');
      expect(overlayOn(otherDay), isTrue);
    });
  });

  group('按班次规则跨叠加轨匹配', () {
    test('自定义按班次闹钟：匹配叠加轨里的同名班次并去重同一时刻', () {
      // 两轨都是「夜班」且同一触发时刻时只留一条；这里用只出现在叠加轨的班次
      // 「夜班」验证匹配侧确实读了 shiftsOn。
      final chain = _chain();
      final fires = upcomingCustomShiftAlarmTimes(
        hour: 19,
        minute: 0,
        shiftNames: const ['夜班'],
        from: DateTime(2026, 1, 5),
        days: 2,
        shiftsOn: chain.shiftClassesOn,
      );
      expect(fires, isNotEmpty);
      expect(fires.every((f) => f.hour == 19 && f.minute == 0), isTrue);
    });

    test('重复待办按班次：一次发生日只出一条提醒，取叠加轨命中的落点', () {
      final chain = _chain();
      final todo = RecurringTodo(
        id: 1,
        title: '打卡',
        repeat: RecurRepeat.shift,
        startDate: DateTime.utc(2026, 1, 1),
        timeMinute: 19 * 60,
        advanceRemindMinutes: 0,
        shiftNames: const ['夜班'],
      );
      final fires = upcomingFireTimes(
        todo,
        from: DateTime(2026, 1, 5),
        clockMinute: 19 * 60,
        days: 2,
        shiftsOn: chain.shiftClassesOn,
      );
      expect(fires, isNotEmpty);
      expect(fires.every((f) => f.hour == 19 && f.minute == 0), isTrue);
    });
  });
}
