// app/lib/domain/salary_config_codec.dart
//
// `salary_config.dart` 的 part：按月补发 / 奖金覆盖 / 年终奖的 JSON 编解码、月份区间 helper 与 `parseSalaryConfig`。
// 拆 part 是 E14 的要求（`salary_config.dart` 原本已 800 行）；Dart 的类成员不能跨
// part，所以 `toJson/fromJson/==/hashCode/toString` 留在类体里，这里只放顶层 helper。

part of 'salary_config.dart';

/// 日薪加班基数口径（2026-12-30）：旧 JSON 缺键 / 脏值回落「按日薪」。
DailyOvertimeBaseMode dailyOvertimeBaseModeFrom(Object? raw) =>
    DailyOvertimeBaseMode.fromName(raw is String ? raw : null);

/// 按月补发 / 补扣 → 规范 JSON 字符串（键 `yyyy-MM` 升序，值 = 分）。
///
/// 入参的键是 `年 × 100 + 月`；越界或 0 值直接丢掉。不合法输入返回 `{}`。
String monthAdjustmentsToJson(Map<int, int> adjustments) {
  final keys = <int>[
    for (final e in adjustments.entries)
      if (e.value != 0 && e.key >= 200001 && e.key <= 210012) e.key,
  ]..sort();
  final out = <String, int>{};
  for (final k in keys) {
    final y = k ~/ 100, m = k % 100;
    if (m < 1 || m > 12) continue;
    out['${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}'] =
        adjustments[k]!;
  }
  return jsonEncode(out);
}

/// 容错解析按月补发 / 补扣：接受 prefs 里的 JSON 字符串（也接受已经解好的 Map）。
/// 坏键 / 坏值逐条丢弃；金额绝对值上限 99,999,999 元。
Map<int, int> monthAdjustmentsFromJson(Object? raw) {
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
  final keyPattern = RegExp(r'^(\d{4})-(\d{2})$');
  for (final e in decoded.entries) {
    final m = keyPattern.firstMatch('${e.key}'.trim());
    if (m == null) continue;
    final y = int.parse(m.group(1)!), mo = int.parse(m.group(2)!);
    if (y < 2000 || y > 2100 || mo < 1 || mo > 12) continue;
    final v = e.value;
    var cents = 0;
    var valid = false;
    if (v is num && v.isFinite) {
      cents = v.round();
      valid = true;
    }
    if (!valid || cents == 0) continue;
    if (cents.abs() > 9999999999) continue;
    out[y * 100 + mo] = cents;
  }
  return out;
}

/// 按月奖金覆盖 / 年终奖 → 规范 JSON 字符串（键 `yyyy-MM` 升序，值 = 分）。
///
/// 月度奖金覆盖保留 0（0 表示该月没有奖金，是有效覆盖）；年终奖丢 0。
/// 负数与越界逐条丢弃。
String _monthCentMapToJson(Map<int, int> map, {required bool keepZero}) {
  final keys = <int>[
    for (final e in map.entries)
      if ((keepZero || e.value != 0) &&
          e.value >= 0 &&
          e.value <= 9999999999 &&
          e.key >= 200001 &&
          e.key <= 210012)
        e.key,
  ]..sort();
  final out = <String, int>{};
  for (final k in keys) {
    final y = k ~/ 100, m = k % 100;
    if (m < 1 || m > 12) continue;
    out['${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}'] =
        map[k]!;
  }
  return jsonEncode(out);
}

/// 容错解析按月奖金覆盖 / 年终奖：接受 JSON 字符串或已解好的 Map，
/// 坏键 / 负值 / 超过上限的值逐条丢弃。年终奖丢 0，月度奖金覆盖保留 0。
Map<int, int> _monthCentMapFromJson(Object? raw, {required bool keepZero}) {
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
  final keyPattern = RegExp(r'^(\d{4})-(\d{2})$');
  for (final e in decoded.entries) {
    final m = keyPattern.firstMatch('${e.key}'.trim());
    if (m == null) continue;
    final y = int.parse(m.group(1)!), mo = int.parse(m.group(2)!);
    if (y < 2000 || y > 2100 || mo < 1 || mo > 12) continue;
    final v = e.value;
    var cents = 0;
    var valid = false;
    if (v is num && v.isFinite) {
      cents = v.round();
      valid = true;
    }
    if (!valid || cents < 0) continue;
    if (cents == 0 && !keepZero) continue;
    if (cents > 9999999999) continue;
    out[y * 100 + mo] = cents;
  }
  return out;
}

/// 按月月度奖金覆盖 → 规范 JSON 字符串。
String monthlyBonusOverridesToJson(Map<int, int> overrides) =>
    _monthCentMapToJson(overrides, keepZero: true);

/// 容错解析按月月度奖金覆盖（坏键 / 负值丢弃，0 保留）。
Map<int, int> monthlyBonusOverridesFromJson(Object? raw) =>
    _monthCentMapFromJson(raw, keepZero: true);

/// 年终奖 → 规范 JSON 字符串（0 不入表）。
String yearEndBonusesToJson(Map<int, int> bonuses) =>
    _monthCentMapToJson(bonuses, keepZero: false);

/// 容错解析年终奖（坏键 / 负值 / 0 丢弃）。
Map<int, int> yearEndBonusesFromJson(Object? raw) =>
    _monthCentMapFromJson(raw, keepZero: false);

/// 闭区间 [fromDay]..[toDay]（`dayNumber`）命中的月份，YYYYMM 升序。
List<int> salaryMonthsInRange(int fromDay, int toDay) {
  if (toDay < fromDay) return const <int>[];
  final start = DateTime.fromMillisecondsSinceEpoch(
      fromDay * Duration.millisecondsPerDay,
      isUtc: true);
  final end = DateTime.fromMillisecondsSinceEpoch(
      toDay * Duration.millisecondsPerDay,
      isUtc: true);
  final out = <int>[];
  var y = start.year, m = start.month;
  final last = end.year * 100 + end.month;
  while (y * 100 + m <= last) {
    out.add(y * 100 + m);
    m++;
    if (m > 12) {
      m = 1;
      y++;
    }
  }
  return out;
}

/// 区间内生效的月度奖金（分）与是否用了按月覆盖。
///
/// 与 `salary_tax.dart` 的 `monthAdjustmentInRange` 同一套「月份与区间有重叠
/// 即命中」口径：单月区间取该月生效奖金（覆盖优先，否则默认 `bonusCents`）；
/// 跨月区间按命中月份逐月相加。任一命中月份有覆盖时 [overridden] 为 true。
({int cents, bool overridden}) effectiveBonusInRange(
    SalaryConfig config, int fromDay, int toDay) {
  final months = salaryMonthsInRange(fromDay, toDay);
  if (months.isEmpty) {
    return (cents: config.bonusCents, overridden: false);
  }
  var total = 0;
  var overridden = false;
  for (final k in months) {
    final o = config.monthlyBonusOverrides[k];
    if (o != null) {
      total += o;
      overridden = true;
    } else {
      total += config.bonusCents;
    }
  }
  return (cents: total, overridden: overridden);
}

/// 区间内生效的年终奖合计（分）：命中月份逐月相加。
int yearEndBonusInRange(SalaryConfig config, int fromDay, int toDay) {
  var total = 0;
  for (final k in salaryMonthsInRange(fromDay, toDay)) {
    total += config.yearEndBonuses[k] ?? 0;
  }
  return total;
}

/// 把 prefs 里的 JSON 原文解析成配置；空串 / 脏数据回退默认配置。
SalaryConfig parseSalaryConfig(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const SalaryConfig();
  try {
    return SalaryConfig.fromJson(jsonDecode(raw));
  } catch (_) {
    return const SalaryConfig();
  }
}
