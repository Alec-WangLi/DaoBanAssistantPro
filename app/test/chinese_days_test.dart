// app/test/chinese_days_test.dart
//
// chinese-days（vsme/chinese-days，MIT，npm 包）按年 JSON → HolidayTable 适配器。
//
// 它的格式是三个以日期为键的映射：`holidays`（放假）、`workdays`（调休上班）、
// `inLieuDays`（后面要补班的假日，App 不需要）。值的写法是
// `"English,中文名,权重"`。与 holiday-cn 的两处差异：
//   · 连续放假日按**日期连续**归并（不看名字）—— 2025-10-06 它标的是「中秋」，
//     夹在 10/1–10/5、10/7–10/8 的「国庆节」中间，按名字分组会把 8 天拆成三段；
//   · 1970 年以来的键不保证按日期排好（2027 文件里 9/15 排在 10/07 后面）。
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/domain/chinese_days.dart';
import 'package:shiftassistantpro/domain/holiday_table.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';

/// 真实的 2027 年文件（2026-12-15 从 npm CDN 拉取，压缩了空白）。
const String _cd2027 = '''
{"holidays":{"2027-01-01":"New Year's Day,元旦,1","2027-01-02":"New Year's Day,元旦,1","2027-01-03":"New Year's Day,元旦,1","2027-02-05":"Spring Festival,春节,4","2027-02-06":"Spring Festival,春节,4","2027-02-07":"Spring Festival,春节,4","2027-02-08":"Spring Festival,春节,4","2027-02-09":"Spring Festival,春节,4","2027-02-10":"Spring Festival,春节,4","2027-02-11":"Spring Festival,春节,4","2027-02-12":"Spring Festival,春节,4","2027-02-13":"Spring Festival,春节,4","2027-04-03":"Tomb-sweeping Day,清明,1","2027-04-04":"Tomb-sweeping Day,清明,1","2027-04-05":"Tomb-sweeping Day,清明,1","2027-05-01":"Labour Day,劳动节,2","2027-05-02":"Labour Day,劳动节,2","2027-05-03":"Labour Day,劳动节,2","2027-05-04":"Labour Day,劳动节,2","2027-05-05":"Labour Day,劳动节,2","2027-06-09":"Dragon Boat Festival,端午,1","2027-10-01":"National Day,国庆节,3","2027-10-02":"National Day,国庆节,3","2027-10-03":"National Day,国庆节,3","2027-10-04":"National Day,国庆节,3","2027-10-05":"National Day,国庆节,3","2027-10-06":"National Day,国庆节,3","2027-10-07":"National Day,国庆节,3","2027-09-15":"Mid-autumn Festival,中秋,1"},"workdays":{"2027-01-31":"Spring Festival,春节,4","2027-02-14":"Spring Festival,春节,4","2027-05-08":"Labour Day,劳动节,2","2027-09-26":"National Day,国庆节,3","2027-10-09":"National Day,国庆节,3"},"inLieuDays":{"2027-02-11":"Spring Festival,春节,4","2027-02-12":"Spring Festival,春节,4","2027-05-05":"Labour Day,劳动节,2","2027-10-06":"National Day,国庆节,3","2027-10-07":"National Day,国庆节,3"}}
''';

/// 2025 年国庆中秋那一截：10-06 被标成「中秋」夹在国庆中间。
const String _cd2025Tail = '''
{"holidays":{"2025-10-01":"National Day,国庆节,3","2025-10-02":"National Day,国庆节,3","2025-10-03":"National Day,国庆节,3","2025-10-04":"National Day,国庆节,3","2025-10-05":"National Day,国庆节,3","2025-10-06":"Mid-autumn Festival,中秋,1","2025-10-07":"National Day,国庆节,3","2025-10-08":"National Day,国庆节,3"},"workdays":{"2025-10-11":"National Day,国庆节,3"},"inLieuDays":{}}
''';

HolidayTable _table(String body, {int expectedYear = 2027}) =>
    buildHolidayTableFromDays(
        parseChineseDays(expectedYear: expectedYear, body: body));

void _expectRejected(String body, {int expectedYear = 2027}) {
  expect(() => _table(body, expectedYear: expectedYear),
      throwsA(isA<FormatException>()));
}

void main() {
  test('真实的 2027 年文件：逐日与内置表完全一致（名称归一化后）', () {
    final t = _table(_cd2027);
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
    // inLieuDays 是「后面要补班的假日」，不是调休上班日，不能进 makeupDays。
    expect(t.isMakeup(dayNumber(DateTime(2027, 2, 11))), isFalse);
    expect(t.holidayNameOf(dayNumber(DateTime(2027, 2, 11))), '春节');
  });

  test('2025 国庆中秋：按日期连续归并成一段，中段「中秋」不把段拆开', () {
    final t = _table(_cd2025Tail, expectedYear: 2025);
    expect(t.years, {2025});
    expect(t.holidayNameOf(dayNumber(DateTime(2025, 10, 1))), '中秋节·国庆节');
    expect(t.holidayNameOf(dayNumber(DateTime(2025, 10, 6))), '中秋节·国庆节');
    expect(t.holidayNameOf(dayNumber(DateTime(2025, 10, 8))), '中秋节·国庆节');
    expect(t.isMakeup(dayNumber(DateTime(2025, 10, 11))), isTrue);
  });

  group('拒绝（整份丢弃，交给下一条通道）', () {
    test('holidays 缺失 / 为空 / 不是对象', () {
      _expectRejected(jsonEncode({'workdays': {}}));
      _expectRejected(jsonEncode({'holidays': {}, 'workdays': {}}));
      _expectRejected(jsonEncode({'holidays': [], 'workdays': {}}));
      _expectRejected('{oops');
    });

    test('日期键格式不对或日历上不存在', () {
      _expectRejected(jsonEncode({
        'holidays': {'2027-1-1': 'New Year\'s Day,元旦,1'},
      }));
      _expectRejected(jsonEncode({
        'holidays': {'2027-02-30': 'Spring Festival,春节,4'},
      }));
    });

    test('值不是「英文,中文,权重」三段 / 中文名为空或过长', () {
      _expectRejected(jsonEncode({
        'holidays': {'2027-01-01': '元旦'},
      }));
      _expectRejected(jsonEncode({
        'holidays': {'2027-01-01': 'New Year\'s Day,,1'},
      }));
      _expectRejected(jsonEncode({
        'holidays': {'2027-01-01': 'X,一二三四五六七八九十十一十二十三十四,1'},
      }));
    });

    test('同一天既是放假日又在 workdays 里', () {
      _expectRejected(jsonEncode({
        'holidays': {'2027-01-01': 'New Year\'s Day,元旦,1'},
        'workdays': {'2027-01-01': 'New Year\'s Day,元旦,1'},
      }));
    });

    test('workdays 不是对象', () {
      _expectRejected(jsonEncode({
        'holidays': {'2027-01-01': 'New Year\'s Day,元旦,1'},
        'workdays': [],
      }));
    });

    test('日期离请求年份太远 / 文件里没有请求年份的放假日', () {
      _expectRejected(jsonEncode({
        'holidays': {'2025-01-01': 'New Year\'s Day,元旦,1'},
      }), expectedYear: 2027);
      // 2028 在 ±1 年内，但整份文件没有 2027 的放假日 —— 多半是镜像回错了年。
      _expectRejected(jsonEncode({
        'holidays': {'2028-01-01': 'New Year\'s Day,元旦,1'},
      }), expectedYear: 2027);
    });
  });
}
