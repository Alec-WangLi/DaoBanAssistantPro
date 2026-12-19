// 叠加二期 P0-1 / P1-4 的纯视图模型：日历格子、信息卡与定高共用的
// `buildLaneDayView` 必须按筛选与方案各自取班次、请假 / 加班、调班备注。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/calendar/calendar_lane_view.dart';

ShiftSchedule _primary({bool blank = false}) => ShiftSchedule(
      name: '主方案',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: blank
          ? const []
          : const [
              ShiftClass(
                  id: 1,
                  name: '白班',
                  abbr: '白',
                  startMinute: 480,
                  endMinute: 1200,
                  color: 0xFF4C8DFF),
            ],
      cycle: blank ? const [] : const [0],
    );

ShiftSchedule _extra() => ShiftSchedule(
      name: '副方案',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(
            id: 2,
            name: '夜班',
            abbr: '夜',
            startMinute: 1200,
            endMinute: 480,
            color: 0xFF7A5CFF),
      ],
      cycle: const [0],
    );

ScheduleChain _chain({bool primaryBlank = false}) => ScheduleChain(
      fallback: _primary(blank: primaryBlank),
      fallbackId: 1,
      overlays: [
        ScheduleOverlay(
          id: 7,
          scheduleId: 2,
          label: '兼职',
          color: 0xFF00AA00,
          schedule: _extra(),
          startDate: DateTime.utc(2026, 1, 1),
          endDate: DateTime.utc(2026, 1, 31),
        ),
      ],
    );

void main() {
  setUp(() => L10n.locale = 'zh');
  final day = DateTime(2026, 1, 2);
  final dayNo = dayNumber(day);
  final extras = <int, Map<int, DayExtra>>{
    dayNo: const {
      1: DayExtra(leaveMinutes: 120, leaveNote: '主假'),
      2: DayExtra(overtimeMinutes: 60, overtimeNote: '副加'),
    },
  };
  final notes = <int, Map<int, String>>{
    dayNo: const {1: '主调', 2: '副调'},
  };

  LaneDayView view(
    LaneViewFilter filter, {
    DateTime? date,
    ScheduleChain? chain,
    DayExtrasByDay? customExtras,
    DayNotesByDay? customNotes,
  }) =>
      buildLaneDayView(
        chain: chain ?? _chain(),
        date: date ?? day,
        filter: filter,
        extras: customExtras ?? extras,
        notes: customNotes ?? notes,
      );

  test('全部层：两条轨各自显示自己的记录，备注行带层名前缀', () {
    final v = view(LaneViewFilter.all);
    expect(v.entries.map((e) => e.shift.name), ['白班', '夜班']);
    expect(v.entryExtras[0]?.leaveMinutes, 120);
    expect(v.entryExtras[1]?.overtimeMinutes, 60);
    expect(v.entryNotes, ['主调', '副调']);
    expect(v.cellExtra?.leaveMinutes, 120);
    expect(v.cellExtra?.overtimeMinutes, 60);
    expect(v.hasNoteMarker, isTrue);
    expect(v.fallbackExtra, isNull);
    expect(v.daySchedule?.name, '主方案');
    expect(v.hasSchedule, isTrue);

    expect(v.noteLines.map((l) => l.text).toList(), [
      '主方案 · 请假备注：主假',
      '主方案 · 备注：主调',
      '兼职 · 加班备注：副加',
      '兼职 · 备注：副调',
    ]);
    expect(v.noteLines[0].key, 'info-card-extra-note');
    expect(v.noteLines[1].key, 'info-card-shift-note');
    expect(v.noteLines[2].key, 'info-card-extra-note-1');
    expect(v.noteLines[3].key, 'info-card-shift-note-1');
  });

  test('只看主方案：隐藏叠加轨，只显示主方案自己的记录', () {
    final v = view(LaneViewFilter.primary);
    expect(v.entries.map((e) => e.shift.name), ['白班']);
    expect(v.entryExtras.single?.leaveMinutes, 120);
    expect(v.entryExtras.single?.overtimeMinutes, 0);
    expect(v.entryNotes, ['主调']);
    expect(v.cellExtra?.leaveMinutes, 120);
    expect(v.cellExtra?.overtimeMinutes, 0,
        reason: '格子的「加」标记不能来自被隐藏的叠加轨');
    expect(v.noteLines.map((l) => l.text).toList(), [
      '请假备注：主假',
      '备注：主调',
    ]);
    expect(v.daySchedule?.name, '主方案');
    expect(v.hasSchedule, isTrue);
  });

  test('只看某条叠加：只显示叠加轨与它自己的记录', () {
    final v = view(const LaneViewFilter.overlay(7));
    expect(v.entries.map((e) => e.shift.name), ['夜班']);
    expect(v.entryExtras.single?.overtimeMinutes, 60);
    expect(v.entryExtras.single?.leaveMinutes, 0);
    expect(v.entryNotes, ['副调']);
    expect(v.cellExtra?.overtimeMinutes, 60);
    expect(v.cellExtra?.leaveMinutes, 0);
    expect(v.noteLines.map((l) => l.text).toList(), [
      '加班备注：副加',
      '备注：副调',
    ]);
    // 叠加的 slot 是 1，即使只看它也保留 -1 后缀，避免与主轨 key 冲突。
    expect(v.noteLines.map((l) => l.key).toList(), [
      'info-card-extra-note-1',
      'info-card-shift-note-1',
    ]);
    expect(v.daySchedule?.name, '副方案');
    expect(v.hasSchedule, isTrue);
  });

  test('叠加不在生效区间：只看该叠加当天为空且不算有排班', () {
    final outside = DateTime(2026, 2, 2);
    final v = view(const LaneViewFilter.overlay(7), date: outside);
    expect(v.entries, isEmpty);
    expect(v.entryExtras, isEmpty);
    expect(v.entryNotes, isEmpty);
    expect(v.cellExtra, isNull);
    expect(v.hasNoteMarker, isFalse);
    expect(v.noteLines, isEmpty);
    expect(v.fallbackExtra, isNull);
    expect(v.daySchedule, isNull);
    expect(v.hasSchedule, isFalse);

    // 全部层那天仍看得到主方案。
    final all = view(LaneViewFilter.all, date: outside);
    expect(all.entries.map((e) => e.shift.name), ['白班']);
    expect(all.hasSchedule, isTrue);
  });

  test('主方案是空白表：主方案自己的备注在全部层里也按层名前缀保留', () {
    final chain = _chain(primaryBlank: true);
    final blankExtras = <int, Map<int, DayExtra>>{
      dayNo: const {1: DayExtra(leaveMinutes: 240, leaveNote: '空白表假')},
    };
    final v = view(LaneViewFilter.all,
        chain: chain, customExtras: blankExtras, customNotes: const {});
    expect(v.entries.map((e) => e.shift.name), ['夜班']);
    expect(v.fallbackExtra, isNull);
    expect(v.cellExtra?.leaveMinutes, 240);
    expect(v.noteLines.map((l) => l.text).toList(), [
      '主方案 · 请假备注：空白表假',
    ]);
    expect(v.noteLines.single.keySuffix, '-id1');

    final primary = view(LaneViewFilter.primary,
        chain: chain, customExtras: blankExtras, customNotes: const {});
    expect(primary.entries, isEmpty);
    expect(primary.fallbackExtra?.leaveMinutes, 240);
    expect(primary.cellExtra?.leaveMinutes, 240);
    expect(primary.entryExtras, isEmpty);
    expect(primary.noteLines.map((l) => l.text).toList(), [
      '请假备注：空白表假',
    ]);
    expect(primary.noteLines.single.keySuffix, '-id1');
    expect(primary.hasSchedule, isTrue, reason: '空白表仍算有班表在管');
  });
}
