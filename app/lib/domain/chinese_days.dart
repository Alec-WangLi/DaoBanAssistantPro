// app/lib/domain/chinese_days.dart
//
// chinese-days（vsme/chinese-days，MIT，npm 包）的按年 JSON → 归一化逐日条目。
//
// 它是第二个独立上游（holiday-cn 也挂了时的兜底；npm 产物可走 npmmirror 国内镜像）。
// 格式是三个「日期 → "English,中文名,权重"」映射：
//   {"holidays": {"2027-01-01": "New Year's Day,元旦,1", …},
//    "workdays": {"2027-01-31": "Spring Festival,春节,4", …},
//    "inLieuDays": {…}}
// `holidays` 是放假日、`workdays` 是调休上班日；`inLieuDays` 是「后面要补班的
// 假日」，与本 App 的调休日不是一回事，**忽略**。
//
// 两个上游特有的注意点：
//   · **连续放假日按日期连续归并、不看名字** —— 2025-10-06 它标的是「中秋」，
//     夹在 10/1–10/5、10/7–10/8 的「国庆节」中间；按名字分组会把 8 天拆成三段。
//     归并后整段用合并名（含中秋 + 国庆 → `中秋节·国庆节`）。
//   · 键不保证有序（2027 文件里 9/15 排在 10/07 后面），这里统一排序。
// 校验同样从严：空 / 坏日期 / 坏值 / 同一天重复 / 离请求年份太远 / 文件里没有
// 请求年份的放假日（多半是镜像回错年）→ 整份抛 FormatException。
import 'dart:convert';

import 'holiday_table.dart';
import 'shift_rotation.dart';

/// 解析一份 chinese-days 年文件，返回归一化后的逐日条目（按日期升序）。
List<HolidayDayEntry> parseChineseDays({
  required int expectedYear,
  required String body,
}) {
  if (expectedYear < 2000 || expectedYear > 2100) {
    throw FormatException('请求年份越界：$expectedYear');
  }
  final Object? root = jsonDecode(body);
  if (root is! Map) throw const FormatException('根节点不是对象');

  final holidays = root['holidays'];
  if (holidays is! Map) throw const FormatException('holidays 缺失或不是对象');
  if (holidays.isEmpty) throw const FormatException('holidays 为空');
  final workdays = root['workdays'] ?? const <Object?, Object?>{};
  if (workdays is! Map) throw const FormatException('workdays 不是对象');

  final entries = <HolidayDayEntry>[];
  final seen = <int>{};
  var hasExpectedYearOff = false;

  void add(Object? key, Object? value, bool isOffDay) {
    if (key is! String) throw FormatException('日期键不是字符串：$key');
    final date = parseHolidayDate(key);
    if (date == null) {
      throw FormatException('日期格式不对或日历上不存在：$key');
    }
    if (date.year < expectedYear - 1 || date.year > expectedYear + 1) {
      throw FormatException('日期离文件年份太远：$key');
    }
    final name = _parseName(value);
    final day = dayNumber(date);
    if (!seen.add(day)) {
      throw FormatException('同一天重复出现（既放假又上班或重复键）：$key');
    }
    if (isOffDay && date.year == expectedYear) hasExpectedYearOff = true;
    entries.add(HolidayDayEntry(name: name, date: date, isOffDay: isOffDay));
  }

  for (final e in holidays.entries) {
    add(e.key, e.value, true);
  }
  for (final e in workdays.entries) {
    add(e.key, e.value, false);
  }
  if (!hasExpectedYearOff) {
    throw FormatException('文件里没有 $expectedYear 年的放假日（镜像回错年了？）');
  }

  entries.sort((a, b) => dayNumber(a.date).compareTo(dayNumber(b.date)));
  return _mergeContiguousOffDays(entries);
}

String _parseName(Object? value) {
  if (value is! String) throw FormatException('节假日值不是字符串：$value');
  final parts = value.split(',');
  if (parts.length < 2) {
    throw FormatException('节假日值不是「英文,中文,…」格式：$value');
  }
  final raw = parts[1].trim();
  final name = _normalizeName(raw);
  if (name.isEmpty || name.length > 16) {
    throw FormatException('假期名不合法：$raw');
  }
  return name;
}

String _normalizeName(String raw) {
  switch (raw) {
    case '元旦':
      return '元旦节';
    case '清明':
      return '清明节';
    case '端午':
      return '端午节';
    case '中秋':
      return '中秋节';
    case '国庆':
      return '国庆节';
    default:
      return raw;
  }
}

/// 把日期连续的放假日归成一块，整块换成合并后的名字。
List<HolidayDayEntry> _mergeContiguousOffDays(List<HolidayDayEntry> sorted) {
  final out = <HolidayDayEntry>[];
  var i = 0;
  while (i < sorted.length) {
    final first = sorted[i];
    if (!first.isOffDay) {
      out.add(first);
      i++;
      continue;
    }
    final run = <HolidayDayEntry>[first];
    var j = i + 1;
    while (j < sorted.length &&
        sorted[j].isOffDay &&
        dayNumber(sorted[j].date) == dayNumber(run.last.date) + 1) {
      run.add(sorted[j]);
      j++;
    }
    final name = _mergedSpanName(run.map((e) => e.name).toList());
    for (final e in run) {
      out.add(HolidayDayEntry(name: name, date: e.date, isOffDay: true));
    }
    i = j;
  }
  return out;
}

String _mergedSpanName(List<String> names) {
  final distinct = <String>[];
  for (final n in names) {
    if (!distinct.contains(n)) distinct.add(n);
  }
  if (distinct.length == 1) return distinct.first;
  if (distinct.contains('中秋节') && distinct.contains('国庆节')) {
    return '中秋节·国庆节';
  }
  return distinct.join('·');
}
