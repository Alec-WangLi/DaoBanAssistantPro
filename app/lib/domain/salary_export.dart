// app/lib/domain/salary_export.dart
//
// 工资计算的 CSV 导出：纯函数，不碰文件系统，可直接单测（与 `stats_export.dart`
// 同一条路）。
//
// 两种内容：
//   · 月薪（`monthly`）：**工资明细** —— 标题行 + 每一行「项目 / 金额 / 说明」；
//   · 时薪 / 日薪 / 计件：**计薪记录** —— 逐条「日期 / 类型 / 时长或件数 / 单价 /
//     金额 / 说明」。
// UTF-8 带 BOM（Windows 版 Excel 直接双击不乱码）；列内含逗号 / 引号 / 换行时
// 按 RFC 4180 加引号转义。

import '../core/l10n.dart';
import 'salary_model.dart';
import 'salary_config.dart';

/// 导出结果：文件名、CSV 正文（带 BOM）、数据行数（不含表头）。
class SalaryCsvResult {
  const SalaryCsvResult({
    required this.fileName,
    required this.csv,
    required this.rowCount,
  });

  final String fileName;
  final String csv;
  final int rowCount;
}

/// 日期 → `2026-11-02`。
String _dateText(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _cell(String s) {
  if (s.contains(',') || s.contains('"') || s.contains('\n') ||
      s.contains('\r')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

/// 生成某段期间的工资 CSV（表头语言跟当前 [L10n.locale]）。
SalaryCsvResult buildSalaryCsv({
  required SalaryConfig config,
  required SalaryResult result,
  required DateTime from,
  required DateTime to,
}) {
  final rows = <String>[];
  var count = 0;
  final fromText = _dateText(from);
  final toText = _dateText(to);
  final name = config.name.trim();

  if (config.mode == SalaryPayMode.monthly) {
    rows.add([L10n.salaryCsvItem, L10n.salaryCsvAmount, L10n.salaryCsvNote]
        .map(_cell)
        .join(','));
    if (name.isNotEmpty) {
      rows.add('${_cell(L10n.salaryCsvName)},${_cell(name)}');
    }
    rows.add('${_cell(L10n.salaryCsvPeriod)},${_cell('$fromText – $toText')}');
    for (final l in result.lines) {
      rows.add([
        _cell(l.label),
        _cell(formatYuanPlain(l.isDeduction ? -l.amountCents : l.amountCents)),
        _cell(l.detail ?? ''),
      ].join(','));
    }
    rows.add('${_cell(L10n.salaryCsvGross)},${formatYuanPlain(result.grossBeforeTaxCents)}');
    rows.add('${_cell(L10n.salaryCsvNet)},${formatYuanPlain(result.netCents)}');
    count = result.lines.length;
  } else {
    rows.add([
      L10n.salaryCsvDate,
      L10n.salaryCsvKind,
      L10n.salaryCsvQuantity,
      L10n.salaryCsvUnitPrice,
      L10n.salaryCsvAmount,
      L10n.salaryCsvNote,
    ].map(_cell).join(','));
    if (config.mode == SalaryPayMode.piece) {
      for (final e in result.pieceEntries) {
        final d = DateTime.fromMillisecondsSinceEpoch(
            e.day * Duration.millisecondsPerDay,
            isUtc: true);
        rows.add([
          _cell(_dateText(d)),
          _cell(e.processName),
          _cell('${e.count} ${L10n.salaryCsvPieceUnit}'),
          _cell(formatYuanPlain(e.unitPriceCents)),
          _cell(formatYuanPlain(e.amountCents)),
          _cell(e.note ?? ''),
        ].join(','));
        count++;
      }
    } else {
      for (final f in result.days) {
        if (f.payCents == 0) continue;
        final kindName = switch (f.kind) {
          SalaryDayKind.workday => L10n.salaryCsvWorkday,
          SalaryDayKind.restday => L10n.salaryCsvRestday,
          SalaryDayKind.statutoryHoliday => L10n.salaryCsvHoliday,
        };
        final mins = f.totalWorkedMinutes;
        final isHourly = config.mode == SalaryPayMode.hourly;
        final rate = isHourly
            ? config.effectiveHourlyCents()
            : config.dailyRateCents;
        rows.add([
          _cell(_dateText(f.date)),
          _cell(kindName),
          _cell(isHourly
              ? '${mins ~/ 60}h${mins % 60 == 0 ? '' : '${mins % 60}m'}'
              : L10n.salaryDays(1)),
          _cell(formatYuanPlain(rate)),
          _cell(formatYuanPlain(f.payCents)),
          _cell(isHourly ? L10n.salaryCsvHourUnit : L10n.salaryCsvDayUnit),
        ].join(','));
        count++;
      }
    }
    rows.add('${_cell(L10n.salaryCsvGross)},${formatYuanPlain(result.grossBeforeTaxCents)}');
    rows.add('${_cell(L10n.salaryCsvNet)},${formatYuanPlain(result.netCents)}');
  }

  final csv = '\uFEFF${rows.join('\r\n')}\r\n';
  return SalaryCsvResult(
    fileName: 'salary-${_dateText(from)}_${_dateText(to)}.csv',
    csv: csv,
    rowCount: count,
  );
}
