import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/annual_date.dart';
import '../domain/event.dart';

const reminderPrefix = 'suisui/1/';
const planningYears = 5;

String _recordRevision(Event event) => sha256
    .convert(utf8.encode(jsonEncode([event.id, event.toMap()])))
    .toString();

DateTime reminderDay(Occurrence occurrence, int daysAhead) {
  final date = occurrence.date;
  return DateTime.utc(date.year, date.month, date.day - daysAhead);
}

DateTime localReminderTime(
  Occurrence occurrence,
  int daysAhead, {
  int hour = 9,
  int minute = 0,
}) {
  final day = reminderDay(occurrence, daysAhead);
  return DateTime(day.year, day.month, day.day, hour, minute);
}

DateTime? nextReminderTime(
  Iterable<Occurrence> occurrences,
  int daysAhead,
  DateTime now, {
  int hour = 9,
  int minute = 0,
}) {
  final end = DateTime(now.year + planningYears, now.month, now.day);
  for (final occurrence in occurrences) {
    final time = localReminderTime(
      occurrence,
      daysAhead,
      hour: hour,
      minute: minute,
    );
    if (!civilDay(time).isBefore(civilDay(end))) break;
    if (time.isAfter(now)) return time;
  }
  return null;
}

class PlannedReminder {
  PlannedReminder(this.event, this.occurrence, this.fireAt, this._revision);

  final Event event;
  final Occurrence occurrence;
  final tz.TZDateTime fireAt;
  final String _revision;

  // A westward trip can put the same local clock time in the future again.
  // Identity excludes the device zone and the editable display name.
  late final String occurrenceKey = jsonEncode([
    event.id,
    occurrence.calendarYear,
    event.date.calendar.name,
    event.date.month,
    event.date.day,
    event.date.leapMonth,
    event.reminder.days,
    event.reminderHour,
    event.reminderMinute,
  ]);

  String get title => event.name;
  String get body =>
      '${event.kind.label} · ${solarLabel(occurrence.date)}（${event.reminder.label}）';

  // The native Android boot receiver also reads the deadline from this prefix.
  late final String payload =
      '$reminderPrefix${fireAt.millisecondsSinceEpoch}/'
      '$_revision/${occurrence.calendarYear}/${fireAt.location.name}';
}

List<PlannedReminder> planReminders({
  required Iterable<Event> events,
  required AnnualCalendar calendar,
  required tz.TZDateTime now,
  required int capacity,
  Set<String> elapsed = const {},
}) {
  final end = DateTime.utc(now.year + planningYears, now.month, now.day);
  final candidates = <PlannedReminder>[];
  for (final event in events) {
    final lead = event.reminder.days;
    if (lead == null) continue;
    final revision = _recordRevision(event);
    for (final occurrence in calendar.from(event.date, now)) {
      final day = reminderDay(occurrence, lead);
      if (!day.isBefore(end)) break;
      final fireAt = tz.TZDateTime(
        now.location,
        day.year,
        day.month,
        day.day,
        event.reminderHour,
        event.reminderMinute,
      );
      if (!fireAt.isAfter(now)) continue;
      final reminder = PlannedReminder(event, occurrence, fireAt, revision);
      if (!elapsed.contains(reminder.occurrenceKey)) candidates.add(reminder);
    }
  }
  candidates.sort((a, b) {
    final time = a.fireAt.compareTo(b.fireAt);
    return time != 0 ? time : a.event.id!.compareTo(b.event.id!);
  });
  return candidates.take(math.max(0, capacity)).toList();
}

typedef PendingReminder = ({int id, String? payload});

abstract interface class NotificationGateway {
  int get capacity;
  Future<bool> allowed({required bool request});
  Future<tz.Location> deviceZone();
  Future<List<PendingReminder>> pending();
  Future<void> cancel(int id);
  Future<void> schedule(int id, PlannedReminder reminder);
}

abstract interface class ReminderHistory {
  Future<Map<String, int>> readDeadlines();
  Future<void> writeDeadlines(Map<String, int> deadlines);
}

class ReminderScheduler {
  ReminderScheduler(this.gateway, this.history, this.calendar, this.clock);

  final NotificationGateway gateway;
  final ReminderHistory history;
  final AnnualCalendar calendar;
  final DateTime Function() clock;

  /// The controller serializes this with record writes and lifecycle refreshes.
  Future<bool> sync(
    List<Event> events, {
    bool requestPermission = false,
  }) async {
    final revisions = {
      for (final e in events)
        if (e.reminder != Reminder.off) _recordRevision(e),
    };
    final current = <PendingReminder>[];
    final occupied = <int>{};
    // Obsolete requests can be cancelled even when reading the zone or requesting
    // permission fails. Starting from durable records also repairs interrupted edits.
    for (final item in await gateway.pending()) {
      final payload = item.payload;
      if (payload == null || !payload.startsWith(reminderPrefix)) {
        occupied.add(item.id);
      } else if (revisions.contains(payload.split('/').elementAtOrNull(3))) {
        current.add(item);
      } else {
        await gateway.cancel(item.id);
      }
    }
    final allowed = await gateway.allowed(request: requestPermission);
    final old = await history.readDeadlines();
    final migrated = <String, int>{};
    for (final entry in old.entries) {
      var key = entry.key;
      try {
        final parts = jsonDecode(key);
        // Earlier releases stored an implicit 09:00 without clock fields.
        if (parts is List && parts.length == 7) {
          key = jsonEncode([...parts, 9, 0]);
        }
      } on FormatException {
        // Keep unknown history entries until the ordinary expiry cutoff.
      }
      migrated[key] = entry.value;
    }
    final zone = allowed && revisions.isNotEmpty
        ? await gateway.deviceZone()
        : tz.UTC;
    final now = tz.TZDateTime.from(clock(), zone);
    // Retain elapsed deadlines across all possible device time-zone jumps.
    final cutoff = now.subtract(const Duration(days: 3)).millisecondsSinceEpoch;
    final elapsed = Map.of(migrated)
      ..removeWhere(
        (_, time) => time < cutoff || time > now.millisecondsSinceEpoch,
      );
    final desired = allowed
        ? planReminders(
            events: events,
            calendar: calendar,
            now: now,
            capacity: gateway.capacity - occupied.length,
            elapsed: elapsed.keys.toSet(),
          )
        : <PlannedReminder>[];
    final missing = {for (final item in desired) item.payload: item};
    for (final item in current) {
      if (missing.remove(item.payload) == null) {
        await gateway.cancel(item.id);
      } else {
        occupied.add(item.id);
      }
    }

    final deadlines = {
      ...elapsed,
      for (final item in desired)
        item.occurrenceKey: item.fireAt.millisecondsSinceEpoch,
    };
    if (old.length != deadlines.length ||
        deadlines.entries.any((e) => old[e.key] != e.value)) {
      await history.writeDeadlines(deadlines);
    }
    var id = 1;
    for (final item in missing.values) {
      while (occupied.contains(id)) {
        id++;
      }
      if (item.fireAt.isAfter(clock())) await gateway.schedule(id++, item);
    }
    return allowed;
  }
}
