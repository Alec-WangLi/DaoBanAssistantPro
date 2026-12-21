// app/lib/domain/statutory_holiday.dart
//
// 「法定节假日当天」判定 —— 工资计算里 300% 那一档只认这几天，**不认整段放假**。
//
// 为什么单独立一份、不直接用 `holidayNameOf`：`HolidayTable` 存的是国务院的
// **放假安排**（整段放假区间 + 调休上班日），2026 年元旦 1/1–1/3 三天在它眼里
// 都是「元旦节」，但真正发三倍工资的只有 1/1 这一天。拿整段放假去按 300% 算，
// 会把 1/2、1/3 两天也算成三倍。开源项目 `labor-overtime-calculator` 也把
// 「statutory_holiday / holiday_rest_day / adjusted_workday」分成三类，理由相同。
//
// 规则来源：《全国年节及纪念日放假办法》（2024 年修订，2025-01-01 起施行）。
//   · 2025 起共 13 天：元旦 1 天；春节 4 天（除夕 + 正月初一、初二、初三）；
//     清明 1 天；劳动节 2 天（5/1、5/2）；端午 1 天；中秋 1 天；国庆 3 天。
//   · 2014–2024 共 11 天：春节 初一、初二、初三（不含除夕）；劳动节 1 天。
//   · 2008–2013 共 11 天：春节 除夕、初一、初二；劳动节 1 天。
//   · 2000–2007 共 10 天：五一 3 天、国庆 3 天、春节 初一至初三（当时清明 /
//     端午 / 中秋不是法定假日）。
//
// 农历日期从 `lunar_plus` 取（App 已依赖，春节 / 端午 / 中秋 / 清明都是它的
// 强项）；纯 Dart、不碰 Flutter，可直接单测。

import 'package:lunar_plus/lunar.dart';

import 'shift_rotation.dart';

/// 该日期是不是「法定节假日当天」（发 300% 的那些天）。
bool isStatutoryHoliday(DateTime date) => statutoryHolidayName(date) != null;

/// 法定节假日当天的名字（「春节」「国庆节」…）；不是法定当天返回 null。
///
/// 名字与 `HolidayTable` 的区间名一致（元旦节 / 春节 / 清明节 / 劳动节 / 端午节 /
/// 中秋节 / 国庆节），界面可直接拿来显示。
String? statutoryHolidayName(DateTime date) {
  final d = dateOnly(date);
  final y = d.year;
  if (y < 2000 || y > 2100) return null;
  final n = dayNumber(d);
  final days = _statutoryDaysOfYear(y);
  for (final e in days) {
    if (e.$1 == n) return e.$2;
  }
  return null;
}

/// 某一年全部法定节假日的 `dayNumber → 名字`（升序）。测试与导出用。
List<(int, String)> statutoryDaysOfYear(int year) =>
    _statutoryDaysOfYear(year);

final Map<int, List<(int, String)>> _yearCache = <int, List<(int, String)>>{};

List<(int, String)> _statutoryDaysOfYear(int year) {
  return _yearCache.putIfAbsent(year, () {
    final out = <(int, String)>[];
    void add(DateTime d, String name) => out.add((dayNumber(d), name));

    // 元旦：公历 1 月 1 日，所有年份一致。
    add(DateTime.utc(year, 1, 1), '元旦节');

    // 春节：从农历正月初一（`Lunar.fromYmd(year, 1, 1)` 的阳历日期）推。
    // 除夕 = 正月初一前一天（2025 起与 2008–2013 是法定；2014–2024 不是）。
    final cny = _solarDateOfLunar(year, 1, 1);
    final addEve = year >= 2025 || (year >= 2008 && year <= 2013);
    final lastDay = year >= 2025 ? 3 : (year >= 2008 ? (addEve ? 2 : 3) : 3);
    if (addEve) add(cny.subtract(const Duration(days: 1)), '春节');
    for (var i = 0; i <= lastDay - 1; i++) {
      // 2025 起：初一/初二/初三（i=1..3）共 3 天；其余年份同样 3 天。
      add(cny.add(Duration(days: i)), '春节');
    }

    if (year >= 2008) {
      // 清明：2008 起成为法定假日，按节气「清明」当日。
      final qingming = _qingmingDate(year);
      if (qingming != null) add(qingming, '清明节');
      // 端午、中秋：2008 起。
      add(_solarDateOfLunar(year, 5, 5), '端午节');
      add(_solarDateOfLunar(year, 8, 15), '中秋节');
      // 劳动节：2025 起 2 天（5/1、5/2），之前 1 天。
      add(DateTime.utc(year, 5, 1), '劳动节');
      if (year >= 2025) add(DateTime.utc(year, 5, 2), '劳动节');
    } else {
      // 2000–2007：五一 3 天。
      for (var d = 1; d <= 3; d++) {
        add(DateTime.utc(year, 5, d), '劳动节');
      }
    }
    // 国庆：10/1–10/3，所有年份一致。
    for (var d = 1; d <= 3; d++) {
      add(DateTime.utc(year, 10, d), '国庆节');
    }

    out.sort((a, b) => a.$1.compareTo(b.$1));
    return List<(int, String)>.unmodifiable(out);
  });
}

DateTime _solarDateOfLunar(int year, int month, int day) {
  final solar = Lunar.fromYmd(year, month, day).getSolar();
  return DateTime.utc(solar.getYear(), solar.getMonth(), solar.getDay());
}

DateTime? _qingmingDate(int year) {
  // 清明落在 4 月 4–6 日之间；扫 4 月 1–10 日按节气名找，避免写死日期表。
  for (var d = 1; d <= 10; d++) {
    final lunar = Solar.fromYmd(year, 4, d).getLunar();
    if (lunar.getJieQi() == '清明') return DateTime.utc(year, 4, d);
  }
  return null;
}
