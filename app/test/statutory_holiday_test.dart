// app/test/statutory_holiday_test.dart
//
// 法定节假日「当天」的判定：只认发 300% 的那些天，不认整段放假。
// 2025 起 13 天（春节除夕至初三、劳动节两天）；2024 及以前 11 天（春节初一至
// 初三、劳动节一天）；2008 起才有清明 / 端午 / 中秋。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/domain/statutory_holiday.dart';

DateTime _d(int y, int m, int day) => DateTime.utc(y, m, day);

Set<String> _namesOf(int year) => {
      for (final e in statutoryDaysOfYear(year))
        L10nDate.dateFromDay(e.$1),
    };

/// 把 dayNumber 还原成 `M/d` 文本，方便断言语义。
class L10nDate {
  static String dateFromDay(int n) {
    final d = DateTime.fromMillisecondsSinceEpoch(
        n * Duration.millisecondsPerDay,
        isUtc: true);
    return '${d.month}/${d.day}';
  }
}

void main() {
  test('2025 起：13 天，春节含除夕、劳动节 5/1–2', () {
    expect(_namesOf(2025), {
      '1/1',
      '1/28', '1/29', '1/30', '1/31',
      '4/4',
      '5/1', '5/2',
      '5/31',
      '10/1', '10/2', '10/3',
      '10/6',
    });
    expect(statutoryDaysOfYear(2025).where((e) => e.$2 == '春节').length, 4);
    expect(_namesOf(2026), {
      '1/1',
      '2/16', '2/17', '2/18', '2/19',
      '4/5',
      '5/1', '5/2',
      '6/19',
      '9/25',
      '10/1', '10/2', '10/3',
    });
    expect(statutoryDaysOfYear(2026), hasLength(13));
  });

  test('2024：11 天，除夕不算法定、劳动节只有 5/1', () {
    final days = statutoryDaysOfYear(2024);
    expect(days, hasLength(11));
    expect(isStatutoryHoliday(_d(2024, 2, 9)), isFalse, reason: '2024 除夕不算法定当天');
    expect(isStatutoryHoliday(_d(2024, 2, 10)), isTrue);
    expect(statutoryHolidayName(_d(2024, 2, 10)), '春节');
    expect(isStatutoryHoliday(_d(2024, 5, 1)), isTrue);
    expect(isStatutoryHoliday(_d(2024, 5, 2)), isFalse);
    expect(statutoryHolidayName(_d(2024, 4, 4)), '清明节');
    expect(statutoryHolidayName(_d(2024, 6, 10)), '端午节');
    expect(statutoryHolidayName(_d(2024, 9, 17)), '中秋节');
  });

  test('2008 起才有清明 / 端午 / 中秋；2008–2013 春节含除夕', () {
    expect(isStatutoryHoliday(_d(2007, 4, 5)), isFalse);
    expect(isStatutoryHoliday(_d(2007, 6, 19)), isFalse);
    expect(isStatutoryHoliday(_d(2007, 9, 25)), isFalse);
    expect(isStatutoryHoliday(_d(2007, 5, 1)), isTrue);
    expect(isStatutoryHoliday(_d(2007, 5, 3)), isTrue, reason: '2000–2007 五一 3 天');
    expect(isStatutoryHoliday(_d(2007, 5, 4)), isFalse);
    expect(statutoryDaysOfYear(2008), hasLength(11));
    // 2008 除夕 2/6、初一 2/7。
    expect(isStatutoryHoliday(_d(2008, 2, 6)), isTrue);
    expect(isStatutoryHoliday(_d(2008, 2, 9)), isFalse);
  });

  test('非节假日返回 null / false；普通周末不是法定当天', () {
    expect(statutoryHolidayName(_d(2026, 3, 7)), isNull); // 周六
    expect(isStatutoryHoliday(_d(2026, 12, 25)), isFalse);
    expect(statutoryHolidayName(_d(2026, 10, 1)), '国庆节');
    expect(statutoryHolidayName(_d(2026, 1, 1)), '元旦节');
    expect(statutoryHolidayName(_d(2026, 5, 1)), '劳动节');
    expect(statutoryHolidayName(_d(2026, 4, 5)), '清明节');
    expect(statutoryHolidayName(_d(2026, 6, 19)), '端午节');
    expect(statutoryHolidayName(_d(2026, 9, 25)), '中秋节');
  });

  test('入参带时分也按日期判定（dayNumber 口径）', () {
    expect(isStatutoryHoliday(DateTime(2026, 10, 1, 23, 59)), isTrue);
    expect(isStatutoryHoliday(DateTime.utc(2026, 10, 4)), isFalse);
  });
}
