// app/lib/domain/stats_export.dart
//
// 统计数据的 CSV 导出：纯函数，不碰文件系统，可直接单测。
//
// 口径与统计页**同源**（`shift_stats.dart`）：逐天判「上班 / 休息 / 整天请假 /
// 无班次 / 未排班」，工时 = 班次时长 − 请假；跨午夜的夜班整段算在上班开始那天。
// 一天有多轨（主方案 + 叠加）时**每轨一行**，`方案/来源` 列标明来自主方案还是
// 哪条叠加；请假 / 加班按该轨所属方案读。
//
// 表头与枚举顺序固定：字段勾选只决定**出现哪几列**，不改变列序 —— 同一个 App
// 导出的两份 CSV 永远能拼在一起。
import '../core/l10n.dart';
import 'day_extra.dart';
import 'lunar_info.dart';
import 'schedule_chain.dart';
import 'shift_rotation.dart';
import 'shift_stats.dart';

/// 可勾选的导出字段。声明顺序 = 列顺序。
enum StatsExportField {
  date,
  weekday,
  source,
  status,
  shift,
  times,
  hours,
  leaveKind,
  leave,
  overtime,
  night,
  holiday,
  note,
}

/// 导出结果：文件名、CSV 正文（带 BOM）、数据行数。
class StatsCsvResult {
  const StatsCsvResult({
    required this.fileName,
    required this.csv,
    required this.rowCount,
  });

  final String fileName;
  final String csv;
  final int rowCount;
}

String statsExportHeader(StatsExportField f) => switch (f) {
      StatsExportField.date => L10n.exportFieldDate,
      StatsExportField.weekday => L10n.exportFieldWeekday,
      StatsExportField.source => L10n.exportFieldSource,
      StatsExportField.status => L10n.exportFieldStatus,
      StatsExportField.shift => L10n.exportFieldShift,
      StatsExportField.times => L10n.exportFieldTimes,
      StatsExportField.hours => L10n.exportFieldHours,
      StatsExportField.leaveKind => L10n.exportFieldLeaveKind,
      StatsExportField.leave => L10n.exportFieldLeave,
      StatsExportField.overtime => L10n.exportFieldOvertime,
      StatsExportField.night => L10n.exportFieldNight,
      StatsExportField.holiday => L10n.exportFieldHoliday,
      StatsExportField.note => L10n.exportFieldNote,
    };

/// 选择条上的**短标签**。
///
/// CSV 表头可以写全（「工时（小时）」），但字段 chip 在 200dp 小窗里只有约 76dp
/// 的内容宽 —— 5 个汉字就横向溢出。这里一律压到 4 个汉字 / 短英文，含义靠
/// 「导出统计」这个上下文自己说清楚。
String statsExportChipHeader(StatsExportField f) => switch (f) {
      StatsExportField.date => L10n.t('日期', 'Date'),
      StatsExportField.weekday => L10n.t('星期', 'Weekday'),
      StatsExportField.source => L10n.t('排班', 'Source'),
      StatsExportField.status => L10n.t('状态', 'Status'),
      StatsExportField.shift => L10n.t('班次', 'Shift'),
      StatsExportField.times => L10n.t('时间', 'Times'),
      StatsExportField.hours => L10n.t('工时', 'Hours'),
      StatsExportField.leaveKind => L10n.t('请假类型', 'Leave'),
      StatsExportField.leave => L10n.t('请假时长', 'Leave h'),
      StatsExportField.overtime => L10n.t('加班时长', 'Overtime'),
      StatsExportField.night => L10n.t('夜班', 'Night'),
      StatsExportField.holiday => L10n.t('节假日', 'Holiday'),
      StatsExportField.note => L10n.t('备注', 'Note'),
    };

/// 生成 [from]..[to]（闭区间）的逐日逐轨 CSV。
///
/// 空字段集仍会写表头：调用方禁止「一列都不选」（界面层拦），这里只做兜底。
StatsCsvResult buildStatsCsv({
  required ScheduleChain? chain,
  required DayExtrasByDay extras,
  required DateTime from,
  required DateTime to,
  required Set<StatsExportField> fields,
  StatsScope scope = StatsScope.all,
}) {
  final start = dayNumber(from);
  final end = dayNumber(to);
  final ordered = [
    for (final f in StatsExportField.values)
      if (fields.contains(f)) f,
  ];
  final rows = <String>[
    ordered.map((f) => _cell(statsExportHeader(f))).join(','),
  ];
  var count = 0;

  ScheduleOverlay? overlay;
  if (scope.isOverlay) {
    for (final o in chain?.overlays ?? const <ScheduleOverlay>[]) {
      if (o.id == scope.overlayId) {
        overlay = o;
        break;
      }
    }
  }

  void writeRow({
    required DateTime date,
    required int day,
    required String source,
    required String status,
    required String shiftNames,
    required String times,
    required int? worked,
    required DayExtra? extra,
    required String nightText,
  }) {
    final leave = extra?.leaveMinutes ?? 0;
    final overtime = extra?.overtimeMinutes ?? 0;
    final values = <StatsExportField, String>{
      StatsExportField.date: L10n.isoDate(date),
      StatsExportField.weekday: L10n.weekdayShort(date),
      StatsExportField.source: source,
      StatsExportField.status: status,
      StatsExportField.shift: shiftNames,
      StatsExportField.times: times,
      StatsExportField.hours: worked == null ? '' : _hours(worked),
      StatsExportField.leaveKind:
          leave > 0 ? (L10n.leaveKindLabel(extra?.leaveKind) ?? '') : '',
      StatsExportField.leave: leave > 0
          ? (isAnnualLeaveKind(extra?.leaveKind)
              ? L10n.annualLeaveDaysText(annualLeaveDaysFromMinutes(leave))
              : _hours(leave))
          : '',
      StatsExportField.overtime: overtime > 0 ? _hours(overtime) : '',
      StatsExportField.night: nightText,
      StatsExportField.holiday: holidayNameOf(date) ?? '',
      StatsExportField.note:
          L10n.dayExtraNoteLine(extra?.leaveNote, extra?.overtimeNote) ?? '',
    };
    rows.add(ordered.map((f) => _cell(values[f] ?? '')).join(','));
    count++;
  }

  DayExtra? mergedAll(int day) {
    final map = extras[day];
    if (map == null || map.isEmpty) return null;
    final list = map.values.where((e) => !e.isEmpty).toList();
    return list.isEmpty ? null : mergeDayExtras(list);
  }

  for (var n = start; n <= end; n++) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      n * Duration.millisecondsPerDay,
      isUtc: true,
    );
    final day = n;
    final primary = chain?.scheduleOn(date);
    final primaryId = chain?.scheduleIdOn(date);
    final allLanes = chain?.shiftsOn(date) ?? const <DayShift>[];
    var lanes = allLanes;
    if (scope.isOverlay) {
      final o = overlay;
      if (o == null || !o.activeOn(date)) continue;
      if (primaryId != null && primaryId == o.scheduleId) continue;
      lanes = [
        for (final e in allLanes)
          if (e.isOverlay && e.overlayId == o.id) e,
      ];
    } else if (scope.isPrimary) {
      lanes = [
        for (final e in allLanes)
          if (!e.isOverlay && !e.isManual) e,
      ];
    }

    if (lanes.isEmpty) {
      final status = scope.isOverlay || scope.isPrimary
          ? ((scope.isOverlay ? true : primary != null)
              ? L10n.exportStatusBlank
              : L10n.exportStatusUnscheduled)
          : ((chain?.hasScheduleOn(date) ?? false)
              ? L10n.exportStatusBlank
              : L10n.exportStatusUnscheduled);
      final extra = scope.isOverlay
          ? dayExtraOn(extras, day, overlay?.scheduleId)
          : scope.isPrimary
              ? (primaryId != null
                  ? dayExtraOn(extras, day, primaryId)
                  : mergedAll(day))
              : mergedAll(day);
      final source = overlay != null
          ? L10n.statsSourceOverlay(overlay.displayLabel)
          : (primary != null ? L10n.statsSourcePrimary(primary.name) : '');
      writeRow(
        date: date,
        day: day,
        source: source,
        status: status,
        shiftNames: '',
        times: '',
        worked: null,
        extra: extra,
        nightText: '',
      );
      continue;
    }

    for (final lane in lanes) {
      final DayExtra? extra = lane.isManual
          ? null
          : lane.scheduleId != null
              ? dayExtraOn(extras, day, lane.scheduleId)
              : mergedAll(day);
      final c = lane.shift;
      String status;
      int? worked;
      if (c.isRest) {
        status = L10n.exportStatusRest;
      } else {
        final d = shiftDurationMinutes(c);
        if (d == null) {
          status = L10n.exportStatusWork;
          worked = null;
        } else {
          final leave = extra?.leaveMinutes ?? 0;
          if (leave >= d) {
            status = L10n.exportStatusFullLeave;
            worked = null;
          } else {
            status = L10n.exportStatusWork;
            worked = d - leave > 0 ? d - leave : 0;
          }
        }
      }
      writeRow(
        date: date,
        day: day,
        source: lane.isManual
            ? L10n.statsSourceManual()
            : lane.isOverlay
                ? L10n.statsSourceOverlay(lane.sourceLabel)
                : L10n.statsSourcePrimary(lane.sourceLabel),
        status: status,
        shiftNames: c.name,
        times: _timeRange(c),
        worked: worked,
        extra: extra,
        nightText: c.isNight ? L10n.exportYes : L10n.exportNo,
      );
    }
  }

  // UTF-8 BOM：Windows 版 Excel 双击打开不认无 BOM 的 UTF-8 中文。
  final csv = '﻿${rows.join('\r\n')}\r\n';
  return StatsCsvResult(
    fileName: 'shift-stats-${L10n.isoDate(from)}_${L10n.isoDate(to)}.csv',
    csv: csv,
    rowCount: count,
  );
}

/// 分钟 → 小时。整小时不写 `.00`，半小时写 `.5`。
String _hours(int minutes) {
  final h = minutes / 60;
  final s = h.toStringAsFixed(2);
  return s
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

/// `08:00–20:00`；跨午夜在末尾标「（次日）」。
String _timeRange(ShiftClass? c) {
  final s = c?.startMinute, e = c?.endMinute;
  if (s == null || e == null) return '';
  final nextDay = e > 1440 || e < s;
  final endClock = formatClock(e > 1440 ? e - 1440 : e);
  final suffix = nextDay ? (L10n.isEn ? ' (+1d)' : '（次日）') : '';
  return '${formatClock(s)}–$endClock$suffix';
}

/// CSV 单元格转义：只在真的需要时加引号（Excel 对多余引号很敏感）。
String _cell(String s) {
  if (s.contains(',') || s.contains('"') || s.contains('\n') ||
      s.contains('\r')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}
