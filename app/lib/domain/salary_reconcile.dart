// app/lib/domain/salary_reconcile.dart
//
// 发薪后对账的纯逻辑（v0.15.9）：两个 prefs 字段（月度实际收入 / 个税 App
// 全年收入）的 JSON 编解码与容错解析、月度差额与快捷处理（记入本月奖金 /
// 绩效、记入补发 / 补扣）、年度对账汇总。纯 Dart，不依赖 Flutter。
//
// 口径：
//   · 实际收入 = 工资条「应发合计」或个税 App「本期收入」（税前，分）。
//   · 差额 = 实际 − 估算（App 算出的 `SalaryResult.grossBeforeTaxCents`）。
//   · 脏数据逐条丢弃，绝不因为一条读不懂的记录让工资页打不开。

import 'dart:convert' show jsonDecode, jsonEncode;

import 'salary_config.dart';

/// 月度实际收入：键 `YYYYMM`（年 × 100 + 月），值 = 实际应发合计（分，税前）。
typedef SalaryMonthlyActuals = Map<int, int>;

/// 年度实际收入：键 = 年份（如 2026），值 = 个税 App 全年收入（分）。
typedef SalaryAnnualActuals = Map<int, int>;

const int _maxCents = 9999999999;

/// 月度实际收入 → 规范 JSON（键 `YYYYMM` 升序；负数 / 越界丢弃，0 保留）。
String salaryMonthlyActualsToJson(SalaryMonthlyActuals actuals) {
  final keys = <int>[
    for (final e in actuals.entries)
      if (e.value >= 0 &&
          e.value <= _maxCents &&
          e.key >= 200001 &&
          e.key <= 210012 &&
          e.key % 100 >= 1 &&
          e.key % 100 <= 12)
        e.key,
  ]..sort();
  return jsonEncode(<String, int>{
    for (final k in keys) '$k': actuals[k]!,
  });
}

/// 容错解析月度实际收入：接受 JSON 字符串或已解好的 Map；键接受 `YYYYMM` 与
/// `YYYY-MM` 两种写法；坏键 / 负值 / 越界逐条丢弃。
SalaryMonthlyActuals salaryMonthlyActualsFromJson(Object? raw) {
  Object? decoded = raw;
  if (raw is String) {
    if (raw.trim().isEmpty) return const <int, int>{};
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return const <int, int>{};
    }
  }
  if (decoded is! Map) return const <int, int>{};
  final out = <int, int>{};
  final keyPattern = RegExp(r'^(\d{4})-?(\d{2})$');
  for (final e in decoded.entries) {
    final m = keyPattern.firstMatch('${e.key}'.trim());
    if (m == null) continue;
    final y = int.parse(m.group(1)!), mo = int.parse(m.group(2)!);
    if (y < 2000 || y > 2100 || mo < 1 || mo > 12) continue;
    final v = e.value;
    int? cents;
    if (v is int) cents = v;
    if (v is num) cents = v.round();
    if (cents == null || cents < 0 || cents > _maxCents) continue;
    out[y * 100 + mo] = cents;
  }
  return out;
}

/// 年度实际收入 → 规范 JSON（键 `YYYY` 升序；负数 / 越界丢弃，0 保留）。
String salaryAnnualActualsToJson(SalaryAnnualActuals actuals) {
  final keys = <int>[
    for (final e in actuals.entries)
      if (e.value >= 0 &&
          e.value <= _maxCents &&
          e.key >= 2000 &&
          e.key <= 2100)
        e.key,
  ]..sort();
  return jsonEncode(<String, int>{
    for (final k in keys) '$k': actuals[k]!,
  });
}

/// 容错解析年度实际收入：坏键 / 负值 / 越界逐条丢弃。
SalaryAnnualActuals salaryAnnualActualsFromJson(Object? raw) {
  Object? decoded = raw;
  if (raw is String) {
    if (raw.trim().isEmpty) return const <int, int>{};
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return const <int, int>{};
    }
  }
  if (decoded is! Map) return const <int, int>{};
  final out = <int, int>{};
  final keyPattern = RegExp(r'^(\d{4})$');
  for (final e in decoded.entries) {
    final m = keyPattern.firstMatch('${e.key}'.trim());
    if (m == null) continue;
    final y = int.parse(m.group(1)!);
    if (y < 2000 || y > 2100) continue;
    final v = e.value;
    int? cents;
    if (v is int) cents = v;
    if (v is num) cents = v.round();
    if (cents == null || cents < 0 || cents > _maxCents) continue;
    out[y] = cents;
  }
  return out;
}

/// 月度差额（分）= 实际 − 估算。正数 = App 少算了，负数 = App 多算了。
int salaryReconcileDiffCents({
  required int actualCents,
  required int estimatedCents,
}) =>
    actualCents - estimatedCents;

/// 某月对账状态：没录实际收入返回 null；录了返回差额（分，0 = 已对上）。
int? salaryMonthReconcileDiff({
  required int? actualCents,
  required int estimatedCents,
}) {
  if (actualCents == null) return null;
  return salaryReconcileDiffCents(
      actualCents: actualCents, estimatedCents: estimatedCents);
}

/// 快捷处理 ①「记入本月奖金 / 绩效」：新覆盖值 = 当前生效奖金 + 差额。
///
/// 结果不得为负：小于 0 时返回 null（界面应提示改用补发 / 补扣）。
int? salaryBonusOverrideAfterDiff(
    SalaryConfig config, int year, int month, int diffCents) {
  final next = config.effectiveBonusCentsForMonth(year, month) + diffCents;
  return next < 0 ? null : next;
}

/// 快捷处理 ②「记入补发 / 补扣」：`monthAdjustments[YYYYMM] += 差额`；
/// 相加后为 0 时删除该键。返回新表，不改原表。
Map<int, int> salaryMonthAdjustmentsAfterDiff(
    SalaryConfig config, int year, int month, int diffCents) {
  final out = Map<int, int>.of(config.monthAdjustments);
  final k = year * 100 + month;
  final next = (out[k] ?? 0) + diffCents;
  if (next == 0) {
    out.remove(k);
  } else {
    out[k] = next;
  }
  return out;
}

/// 年度对账汇总（把 12 个月逐月差额与全年收入对比收成一张表）。
class SalaryAnnualReconcile {
  const SalaryAnnualReconcile({
    required this.year,
    required this.estimatedGrossCents,
    required this.monthsRecorded,
    required this.monthsMissing,
    required this.recordedActualCents,
    required this.recordedEstimateCents,
    required this.recordedDiffCents,
    required this.diffByMonth,
    required this.annualIncomeCents,
    required this.annualDiffCents,
    required this.allMatched,
  });

  final int year;

  /// 全年应发（12 个月估算相加，年视图汇总应发）。
  final int estimatedGrossCents;

  /// 已录实际收入的月份数（1..12 内）。
  final int monthsRecorded;

  /// 未录实际收入的月份数（12 − [monthsRecorded]）。
  final int monthsMissing;

  /// 已录月份实际收入合计（分）。
  final int recordedActualCents;

  /// 已录月份估算应发合计（分）。
  final int recordedEstimateCents;

  /// 已录月份差额合计 = 已录实际 − 已录估算（分）。
  final int recordedDiffCents;

  /// 逐月差额：键 `YYYYMM`，值 = 实际 − 估算，只含已录月份。
  final Map<int, int> diffByMonth;

  /// 个税 App 全年收入（分）；没填为 null。
  final int? annualIncomeCents;

  /// 全年收入差额 = 个税 App 全年收入 − 全年应发（分）；没填为 null。
  final int? annualDiffCents;

  /// 12 个月都录了实际收入且逐月差额都为 0。
  final bool allMatched;
}

/// 年度对账汇总。
///
/// [estimatedGrossByMonthCents]：键 `YYYYMM`、值 = 该月估算应发（分），缺的月份按 0；
/// [monthlyActuals]：月度实际收入全表（只取 [year] 的 1..12 月）；
/// [annualIncomeCents]：个税 App 全年收入（可空，通常来自 `salaryAnnualActuals[year]`）。
SalaryAnnualReconcile salaryAnnualReconcile({
  required int year,
  required Map<int, int> estimatedGrossByMonthCents,
  required SalaryMonthlyActuals monthlyActuals,
  int? annualIncomeCents,
}) {
  var estimatedTotal = 0;
  for (var m = 1; m <= 12; m++) {
    estimatedTotal += estimatedGrossByMonthCents[year * 100 + m] ?? 0;
  }
  var recorded = 0, actualTotal = 0, estimateRecorded = 0, diffTotal = 0;
  var allZero = true;
  final diffs = <int, int>{};
  for (var m = 1; m <= 12; m++) {
    final k = year * 100 + m;
    final actual = monthlyActuals[k];
    if (actual == null) continue;
    final estimate = estimatedGrossByMonthCents[k] ?? 0;
    final d = salaryReconcileDiffCents(
        actualCents: actual, estimatedCents: estimate);
    recorded++;
    actualTotal += actual;
    estimateRecorded += estimate;
    diffTotal += d;
    diffs[k] = d;
    if (d != 0) allZero = false;
  }
  return SalaryAnnualReconcile(
    year: year,
    estimatedGrossCents: estimatedTotal,
    monthsRecorded: recorded,
    monthsMissing: 12 - recorded,
    recordedActualCents: actualTotal,
    recordedEstimateCents: estimateRecorded,
    recordedDiffCents: diffTotal,
    diffByMonth: Map<int, int>.unmodifiable(diffs),
    annualIncomeCents: annualIncomeCents,
    annualDiffCents: annualIncomeCents == null
        ? null
        : annualIncomeCents - estimatedTotal,
    allMatched: recorded == 12 && allZero,
  );
}
