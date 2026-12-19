// app/lib/features/calendar/calendar_lane_view.dart
//
// 日历「按层看」的统一视图模型：网格格子、底栏信息卡、信息卡定高（metrics）
// 三处都从这一个纯函数取同一天要看什么。三处各算一遍的话，只要有一处漏掉
// 叠加 / 筛选 / 按方案记录的规则，就会出现「卡片显示了但高度没算」或
// 「格子有标记但卡片没有」这类静默不一致。
//
// 这里只读、不写库：视图筛选（只看某层）不改变排班、闹钟或任何配置。
import '../../core/l10n.dart';
import '../../domain/day_extra.dart';
import '../../domain/schedule_chain.dart';
import '../../domain/shift_rotation.dart';

/// 日历「只看某层」的视图筛选：全部 / 主方案 / 指定叠加（按 overlay 行 id）。
class LaneViewFilter {
  const LaneViewFilter._(this.kind, this.overlayId);

  static const all = LaneViewFilter._(LaneViewKind.all, null);
  static const primary = LaneViewFilter._(LaneViewKind.primary, null);
  const LaneViewFilter.overlay(int id)
      : kind = LaneViewKind.overlay,
        overlayId = id;

  final LaneViewKind kind;
  final int? overlayId;

  bool get isAll => kind == LaneViewKind.all;
  bool get isPrimary => kind == LaneViewKind.primary;
  bool get isOverlay => kind == LaneViewKind.overlay;

  /// 缓存键用：筛选变了信息卡高度要重新量。
  String get key => switch (kind) {
        LaneViewKind.all => 'all',
        LaneViewKind.primary => 'primary',
        LaneViewKind.overlay => 'overlay:$overlayId',
      };

  /// 把某天全部生效的轨按本筛选过滤。
  List<DayShift> apply(List<DayShift> entries) => switch (kind) {
        LaneViewKind.all => entries,
        LaneViewKind.primary =>
          [for (final e in entries) if (!e.isOverlay && !e.isManual) e],
        LaneViewKind.overlay => [
            for (final e in entries)
              if (e.isOverlay && e.overlayId == overlayId) e,
          ],
      };

  @override
  bool operator ==(Object other) =>
      other is LaneViewFilter &&
      other.kind == kind &&
      other.overlayId == overlayId;

  @override
  int get hashCode => Object.hash(kind, overlayId);
}

enum LaneViewKind { all, primary, overlay }

/// 信息卡里的一行备注（请假 / 加班备注或调班备注）。
///
/// 渲染侧拿 [text] 画一行、拿 [keySuffix] 拼 key；定高侧拿同一个 [text] 量行高。
class LaneNoteLine {
  const LaneNoteLine({
    required this.text,
    required this.isShiftNote,
    required this.keySuffix,
  });

  final String text;

  /// true = 调班备注（`info-card-shift-note`），false = 请假 / 加班备注。
  final bool isShiftNote;

  /// 空串 = 第一条（沿用历史无后缀 key），其余带 `-slot` / `-idN`。
  final String keySuffix;

  String get key => isShiftNote
      ? 'info-card-shift-note$keySuffix'
      : 'info-card-extra-note$keySuffix';
}

/// 某一天按当前筛选看到的内容。
class LaneDayView {
  const LaneDayView({
    required this.entries,
    required this.entryExtras,
    required this.entryNotes,
    required this.fallbackExtra,
    required this.cellExtra,
    required this.hasNoteMarker,
    required this.noteLines,
    required this.daySchedule,
    required this.hasSchedule,
  });

  /// 筛选后当天生效的轨（主方案 + 叠加里符合筛选的那些）。
  final List<DayShift> entries;

  /// 与 [entries] 一一对应的按方案请假 / 加班记录。
  final List<DayExtra?> entryExtras;

  /// 与 [entries] 一一对应的按方案调班备注。
  final List<String?> entryNotes;

  /// 当天没有可见轨时，按可见方案聚合出来的请假 / 加班记录。
  final DayExtra? fallbackExtra;

  /// 格子上的「假 / 加」标记用：把可见轨的请假 / 加班合并成一份。
  final DayExtra? cellExtra;

  /// 格子左上角「有备注」角标：只看调班备注（与从前一致）。
  final bool hasNoteMarker;

  /// 信息卡底部要展示的备注行（按方案各自成行）。
  final List<LaneNoteLine> noteLines;

  /// 信息卡「其他班组」/ 空白表判断用：当前筛选下的主视角方案。
  final ShiftSchedule? daySchedule;

  /// 当前筛选下这天有没有班表在管（空白表也算有）。
  final bool hasSchedule;
}

DayExtra? _mergeExtras(Iterable<DayExtra> vals) {
  final list = vals.where((e) => !e.isEmpty).toList();
  if (list.isEmpty) return null;
  return mergeDayExtras(list);
}

DayExtra? _allDayExtras(DayExtrasByDay extras, int day) {
  final map = extras[day];
  if (map == null || map.isEmpty) return null;
  return _mergeExtras(map.values);
}

String? _allDayNote(DayNotesByDay notes, int day) {
  final map = notes[day];
  if (map == null || map.isEmpty) return null;
  final vals = [
    for (final n in map.values)
      if (n.isNotEmpty) n,
  ];
  if (vals.isEmpty) return null;
  return vals.join(' / ');
}

String? _noteForEntry(DayNotesByDay notes, int day, int? scheduleId) {
  if (scheduleId != null) return notes[day]?[scheduleId];
  return _allDayNote(notes, day);
}

DayExtra? _entryExtra(DayExtrasByDay extras, int day, int? scheduleId) {
  if (scheduleId != null) return extras[day]?[scheduleId];
  return _allDayExtras(extras, day);
}

DayExtra? _extrasForIds(DayExtrasByDay extras, int day, List<int> ids) {
  final map = extras[day];
  if (map == null || map.isEmpty) return null;
  final vals = <DayExtra>[];
  for (final id in ids) {
    final e = map[id];
    if (e != null) vals.add(e);
  }
  // 没有方案 id 的老链 / 哨兵 0：退回当天全部记录，保持旧行为。
  if (vals.isEmpty && ids.length == 1 && ids.first == 0) {
    return _mergeExtras(map.values);
  }
  if (vals.isEmpty) return null;
  return _mergeExtras(vals);
}

bool _hasNoteForIds(DayNotesByDay notes, int day, List<int> ids) {
  final map = notes[day];
  if (map == null || map.isEmpty) return false;
  var any = false;
  for (final id in ids) {
    final n = map[id];
    if (n != null && n.isNotEmpty) {
      any = true;
      break;
    }
  }
  if (!any && ids.length == 1 && ids.first == 0) {
    return map.values.any((n) => n.isNotEmpty);
  }
  return any;
}

ScheduleOverlay? _overlayById(ScheduleChain? chain, int? id) {
  if (chain == null || id == null) return null;
  for (final o in chain.overlays) {
    if (o.id == id) return o;
  }
  return null;
}

String _labelForId(ScheduleChain? chain, DateTime date, int id) {
  if (chain == null) return '';
  if (chain.scheduleIdOn(date) == id) {
    return chain.scheduleOn(date)?.name ?? '';
  }
  for (final o in chain.overlays) {
    if (o.scheduleId == id) return o.displayLabel;
  }
  return '';
}

/// 组装某天在当前筛选下要显示的内容。
LaneDayView buildLaneDayView({
  required ScheduleChain? chain,
  required DateTime date,
  required LaneViewFilter filter,
  required DayExtrasByDay extras,
  required DayNotesByDay notes,
}) {
  final day = dayNumber(date);
  final allEntries = chain?.shiftsOn(date) ?? const <DayShift>[];
  final entries = filter.apply(allEntries);
  final primaryId = chain?.scheduleIdOn(date);
  final primarySchedule = chain?.scheduleOn(date);
  final overlay = filter.isOverlay ? _overlayById(chain, filter.overlayId) : null;
  final overlayActive = overlay != null && overlay.activeOn(date);

  final ShiftSchedule? daySchedule;
  final bool hasSchedule;
  if (filter.isOverlay) {
    daySchedule = overlayActive ? overlay.schedule : null;
    hasSchedule = overlayActive;
  } else {
    daySchedule = primarySchedule;
    hasSchedule = filter.isPrimary
        ? primarySchedule != null
        : (chain?.hasScheduleOn(date) ?? false);
  }

  // 可见的记录归属方案 id（有序、去重）。主方案空白表的日子也把主方案 id 算进来，
  // 这样主方案的请假 / 备注在「没有可见轨」时仍然显示。
  final ids = <int>[];
  void addId(int? id) {
    final v = id ?? 0;
    if (!ids.contains(v)) ids.add(v);
  }

  if (filter.isOverlay) {
    if (overlayActive) addId(overlay.scheduleId);
  } else {
    for (final e in entries) {
      // 手动临时班次没有方案行（哨兵 -1 不该混进按方案归属的 ids）。
      if (e.isManual) continue;
      addId(e.scheduleId);
    }
    if (filter.isPrimary) {
      addId(primaryId);
    } else {
      // 全部层：主方案（哪怕空白表）+ 所有生效叠加。
      addId(primaryId);
      for (final o in chain?.overlays ?? const <ScheduleOverlay>[]) {
        if (!o.activeOn(date)) continue;
        if (primaryId != null && o.scheduleId == primaryId) continue;
        addId(o.scheduleId);
      }
    }
  }

  final entryExtras = <DayExtra?>[
    for (final e in entries)
      e.isManual ? null : _entryExtra(extras, day, e.scheduleId),
  ];
  final entryNotes = <String?>[
    for (final e in entries)
      e.isManual ? null : _noteForEntry(notes, day, e.scheduleId),
  ];

  final cellExtra = _extrasForIds(extras, day, ids);
  final hasNoteMarker = _hasNoteForIds(notes, day, ids);

  // 备注行：逐轨各自成行；没有轨时（空白表 / 未排班）按可见方案聚合的单独记录
  // 也成行。行高度量与渲染共用这一份列表。
  final noteLines = <LaneNoteLine>[];
  final seen = <int>{};
  final multiEntries = entries.length > 1;
  for (var i = 0; i < entries.length; i++) {
    final e = entries[i];
    if (!e.isManual) seen.add(e.scheduleId ?? 0);
    final extra = entryExtras[i];
    final extraText =
        L10n.dayExtraNoteLine(extra?.leaveNote, extra?.overtimeNote);
    final prefix = multiEntries ? '${e.sourceLabel} · ' : '';
    final suffix = e.slot == 0 ? '' : '-${e.slot}';
    if (extraText != null) {
      noteLines.add(LaneNoteLine(
        text: '$prefix$extraText',
        isShiftNote: false,
        keySuffix: suffix,
      ));
    }
    final note = entryNotes[i];
    if (note != null && note.isNotEmpty) {
      noteLines.add(LaneNoteLine(
        text: '$prefix${L10n.shiftNoteLine(note)}',
        isShiftNote: true,
        keySuffix: suffix,
      ));
    }
  }

  final remaining = [
    for (final id in ids)
      if (!seen.contains(id)) id,
  ];
  final prefixExtra = entries.isNotEmpty || remaining.length > 1 || ids.length > 1;
  for (final id in remaining) {
    final extra = extras[day]?[id];
    final note = notes[day]?[id];
    final label = _labelForId(chain, date, id);
    final prefix = prefixExtra && label.isNotEmpty ? '$label · ' : '';
    final suffix = '-id$id';
    final extraText =
        L10n.dayExtraNoteLine(extra?.leaveNote, extra?.overtimeNote);
    if (extraText != null) {
      noteLines.add(LaneNoteLine(
        text: '$prefix$extraText',
        isShiftNote: false,
        keySuffix: suffix,
      ));
    }
    if (note != null && note.isNotEmpty) {
      noteLines.add(LaneNoteLine(
        text: '$prefix${L10n.shiftNoteLine(note)}',
        isShiftNote: true,
        keySuffix: suffix,
      ));
    }
  }

  return LaneDayView(
    entries: entries,
    entryExtras: entryExtras,
    entryNotes: entryNotes,
    fallbackExtra: entries.isEmpty ? cellExtra : null,
    cellExtra: cellExtra,
    hasNoteMarker: hasNoteMarker,
    noteLines: noteLines,
    daySchedule: daySchedule,
    hasSchedule: hasSchedule,
  );
}
