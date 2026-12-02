import 'package:flutter_test/flutter_test.dart';
import 'package:suisui_youyue/domain/annual_date.dart';

void main() {
  final dates = AnnualCalendar();
  AnnualDate solar(int month, int day, {int? year}) => AnnualDate(
    calendar: CalendarKind.solar,
    month: month,
    day: day,
    year: year,
  );
  AnnualDate lunar(int month, int day, {bool leap = false}) => AnnualDate(
    calendar: CalendarKind.lunar,
    month: month,
    day: day,
    leapMonth: leap,
  );

  test('公历按月日重复，倒数按日历日计算', () {
    final now = DateTime(2025, 5, 1, 23, 59);
    final next = dates.from(solar(5, 3, year: 1986), now).first;
    expect(next.date, DateTime.utc(2025, 5, 3));
    expect(next.countdown(now), '还有 2 天');
  });
  test('当天直到午夜都显示今天', () {
    final now = DateTime(2025, 12, 31, 23, 59);
    expect(dates.from(solar(12, 31), now).first.countdown(now), '今天');
  });
  test('公历跨年和未来的起始年份', () {
    expect(
      dates.from(solar(1, 1), DateTime(2025, 12, 31)).first.date,
      DateTime.utc(2026),
    );
    expect(
      dates.from(solar(1, 1, year: 2028), DateTime(2025)).first.date,
      DateTime.utc(2028),
    );
  });
  test('2月29日平年替代，闰年恢复，世纪年符合公历规则', () {
    final date = solar(2, 29);
    expect(dates.inYear(date, 2025).date, DateTime.utc(2025, 2, 28));
    expect(dates.inYear(date, 2100).adjustments, [
      DateAdjustment.commonFebruary,
    ]);
    expect(dates.inYear(date, 2028).date, DateTime.utc(2028, 2, 29));
    expect(dates.inYear(date, 2028).adjustments, isEmpty);
    expect(date.day, 29);
  });
  test('2023闰二月只取闰月，普通二月只取正月后的二月', () {
    final first = DateTime(2023, 2, 1);
    expect(
      dates.from(lunar(2, 1), first).first.date,
      DateTime.utc(2023, 2, 20),
    );
    final occurrences = dates
        .from(lunar(2, 1, leap: true), first)
        .take(2)
        .toList();
    expect(occurrences.map((x) => x.date), [
      DateTime.utc(2023, 3, 22),
      DateTime.utc(2024, 3, 10),
    ]);
    expect(occurrences.first.adjustments, isEmpty);
    expect(occurrences.last.adjustments, [DateAdjustment.missingLeapMonth]);
  });
  test('农历小月三十取廿九，保留原始闰月和三十', () {
    final date = lunar(2, 30, leap: true);
    expect(dates.inYear(date, 2023).date, DateTime.utc(2023, 4, 19));
    expect(dates.inYear(date, 2023).adjustments, [
      DateAdjustment.shortLunarMonth,
    ]);
    final both = dates.inYear(lunar(1, 30, leap: true), 2024);
    expect(both.date, DateTime.utc(2024, 3, 9));
    expect(both.adjustments, [
      DateAdjustment.missingLeapMonth,
      DateAdjustment.shortLunarMonth,
    ]);
    expect(date.label, '农历 闰二月三十');
  });
  test('元旦后春节前仍能找到上一农历年的腊月', () {
    final next = dates.from(lunar(12, 30), DateTime(2024, 1, 20)).first;
    expect(next.calendarYear, 2023);
    expect(next.date, DateTime.utc(2024, 2, 9));
  });
  test('拒绝不可能的原始月日', () {
    expect(() => solar(2, 30), throwsRangeError);
    expect(() => solar(4, 31), throwsRangeError);
    expect(() => lunar(13, 1), throwsRangeError);
    expect(() => lunar(1, 31), throwsRangeError);
  });
}
