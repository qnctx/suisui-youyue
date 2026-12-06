import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';

import '../audio/tones.dart';
import '../domain/event.dart';
import '../notifications/reminders.dart';

class EventStore implements ReminderHistory {
  EventStore(this.open);

  final Future<Database> Function() open;
  final _events = intMapStoreFactory.store('events');
  final _tones = stringMapStoreFactory.store('tones');
  final _deadlines = stringMapStoreFactory
      .store('reminders')
      .record('deadlines');
  Database? _connection;

  static Future<Database> openOnDevice() async {
    final directory = await getApplicationSupportDirectory();
    return databaseFactoryIo.openDatabase(
      path.join(directory.path, 'suisui.db'),
    );
  }

  Future<Database> get _db async => _connection ??= await open();

  Future<List<Event>> all() async {
    final rows = await _events.find(await _db);
    return [for (final row in rows) Event.fromMap(row.key, row.value)];
  }

  Future<Event> save(Event event) async {
    final db = await _db;
    final data = event.toMap();
    final id = event.id;
    if (id == null) return Event.fromMap(await _events.add(db, data), data);
    if (await _events.record(id).update(db, data) == null) {
      throw StateError('这条记录已删除');
    }
    return Event.fromMap(id, data);
  }

  Future<void> delete(int id) async => _events.record(id).delete(await _db);

  Future<List<Tone>> tones() async => [
    for (final row in await _tones.find(await _db))
      Tone(
        row.key,
        row.value['name'] as String,
        lengthMs: row.value['lengthMs'] as int,
      ),
  ];

  Future<void> saveTone(Tone tone) async => _tones.record(tone.id).put(
    await _db,
    {'name': tone.name, 'lengthMs': tone.lengthMs!},
  );

  Future<void> deleteTone(String id) async =>
      _tones.record(id).delete(await _db);

  @override
  Future<Map<String, int>> readDeadlines() async {
    final data = await _deadlines.get(await _db);
    return data?.cast<String, int>() ?? {};
  }

  @override
  Future<void> writeDeadlines(Map<String, int> deadlines) async =>
      _deadlines.put(await _db, deadlines);
}
