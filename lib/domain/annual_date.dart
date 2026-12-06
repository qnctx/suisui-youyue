import 'dart:math' as math;

import 'package:lunar/lunar.dart';

enum CalendarKind {
  solar('公历'),
  lunar('农历');

  const CalendarKind(this.label);
  final String label;
}

enum DateAdjustment {
  missingLeapMonth('当年没有对应闰月，使用普通同月。'),
  shortLunarMonth('该农历月只有廿九天，三十改为廿九。'),
  commonFebruary('当年是平年，2月29日改为2月28日。');

  const DateAdjustment(this.message);
  final String message;
}

const lunarMonths = [
  '正月',
  '二月',
  '三月',
  '四月',
  '五月',
  '六月',
  '七月',
  '八月',
  '九月',
  '十月',
  '冬月',
  '腊月',
];
const lunarDays = [
  '初一',
  '初二',
  '初三',
  '初四',
  '初五',
  '初六',
  '初七',
  '初八',
  '初九',
  '初十',
  '十一',
  '十二',
  '十三',
  '十四',
  '十五',
  '十六',
  '十七',
  '十八',
  '十九',
  '二十',
  '廿一',
  '廿二',
  '廿三',
  '廿四',
  '廿五',
  '廿六',
  '廿七',
  '廿八',
  '廿九',
  '三十',
];

/// A UTC midnight represents calendar coordinates only, never a delivery instant.
DateTime civilDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

String solarLabel(DateTime date) => '${date.year}年${date.month}月${date.day}日';

int maxOriginalDay(CalendarKind calendar, int month) =>
    calendar == CalendarKind.lunar ? 30 : DateTime.utc(2000, month + 1, 0).day;

class AnnualDate {
  AnnualDate({
    required this.calendar,
    required this.month,
    required this.day,
    this.year,
    this.leapMonth = false,
  }) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    RangeError.checkValueInInterval(
      day,
      1,
      maxOriginalDay(calendar, month),
      'day',
    );
    if (year != null) RangeError.checkValueInInterval(year!, 1, 9999, 'year');
    if (calendar == CalendarKind.solar && leapMonth) {
      throw ArgumentError('公历日期不能标记闰月');
    }
  }

  final CalendarKind calendar;
  final int month;
  final int day;
  final int? year;
  final bool leapMonth;

  String get label {
    final prefix = year == null ? '' : '$year年';
    final monthDay = calendar == CalendarKind.solar
        ? '$month月$day日'
        : '${leapMonth ? '闰' : ''}${lunarMonths[month - 1]}${lunarDays[day - 1]}';
    return '${calendar.label} $prefix$monthDay';
  }
}

class Occurrence {
  const Occurrence(this.calendarYear, this.date, this.adjustments);

  final int calendarYear;
  final DateTime date;
  final List<DateAdjustment> adjustments;

  int daysFrom(DateTime today) => date.difference(civilDay(today)).inDays;

  String countdown(DateTime today) {
    final days = daysFrom(today);
    return days == 0 ? '今天' : '还有 $days 天';
  }
}

class AnnualCalendar {
  final _lunarYears = <int, LunarYear>{};

  AnnualDate inCalendar(
    AnnualDate original,
    CalendarKind target,
    DateTime today,
  ) {
    if (original.calendar == target) return original;
    final year = original.year;
    final solar =
        (year == null ? from(original, today).first : inYear(original, year))
            .date;
    if (target == CalendarKind.solar) {
      return AnnualDate(
        calendar: target,
        month: solar.month,
        day: solar.day,
        year: year == null ? null : solar.year,
      );
    }
    final lunar = Solar.fromYmd(solar.year, solar.month, solar.day).getLunar();
    final signedMonth = lunar.getMonth();
    return AnnualDate(
      calendar: target,
      month: signedMonth.abs(),
      day: lunar.getDay(),
      leapMonth: signedMonth < 0,
      year: year == null ? null : lunar.getYear(),
    );
  }

  Occurrence inYear(AnnualDate original, int year) {
    if (original.calendar == CalendarKind.solar) {
      final lastDay = DateTime.utc(year, original.month + 1, 0).day;
      final day = math.min(original.day, lastDay);
      return Occurrence(year, DateTime.utc(year, original.month, day), [
        if (day != original.day) DateAdjustment.commonFebruary,
      ]);
    }

    final lunarYear = _lunarYears.putIfAbsent(
      year,
      () => LunarYear.fromYear(year),
    );
    final leap = original.leapMonth
        ? lunarYear.getMonth(-original.month)
        : null;
    final month = leap ?? lunarYear.getMonth(original.month)!;
    final day = math.min(original.day, month.getDayCount());
    final solar = Solar.fromJulianDay(month.getFirstJulianDay() + day - 1);
    return Occurrence(
      year,
      DateTime.utc(solar.getYear(), solar.getMonth(), solar.getDay()),
      [
        if (original.leapMonth && leap == null) DateAdjustment.missingLeapMonth,
        if (day != original.day) DateAdjustment.shortLunarMonth,
      ],
    );
  }

  Iterable<Occurrence> from(AnnualDate original, DateTime localDate) sync* {
    final today = civilDay(localDate);
    final currentYear = original.calendar == CalendarKind.solar
        ? today.year
        : Solar.fromYmd(
            today.year,
            today.month,
            today.day,
          ).getLunar().getYear();
    for (
      var year = math.max(currentYear, original.year ?? currentYear);
      ;
      year++
    ) {
      final occurrence = inYear(original, year);
      if (!occurrence.date.isBefore(today)) yield occurrence;
    }
  }
}
