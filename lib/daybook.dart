import 'package:flutter/foundation.dart';

import 'data/event_store.dart';
import 'domain/annual_date.dart';
import 'domain/event.dart';
import 'notifications/reminders.dart';

typedef Upcoming = ({Event event, Occurrence occurrence});

enum NotificationState { ready, disabled, unavailable }

class Daybook extends ChangeNotifier {
  Daybook(this.store, NotificationGateway gateway, {DateTime Function()? clock})
    : clock = clock ?? DateTime.now {
    _scheduler = ReminderScheduler(gateway, store, calendar, this.clock);
  }

  final EventStore store;
  final AnnualCalendar calendar = AnnualCalendar();
  final DateTime Function() clock;
  late final ReminderScheduler _scheduler;
  Future<void> _queue = Future.value();
  List<Event> _events = [];
  List<Upcoming> upcoming = [];
  bool loaded = false;
  bool readFailed = false;
  NotificationState notifications = NotificationState.ready;
  bool get hasReminders => _events.any((e) => e.reminder != Reminder.off);

  Future<void> _serialize(Future<void> Function() work) {
    final result = _queue.then((_) => work());
    _queue = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  void _updateList() {
    final today = clock();
    upcoming =
        [
          for (final event in _events)
            (event: event, occurrence: calendar.from(event.date, today).first),
        ]..sort((a, b) {
          final date = a.occurrence.date.compareTo(b.occurrence.date);
          return date != 0 ? date : a.event.id!.compareTo(b.event.id!);
        });
    notifyListeners();
  }

  Future<void> _sync({bool request = false}) async {
    try {
      final ok = await _scheduler.sync(_events, requestPermission: request);
      notifications = ok ? NotificationState.ready : NotificationState.disabled;
    } catch (error, stack) {
      debugPrint('本地提醒排程失败：$error\n$stack');
      notifications = NotificationState.unavailable;
    }
    notifyListeners();
  }

  Future<void> refresh() => _serialize(() async {
    try {
      _events = await store.all();
    } catch (error, stack) {
      debugPrint('读取本机记录失败：$error\n$stack');
      readFailed = true;
      notifyListeners();
      return;
    }
    loaded = true;
    readFailed = false;
    _updateList();
    await _sync();
  });

  Future<void> save(Event event) => _serialize(() async {
    final previous = _events.where((e) => e.id == event.id).firstOrNull;
    final saved = await store.save(event);
    _events = [..._events.where((e) => e.id != saved.id), saved];
    _updateList();
    await _sync(
      request:
          event.reminder != Reminder.off &&
          (previous == null || previous.reminder == Reminder.off),
    );
  });

  Future<void> delete(int id) => _serialize(() async {
    await store.delete(id);
    _events = _events.where((e) => e.id != id).toList();
    _updateList();
    await _sync();
  });
}
