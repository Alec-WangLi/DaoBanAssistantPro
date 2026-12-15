// app/test/holiday_cn_test.dart
//
// holiday-cn（NateScarlet/holiday-cn，MIT）逐日 JSON → 我们的 HolidayTable 适配器。
//
// 上游与项目的差异都在这里收口：
//   · 逐日记录 `{name,date,isOffDay}` 要并成区间 + 调休日；
//   · 名字写法不同（「元旦」vs「元旦节」、2025 的「国庆节、中秋节」）；
//   · 文件按「国务院通知年份」命名，含上一自然年的 12 月日期（2019 文件里有
//     2018-12-29~31），要按自然年拆开；
//   · 明年文件会先以 `days: []` 的空壳出现，空壳绝不能当数据；
//   · `papers` 必须指向 gov.cn，作为「数据来自官方通知」的溯源校验。
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/domain/holiday_cn.dart';
import 'package:shiftassistantpro/domain/holiday_table.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';

/// 真实的 2027 年文件（2026-11-05 国务院通知；2026-12-15 从上游拉取，压缩了空白）。
const String _cn2027 =
    r'{"$schema":"https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/schema.json","$id":"https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/2027.json","year":2027,"papers":["https://www.gov.cn/zhengce/zhengceku/202611/content_7085102.htm"],"days":[{"name":"元旦","date":"2027-01-01","isOffDay":true},{"name":"元旦","date":"2027-01-02","isOffDay":true},{"name":"元旦","date":"2027-01-03","isOffDay":true},{"name":"春节","date":"2027-01-31","isOffDay":false},{"name":"春节","date":"2027-02-05","isOffDay":true},{"name":"春节","date":"2027-02-06","isOffDay":true},{"name":"春节","date":"2027-02-07","isOffDay":true},{"name":"春节","date":"2027-02-08","isOffDay":true},{"name":"春节","date":"2027-02-09","isOffDay":true},{"name":"春节","date":"2027-02-10","isOffDay":true},{"name":"春节","date":"2027-02-11","isOffDay":true},{"name":"春节","date":"2027-02-12","isOffDay":true},{"name":"春节","date":"2027-02-13","isOffDay":true},{"name":"春节","date":"2027-02-14","isOffDay":false},{"name":"清明节","date":"2027-04-03","isOffDay":true},{"name":"清明节","date":"2027-04-04","isOffDay":true},{"name":"清明节","date":"2027-04-05","isOffDay":true},{"name":"劳动节","date":"2027-05-01","isOffDay":true},{"name":"劳动节","date":"2027-05-02","isOffDay":true},{"name":"劳动节","date":"2027-05-03","isOffDay":true},{"name":"劳动节","date":"2027-05-04","isOffDay":true},{"name":"劳动节","date":"2027-05-05","isOffDay":true},{"name":"劳动节","date":"2027-05-08","isOffDay":false},{"name":"端午节","date":"2027-06-09","isOffDay":true},{"name":"中秋节","date":"2027-09-15","isOffDay":true},{"name":"国庆节","date":"2027-09-26","isOffDay":false},{"name":"国庆节","date":"2027-10-01","isOffDay":true},{"name":"国庆节","date":"2027-10-02","isOffDay":true},{"name":"国庆节","date":"2027-10-03","isOffDay":true},{"name":"国庆节","date":"2027-10-04","isOffDay":true},{"name":"国庆节","date":"2027-10-05","isOffDay":true},{"name":"国庆节","date":"2027-10-06","isOffDay":true},{"name":"国庆节","date":"2027-10-07","isOffDay":true},{"name":"国庆节","date":"2027-10-09","isOffDay":false}]}';

/// 2025 年国庆中秋合并段（上游把 8 天都叫「国庆节、中秋节」）。
const String _cn2025Tail =
    '{"year":2025,"papers":["https://www.gov.cn/zhengce/zhengceku/202411/content_6986383.htm"],"days":[{"name":"国庆节、中秋节","date":"2025-10-01","isOffDay":true},{"name":"国庆节、中秋节","date":"2025-10-02","isOffDay":true},{"name":"国庆节、中秋节","date":"2025-10-03","isOffDay":true},{"name":"国庆节、中秋节","date":"2025-10-04","isOffDay":true},{"name":"国庆节、中秋节","date":"2025-10-05","isOffDay":true},{"name":"国庆节、中秋节","date":"2025-10-06","isOffDay":true},{"name":"国庆节、中秋节","date":"2025-10-07","isOffDay":true},{"name":"国庆节、中秋节","date":"2025-10-08","isOffDay":true},{"name":"国庆节、中秋节","date":"2025-10-11","isOffDay":false}]}';

/// 2019 年文件的开头：含上一自然年（2018-12）的元旦调休与放假。
const String _cn2019Head =
    '{"year":2019,"papers":["http://www.gov.cn/zhengce/zhengceku/2018-12/06/content_5346276.htm"],"days":[{"name":"元旦","date":"2018-12-29","isOffDay":false},{"name":"元旦","date":"2018-12-30","isOffDay":true},{"name":"元旦","date":"2018-12-31","isOffDay":true},{"name":"元旦","date":"2019-01-01","isOffDay":true},{"name":"春节","date":"2019-02-02","isOffDay":false},{"name":"春节","date":"2019-02-03","isOffDay":false},{"name":"春节","date":"2019-02-04","isOffDay":true},{"name":"春节","date":"2019-02-05","isOffDay":true}]}';

const String _paper =
    'https://www.gov.cn/zhengce/zhengceku/202611/content_7085102.htm';

String _doc({
  Object? year = 2027,
  Object? papers = const <String>[_paper],
  Object? days,
}) =>
    jsonEncode({
      'year': year,
      'papers': papers,
      'days': days ??
          [
            {'name': '元旦', 'date': '2027-01-01', 'isOffDay': true},
          ],
    });

HolidayTable _table(String body, {int expectedYear = 2027}) =>
    buildHolidayTableFromDays(
        parseHolidayCn(expectedYear: expectedYear, body: body));

void _expectRejected(String body, {int expectedYear = 2027}) {
  expect(() => _table(body, expectedYear: expectedYear),
      throwsA(isA<FormatException>()));
}

void main() {
  test('真实的 2027 年文件：逐日与内置表完全一致（名称归一化后）', () {
    final t = _table(_cn2027);
    expect(t.years, {2027});
    expect(t.latestYear, 2027);
    for (var i = 0; i < 365; i++) {
      final d = DateTime.utc(2027, 1, 1).add(Duration(days: i));
      final day = dayNumber(d);
      expect(t.holidayNameOf(day), builtinHolidayTable.holidayNameOf(day),
          reason: '$d 的假期名对不上');
      expect(t.isMakeup(day), builtinHolidayTable.isMakeup(day),
          reason: '$d 的调休标记对不上');
    }
    expect(t.holidayNameOf(dayNumber(DateTime(2027, 1, 1))), '元旦节');
    expect(t.holidayNameOf(dayNumber(DateTime(2027, 2, 5))), '春节');
  });

  test('2025 合并名「国庆节、中秋节」→「中秋节·国庆节」，8 天并成一段', () {
    final t = _table(_cn2025Tail, expectedYear: 2025);
    expect(t.years, {2025});
    expect(t.holidayNameOf(dayNumber(DateTime(2025, 10, 1))), '中秋节·国庆节');
    expect(t.holidayNameOf(dayNumber(DateTime(2025, 10, 6))), '中秋节·国庆节');
    expect(t.holidayNameOf(dayNumber(DateTime(2025, 10, 8))), '中秋节·国庆节');
    expect(t.isMakeup(dayNumber(DateTime(2025, 10, 11))), isTrue);
  });

  test('跨年日期按自然年拆段：2019 文件里的 2018-12 条目归 2018', () {
    final t = _table(_cn2019Head, expectedYear: 2019);
    expect(t.years, containsAll(<int>[2018, 2019]));
    expect(t.holidayNameOf(dayNumber(DateTime(2018, 12, 30))), '元旦节');
    expect(t.holidayNameOf(dayNumber(DateTime(2018, 12, 31))), '元旦节');
    expect(t.isMakeup(dayNumber(DateTime(2018, 12, 29))), isTrue);
    expect(t.isMakeup(dayNumber(DateTime(2018, 12, 30))), isFalse);
    expect(t.holidayNameOf(dayNumber(DateTime(2019, 1, 1))), '元旦节');
    expect(t.isMakeup(dayNumber(DateTime(2019, 2, 2))), isTrue);
    expect(t.holidayNameOf(dayNumber(DateTime(2019, 2, 4))), '春节');
    // 2018 只含 12 月的两天，被并成一段而不是两天各自成段。
    final back = HolidayTable.parse(t.toSchemaJson());
    expect(back.holidayNameOf(dayNumber(DateTime(2018, 12, 30))), '元旦节');
  });

  group('拒绝（整份丢弃，交给下一条通道）', () {
    test('空壳 days: []（明年文件先建好但还没数据）', () {
      _expectRejected(_doc(days: <Object?>[]));
    });

    test('年份与请求的文件名不符', () {
      _expectRejected(_doc(year: 2026));
    });

    test('年份越界', () {
      _expectRejected(_doc(year: 1999), expectedYear: 1999);
    });

    test('日期格式不对 / 日历上不存在', () {
      _expectRejected(_doc(days: [
        {'name': '元旦', 'date': '2027-1-1', 'isOffDay': true},
      ]));
      _expectRejected(_doc(days: [
        {'name': '春节', 'date': '2027-02-30', 'isOffDay': true},
      ]));
    });

    test('日期重复或乱序', () {
      _expectRejected(_doc(days: [
        {'name': '元旦', 'date': '2027-01-01', 'isOffDay': true},
        {'name': '元旦', 'date': '2027-01-01', 'isOffDay': true},
      ]));
      _expectRejected(_doc(days: [
        {'name': '元旦', 'date': '2027-01-02', 'isOffDay': true},
        {'name': '元旦', 'date': '2027-01-01', 'isOffDay': true},
      ]));
    });

    test('名字为空或过长', () {
      _expectRejected(_doc(days: [
        {'name': '', 'date': '2027-01-01', 'isOffDay': true},
      ]));
      _expectRejected(_doc(days: [
        {'name': '一二三四五六七八九十十一十二十三十四', 'date': '2027-01-01', 'isOffDay': true},
      ]));
    });

    test('isOffDay 不是布尔', () {
      _expectRejected(_doc(days: [
        {'name': '元旦', 'date': '2027-01-01', 'isOffDay': 'true'},
      ]));
    });

    test('papers 缺失、为空或不是 gov.cn 的链接（溯源校验）', () {
      _expectRejected(_doc(papers: <String>[]));
      _expectRejected(_doc(papers: ['https://example.com/notice']));
      _expectRejected(_doc(papers: 'https://www.gov.cn/x'));
    });

    test('日期离请求年份太远（超过 ±1 年）', () {
      _expectRejected(_doc(days: [
        {'name': '元旦', 'date': '2025-01-01', 'isOffDay': true},
      ]));
    });

    test('days 缺失 / 不是数组 / 根不是对象', () {
      _expectRejected(jsonEncode({'year': 2027, 'papers': [_paper]}));
      _expectRejected(_doc(days: {'name': '元旦'}));
      _expectRejected('[]');
      _expectRejected('{oops');
    });

    test('同一段连续放假超过 31 天（复用 HolidayTable.parse 的上限）', () {
      final days = <Map<String, Object?>>[
        for (var i = 0; i < 32; i++)
          {
            'name': '国庆节',
            'date': DateTime.utc(2027, 10, 1)
                .add(Duration(days: i))
                .toIso8601String()
                .substring(0, 10),
            'isOffDay': true,
          },
      ];
      // 这一段跨到 11 月 1 日，日期仍在 2027 年内；应被「区间过长」挡下。
      _expectRejected(_doc(days: days));
    });
  });
}
