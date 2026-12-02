import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sembast/sembast_io.dart';
import 'package:suisui_youyue/data/event_store.dart';
import 'package:suisui_youyue/domain/annual_date.dart';
import 'package:suisui_youyue/domain/event.dart';

void main() {
  test('关闭并重新打开真实数据库后保留原始日期、修改和删除', () async {
    final directory = await Directory.systemTemp.createTemp('suisui_events_');
    addTearDown(() => directory.delete(recursive: true));
    final file = path.join(directory.path, 'events.db');
    var db = await databaseFactoryIo.openDatabase(file);
    var store = EventStore(() async => db);
    final date = AnnualDate(
      calendar: CalendarKind.lunar,
      month: 2,
      day: 30,
      leapMonth: true,
    );
    final saved = await store.save(
      Event(
        name: '  外婆  ',
        kind: EventKind.birthday,
        date: date,
        reminder: Reminder.oneDay,
      ),
    );
    await db.close();
    db = await databaseFactoryIo.openDatabase(file);
    store = EventStore(() async => db);
    final read = (await store.all()).single;
    expect(read.name, '外婆');
    expect(read.date.label, '农历 闰二月三十');
    expect(read.date.year, isNull);
    expect(read.reminder, Reminder.oneDay);
    final edited = await store.save(
      Event(
        id: saved.id,
        name: '外婆生日',
        kind: read.kind,
        date: date,
        reminder: Reminder.off,
      ),
    );
    expect(edited.id, saved.id);
    expect((await store.all()).single.reminder, Reminder.off);
    await store.delete(saved.id!);
    await db.close();
    db = await databaseFactoryIo.openDatabase(file);
    store = EventStore(() async => db);
    expect(await store.all(), isEmpty);
    await expectLater(store.save(edited), throwsStateError);
    await db.close();
  });
}
