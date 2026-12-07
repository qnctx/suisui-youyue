import 'dart:math';

import 'package:flutter/foundation.dart';

import 'audio/tones.dart';
import 'data/event_store.dart';
import 'domain/annual_date.dart';
import 'domain/event.dart';
import 'notifications/reminders.dart';

typedef Upcoming = ({Event event, Occurrence occurrence});

enum NotificationState { ready, disabled, unavailable }

class Daybook extends ChangeNotifier {
  Daybook(
    this.store,
    NotificationGateway gateway, {
    DateTime Function()? clock,
    ToneAudio? audio,
  }) : clock = clock ?? DateTime.now,
       audio = audio ?? ToneAudio() {
    _scheduler = ReminderScheduler(gateway, store, calendar, this.clock);
  }

  final EventStore store;
  final AnnualCalendar calendar = AnnualCalendar();
  final DateTime Function() clock;
  final ToneAudio audio;
  late final ReminderScheduler _scheduler;
  Future<void> _queue = Future.value();
  List<Event> _events = [];
  List<Tone> _tones = [];
  List<Upcoming> upcoming = [];
  bool loaded = false;
  bool readFailed = false;
  NotificationState notifications = NotificationState.ready;
  bool get hasReminders => _events.any((e) => e.reminder != Reminder.off);
  List<Tone> get savedTones => List.unmodifiable(_tones);

  Tone toneFor(String? id) =>
      [...builtInTones, ..._tones].where((tone) => tone.id == id).firstOrNull ??
      systemTone;

  bool usesTone(String id) => _events.any((event) => event.toneId == id);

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
      _tones = await store.tones();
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

  Future<Tone> addTone(AudioSource source, ClipRange range, String name) async {
    final key = source.systemKey ?? _newToneKey();
    var tone = Tone('custom_$key', name.trim(), lengthMs: range.lengthMs);
    await _serialize(() async {
      final existing = _tones.where((entry) => entry.id == tone.id).firstOrNull;
      if (existing != null) {
        tone = existing;
        return;
      }
      await audio.save(source, range, tone.id);
      try {
        await store.saveTone(tone);
      } catch (_) {
        await audio.remove(tone.id);
        rethrow;
      }
      _tones = [..._tones, tone];
      notifyListeners();
    });
    return tone;
  }

  Future<void> deleteTone(String id) => _serialize(() async {
    if (usesTone(id)) throw StateError('有记录正在使用这首铃声。');
    await store.deleteTone(id);
    _tones = _tones.where((tone) => tone.id != id).toList();
    notifyListeners();
    await audio.remove(id);
  });
}

String _newToneKey() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}
