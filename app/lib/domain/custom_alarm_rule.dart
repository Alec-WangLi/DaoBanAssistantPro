// app/lib/domain/custom_alarm_rule.dart
//
// 自定义闹钟的纯规则：重复类型常量、标题回落、重复文案、按班次的触发时刻。
//
// 与 `recurring_todo.dart` 一样：**不读时钟、不碰通道**，`from` 由调用方注入。
// 按班次这一档与重复待办的「按班次」以及班次联动闹钟共用 `alarmDayAnchor`
// （见 `shift_rotation.dart`）的落点判据 —— 三处各写一份必然分岔，症状是
// 「界面上写 00:30、实际次日才响」这种不报错的错。
import 'dart:convert';

import '../core/l10n.dart';
import 'schedule_chain.dart';
import 'shift_ref.dart';
import 'shift_rotation.dart';

/// 自定义闹钟的重复方式（`custom_alarms.repeat_type` 的取值）。
///
/// 0/1/2 是历史值，顺序别动；3 是按班次（与 `RecurRepeat.shift` 的序号刚好
/// 相同只是巧合，两边映射各自显式写，别互相 index 转换）。
const int customRepeatOnce = 0;
const int customRepeatDaily = 1;
const int customRepeatWeekly = 2;
const int customRepeatShift = 3;

/// `shift_names` 列（JSON 数组）→ 引用键列表。空 / 坏数据一律当「没选」。
///
/// 数组元素可以是旧纯班次名，也可以是 `shiftRefKey()` 产出的「方案 · 班次」
/// 限定引用（见 `domain/shift_ref.dart`）。坏数据不崩 —— 这列只在界面写，用户
/// 手改坏了不该让整个闹钟页打不开。
List<String> decodeShiftNames(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  try {
    final v = jsonDecode(raw);
    if (v is! List) return const [];
    return [
      for (final x in v)
        if (x is String) x.trim(),
    ].where((s) => s.isNotEmpty && shiftRefName(s).isNotEmpty).toList();
  } catch (_) {
    return const [];
  }
}

/// 引用键列表 → `shift_names` 列：去空白、去重、保序；空列表写 null。
String? encodeShiftNames(List<String> names) {
  final clean = <String>[];
  for (final n in names) {
    final t = n.trim();
    if (t.isNotEmpty && !clean.contains(t)) clean.add(t);
  }
  return clean.isEmpty ? null : jsonEncode(clean);
}

/// 响铃 / 通知 / 摘要里的标题：有标题用标题，否则回落本地化「自定义闹钟」。
String customAlarmLabel(String title) {
  final t = title.trim();
  return t.isEmpty ? L10n.customAlarmTitle : t;
}

/// 自定义闹钟的重复规则文案（列表第二行、响铃界面第二行、诊断共用）。
///
/// 每周用 `everyWeekOn` + `ruleWeekday`（「每周一、三」）而不是「每周 · 周一、周三」——
/// 与重复待办同一套文案；按班次用 `everyShift`（「每次白班、大休」）。
String customAlarmRuleLabel({
  required int repeatType,
  DateTime? onceDate,
  int weekdays = 0,
  List<String> shiftNames = const [],
  DateTime? now,
}) {
  switch (repeatType) {
    case customRepeatOnce:
      if (onceDate == null) return L10n.once;
      final day =
          now == null ? L10n.monthDay(onceDate) : L10n.alarmDayLabel(onceDate, now);
      return '${L10n.once} · $day';
    case customRepeatWeekly:
      final days = <int>[
        for (var i = 0; i < 7; i++)
          if ((weekdays & (1 << i)) != 0) i,
      ];
      if (days.isEmpty) return L10n.weekly;
      return L10n.everyWeekOn(days);
    case customRepeatShift:
      if (shiftNames.isEmpty) return L10n.repeatShift;
      return L10n.everyShift(shiftRefNames(shiftNames));
    case customRepeatDaily:
    default:
      return L10n.daily;
  }
}

/// 按班次重复的自定义闹钟：从 [from] 起未来 `days` 天内、最多 [cap] 个触发时刻。
///
/// **不晚于 [from] 的时刻丢掉，整串升序** —— 原生队列只弹队首、续队尾，乱序里
/// 排在后面的较早时刻永远不会响（与 `upcomingFireTimes` 同一条理由）。
///
/// 扫描起点是 [from] **前一天**：昨天那个班次配一个落在「次日」档的钟点（夜班
/// 20:30–次日 08:30 配 00:30）可能在今天才响。只从今天起扫会漏掉它。
///
/// 落点与重复待办「按班次」共用 [shiftAnchoredMoment] / [alarmDayAnchor]：
/// 钟点落在值班窗口内按窗口所在那天算（跨午夜落次日），否则晚于上班钟点落前一天，
/// 其余取离窗口更近的一侧；休息班次没有时间，自然落在当天。
///
/// [shiftOn] 来自排班链的 `shiftOn`（已含按时段衔接与按天改班）；**不读**
/// 「按天关班次闹钟」覆盖表与请假表 —— 那是班次联动闹钟自己的规则，自定义闹钟
/// 独立于上班（与重复待办同一条边界）。
///
/// [lanesOn] 给的是带方案 id 的完整轨道（叠加二期）：限定引用靠它区分「主方案
/// 的夜班」和「叠加方案的夜班」。旧回调 [shiftsOn] / [shiftOn] 没有方案 id，只
/// 能按旧口径匹配纯班次名。
List<DateTime> upcomingCustomShiftAlarmTimes({
  required int hour,
  required int minute,
  required List<String> shiftNames,
  required DateTime from,
  int days = 180,
  int cap = 200,
  ShiftClass? Function(DateTime day)? shiftOn,
  Iterable<ShiftClass> Function(DateTime day)? shiftsOn,
  Iterable<DayShift> Function(DateTime day)? lanesOn,
}) {
  if (shiftNames.isEmpty ||
      (shiftOn == null && shiftsOn == null && lanesOn == null)) {
    return const [];
  }
  final clock = hour * 60 + minute;
  // 日期加减一律 UTC 纯日期（溢出由 DateTime.utc 规范化），与 `dateOnly` 同口径。
  final base = DateTime.utc(from.year, from.month, from.day);
  final start = DateTime.utc(base.year, base.month, base.day - 1);
  final horizon = from.add(Duration(days: days));
  final hits = <DateTime>[];
  Iterable<ShiftClass> matchingShifts(DateTime day) sync* {
    if (lanesOn != null) {
      for (final lane in lanesOn(day)) {
        if (shiftNames.any((k) => shiftRefMatches(k,
            name: lane.shift.name, scheduleId: lane.scheduleId))) {
          yield lane.shift;
        }
      }
    } else if (shiftsOn != null) {
      for (final s in shiftsOn(day)) {
        if (shiftNames.any(
            (k) => shiftRefMatches(k, name: s.name, scheduleId: null))) {
          yield s;
        }
      }
    } else {
      final shift = shiftOn?.call(day);
      if (shift != null &&
          shiftNames.any(
              (k) => shiftRefMatches(k, name: shift.name, scheduleId: null))) {
        yield shift;
      }
    }
  }

  // 最多偏移一天：扫到 from+days+1 天才不会漏掉「from+days 那天的前一天档」附近
  // 的边界，之后按 horizon 统一截断。
  for (var i = 0; i <= days + 2; i++) {
    final day = DateTime.utc(start.year, start.month, start.day + i);
    for (final shift in matchingShifts(day)) {
      final fire = shiftAnchoredMoment(day, clock, shift: shift);
      if (fire.isBefore(from)) continue;
      hits.add(fire);
    }
  }
  hits.sort();
  final out = <DateTime>[];
  for (final f in hits) {
    if (f.isAfter(horizon)) break;
    if (out.isNotEmpty && out.last == f) continue;
    out.add(f);
    if (out.length >= cap) break;
  }
  return out;
}
