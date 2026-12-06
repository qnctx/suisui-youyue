import 'package:sembast/sembast_memory.dart';
import 'package:suisui_youyue/audio/tones.dart';
import 'package:suisui_youyue/data/event_store.dart';
import 'package:suisui_youyue/daybook.dart';
import 'package:suisui_youyue/notifications/reminders.dart';
import 'package:timezone/timezone.dart' as tz;

class TestNotifications implements NotificationGateway {
  TestNotifications({this.capacity = 64});
  @override
  final int capacity;
  bool granted = true;
  bool failNextSchedule = false;
  bool zoneUnavailable = false;
  var permissionsRequested = 0;
  var scheduled = 0;
  final cancelled = <int>[];
  final requests = <int, String?>{};
  final details = <int, PlannedReminder>{};
  tz.Location zone = tz.UTC;

  @override
  Future<bool> allowed({required bool request}) async {
    if (request) permissionsRequested++;
    return granted;
  }

  @override
  Future<tz.Location> deviceZone() async {
    if (zoneUnavailable) throw StateError('test timezone failure');
    return zone;
  }

  @override
  Future<List<PendingReminder>> pending() async => [
    for (final e in requests.entries) (id: e.key, payload: e.value),
  ];

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    requests.remove(id);
    details.remove(id);
  }

  @override
  Future<void> schedule(int id, PlannedReminder item) async {
    if (failNextSchedule) {
      failNextSchedule = false;
      throw StateError('test scheduling failure');
    }
    if (requests.containsKey(id) || requests.length >= capacity) {
      throw StateError('重复标识或超出系统容量');
    }
    requests[id] = item.payload;
    details[id] = item;
    scheduled++;
  }
}

Daybook testBook(
  TestNotifications gateway,
  DateTime Function() now, {
  ToneAudio? audio,
}) {
  final factory = newDatabaseFactoryMemory();
  return Daybook(
    EventStore(() => factory.openDatabase('events')),
    gateway,
    clock: now,
    audio: audio,
  );
}
