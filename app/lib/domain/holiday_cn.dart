// app/lib/domain/holiday_cn.dart
//
// holiday-cn（NateScarlet/holiday-cn，MIT）的 `{year}.json` → 归一化逐日条目。
//
// 上游每天由 GitHub Actions 抓 gov.cn 公告自动更新，是「自家 holidays.json 缺年」
// 时的首选补位源（2026-12-15 调研拍板）。它的格式是逐日记录：
//   {"year": 2027, "papers": ["https://www.gov.cn/…"], "days": [
//      {"name": "元旦", "date": "2027-01-01", "isOffDay": true}, …]}
//
// 这一层只做**校验 + 归一化**，不联网、不拼区间；拼区间交给
// `holiday_table.dart` 的 `buildHolidayTableFromDays`。四条硬约束：
//   1. **空壳不算数据**：上游会给明年提前建 `days: []` 的占位文件（2027.json 在
//      2026-01-01 就存在但为空），必须抛错，绝不能拿它覆盖旧表。
//   2. **溯源校验**：`papers` 必须非空且都是 gov.cn 链接 —— 数据来自国务院通知。
//   3. **整份通过才认**：年份 / 日期 / 重复 / 乱序 / 名字任何一条不对就整份丢弃。
//   4. **名称按 App 口径归一化**：上游「元旦」→「元旦节」；2025 那种合并名
//      「国庆节、中秋节」→「中秋节·国庆节」（与内置表、界面文案一致）。
import 'dart:convert';

import 'holiday_table.dart';
import 'shift_rotation.dart';

/// 解析一份 holiday-cn 年文件，返回归一化后的逐日条目。
///
/// [expectedYear] 是请求的文件年份 —— 根节点 `year` 必须与它一致（镜像回错文件
/// 时当场拒掉）。日期允许落在 [expectedYear]-1 ~ [expectedYear]+1：上游按「国务院
/// 通知年份」编文件，历史上有 12 月属于上一自然年的条目（2019 文件含 2018-12）。
List<HolidayDayEntry> parseHolidayCn({
  required int expectedYear,
  required String body,
}) {
  if (expectedYear < 2000 || expectedYear > 2100) {
    throw FormatException('请求年份越界：$expectedYear');
  }
  final Object? root = jsonDecode(body);
  if (root is! Map) throw const FormatException('根节点不是对象');

  final year = root['year'];
  if (year is! int || year != expectedYear) {
    throw FormatException('年份不符：请求 $expectedYear，拿到 $year');
  }

  final papers = root['papers'];
  if (papers is! List || papers.isEmpty) {
    throw const FormatException('papers 缺失或为空（无法溯源到官方通知）');
  }
  for (final p in papers) {
    if (p is! String || !_isGovUrl(p)) {
      throw FormatException('papers 里有不是 gov.cn 的链接：$p');
    }
  }

  final days = root['days'];
  if (days is! List) throw const FormatException('days 不是数组');
  if (days.isEmpty) {
    throw const FormatException('空壳文件：days 为空（明年通知还没发布）');
  }

  final entries = <HolidayDayEntry>[];
  int? prevDay;
  for (final raw in days) {
    if (raw is! Map) throw const FormatException('days 里有一项不是对象');
    final rawName = raw['name'];
    if (rawName is! String) throw const FormatException('name 不是字符串');
    final name = normalizeHolidayCnName(rawName);
    if (name.isEmpty || name.length > 16) {
      throw FormatException('假期名不合法：$rawName');
    }
    final date = parseHolidayDate(raw['date']);
    if (date == null) {
      throw FormatException('日期格式不对或日历上不存在：${raw['date']}');
    }
    final isOff = raw['isOffDay'];
    if (isOff is! bool) {
      throw FormatException('isOffDay 不是布尔：$isOff');
    }
    final day = dayNumber(date);
    if (prevDay != null && day <= prevDay) {
      throw FormatException('日期重复或没有按升序排列：${raw['date']}');
    }
    prevDay = day;
    if (date.year < expectedYear - 1 || date.year > expectedYear + 1) {
      throw FormatException('日期离文件年份太远：${raw['date']}');
    }
    entries.add(HolidayDayEntry(name: name, date: date, isOffDay: isOff));
  }
  return entries;
}

/// App 口径的假期名（与内置表 / `holidays.json` 一致）。
String normalizeHolidayCnName(String raw) {
  final name = raw.trim();
  if (name == '元旦') return '元旦节';
  if (name.contains('国庆') && name.contains('中秋')) return '中秋节·国庆节';
  return name;
}

bool _isGovUrl(String s) {
  final host = Uri.tryParse(s)?.host.toLowerCase() ?? '';
  return host == 'gov.cn' || host.endsWith('.gov.cn');
}
