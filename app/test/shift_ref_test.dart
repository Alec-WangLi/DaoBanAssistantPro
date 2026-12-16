// app/test/shift_ref_test.dart
//
// 叠加二期 P0-2：自定义闹钟 / 重复待办「按班次」改成精确的「方案 · 班次」。
//
// 旧数据里的纯班次名必须继续按同名匹配（兼容旧规则）；新规则用带方案 id 的
// 引用键，只命中那一层，同名班次在另一套方案里不再误触发。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/domain/custom_alarm_rule.dart';
import 'package:shiftassistantpro/domain/recurring_todo.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_ref.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';

ShiftClass _night(int id) => ShiftClass(
      id: id,
      name: '夜班',
      abbr: '夜',
      startMinute: 20 * 60,
      endMinute: 8 * 60,
    );

ShiftClass _day(int id) => ShiftClass(
      id: id,
      name: '白班',
      abbr: '白',
      startMinute: 8 * 60,
      endMinute: 20 * 60,
    );

ScheduleChain _chain() {
  final main = ShiftSchedule(
    name: '主方案',
    anchorDate: DateTime.utc(2026, 1, 1),
    classes: [_night(1), _day(2)],
    cycle: const [0, 1],
  );
  final overlay = ShiftSchedule(
    name: '副方案',
    anchorDate: DateTime.utc(2026, 1, 1),
    classes: [_night(3)],
    cycle: const [0],
  );
  return ScheduleChain(
    fallback: main,
    fallbackId: 1,
    overlays: [
      ScheduleOverlay(
        id: 5,
        scheduleId: 2,
        label: '兼职',
        schedule: overlay,
        startDate: DateTime.utc(2026, 1, 1),
        endDate: DateTime.utc(2026, 12, 31),
      ),
    ],
  );
}

void main() {
  test('引用键：方案·班次可逆；旧纯名字不是带方案引用', () {
    final key = shiftRefKey(7, '夜班');
    expect(isQualifiedShiftRef(key), isTrue);
    expect(shiftRefScheduleId(key), 7);
    expect(shiftRefName(key), '夜班');
    expect(isQualifiedShiftRef('夜班'), isFalse);
    expect(shiftRefName('夜班'), '夜班');
    // JSON 编解码保留限定键与旧名字，坏数据不崩。
    final raw = encodeShiftNames([key, '白班', '  ', key]);
    expect(decodeShiftNames(raw), [key, '白班']);
    expect(decodeShiftNames('{bad'), isEmpty);
  });

  test('shiftChoicesFrom：同名班次按方案区分，引用键各自唯一', () {
    final choices = _chain().shiftChoicesFrom(DateTime.utc(2026, 1, 2));
    final night = choices.where((c) => c.shift.name == '夜班').toList();
    expect(night, hasLength(2));
    expect(night.map((c) => c.scheduleId).toSet(), {1, 2});
    expect(night.map((c) => c.refKey).toSet(), hasLength(2));
    expect(night.first.label, contains('主方案'));
    expect(choices.any((c) => c.scheduleName == '副方案' && c.shift.name == '夜班'),
        isTrue);
  });

  test('自定义闹钟：限定引用只命中对应层；旧纯名字仍按同名匹配所有层', () {
    final chain = _chain();
    // 从 1/1 06:00 起两天：1/1 主方案夜班 + 叠加夜班；1/2 主方案白班 + 叠加夜班。
    final from = DateTime(2026, 1, 1, 6);

    final hitOverlay = upcomingCustomShiftAlarmTimes(
      hour: 19,
      minute: 0,
      shiftNames: [shiftRefKey(2, '夜班')],
      from: from,
      days: 2,
      lanesOn: chain.shiftsOn,
    );
    expect(hitOverlay.map((t) => t.day).toSet(), {1, 2});

    final hitMain = upcomingCustomShiftAlarmTimes(
      hour: 19,
      minute: 0,
      shiftNames: [shiftRefKey(1, '夜班')],
      from: from,
      days: 2,
      lanesOn: chain.shiftsOn,
    );
    expect(hitMain.map((t) => t.day).toSet(), {1});

    final legacy = upcomingCustomShiftAlarmTimes(
      hour: 19,
      minute: 0,
      shiftNames: const ['夜班'],
      from: from,
      days: 2,
      lanesOn: chain.shiftsOn,
    );
    expect(legacy.map((t) => t.day).toSet(), {1, 2});
  });

  test('重复待办：限定引用命中对应层；旧名字命中任意层', () {
    final chain = _chain();
    final series = RecurringTodo(
      id: 1,
      title: '带工牌',
      repeat: RecurRepeat.shift,
      shiftNames: [shiftRefKey(2, '夜班')],
      startDate: DateTime.utc(2026, 1, 1),
    );
    final occ = occurrenceOnOrBefore(series, DateTime.utc(2026, 1, 2),
        lanesOn: chain.shiftsOn);
    expect(dayNumber(occ!), dayNumber(DateTime.utc(2026, 1, 2)));

    final mainOnly = RecurringTodo(
      id: 2,
      title: '主夜',
      repeat: RecurRepeat.shift,
      shiftNames: [shiftRefKey(1, '夜班')],
      startDate: DateTime.utc(2026, 1, 1),
    );
    final occ2 = occurrenceOnOrBefore(mainOnly, DateTime.utc(2026, 1, 2),
        lanesOn: chain.shiftsOn);
    expect(dayNumber(occ2!), dayNumber(DateTime.utc(2026, 1, 1)));

    final legacy = RecurringTodo(
      id: 3,
      title: '旧夜',
      repeat: RecurRepeat.shift,
      shiftNames: const ['夜班'],
      startDate: DateTime.utc(2026, 1, 2),
    );
    final occ3 = occurrenceOnOrBefore(legacy, DateTime.utc(2026, 1, 2),
        lanesOn: chain.shiftsOn);
    expect(dayNumber(occ3!), dayNumber(DateTime.utc(2026, 1, 2)));
  });
}
