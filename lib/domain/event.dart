import 'annual_date.dart';

enum EventKind {
  birthday('生日'),
  anniversary('纪念日'),
  other('其他');

  const EventKind(this.label);
  final String label;
}

enum Reminder {
  off(null, '关闭'),
  sameDay(0, '当天'),
  oneDay(1, '提前 1 天'),
  threeDays(3, '提前 3 天'),
  sevenDays(7, '提前 7 天');

  const Reminder(this.days, this.label);
  final int? days;
  final String label;
}

class Event {
  Event({
    this.id,
    required String name,
    required this.kind,
    required this.date,
    required this.reminder,
    this.toneId,
    this.reminderHour = 9,
    this.reminderMinute = 0,
  }) : name = name.trim() {
    if (this.name.isEmpty) throw ArgumentError('请填写名称');
    if (reminderHour < 0 ||
        reminderHour > 23 ||
        reminderMinute < 0 ||
        reminderMinute > 59) {
      throw ArgumentError('提醒时间无效');
    }
  }

  final int? id;
  final String name;
  final EventKind kind;
  final AnnualDate date;
  final Reminder reminder;
  final String? toneId;
  final int reminderHour;
  final int reminderMinute;

  String get reminderTimeLabel => clockLabel(reminderHour, reminderMinute);

  Map<String, Object?> toMap() => {
    'name': name,
    'kind': kind.name,
    'calendar': date.calendar.name,
    'year': date.year,
    'month': date.month,
    'day': date.day,
    'leapMonth': date.leapMonth,
    'reminder': reminder.name,
    'reminderHour': reminderHour,
    'reminderMinute': reminderMinute,
    if (toneId != null) 'tone': toneId,
  };

  factory Event.fromMap(int id, Map<String, Object?> row) => Event(
    id: id,
    name: row['name'] as String,
    kind: EventKind.values.byName(row['kind'] as String),
    date: AnnualDate(
      calendar: CalendarKind.values.byName(row['calendar'] as String),
      year: row['year'] as int?,
      month: row['month'] as int,
      day: row['day'] as int,
      leapMonth: row['leapMonth'] as bool,
    ),
    reminder: Reminder.values.byName(row['reminder'] as String),
    toneId: row['tone'] as String?,
    reminderHour: row['reminderHour'] as int? ?? 9,
    reminderMinute: row['reminderMinute'] as int? ?? 0,
  );
}

String clockLabel(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
