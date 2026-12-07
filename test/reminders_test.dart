import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:suisui_youyue/daybook.dart';
import 'package:suisui_youyue/domain/annual_date.dart';
import 'package:suisui_youyue/domain/event.dart';
import 'package:suisui_youyue/notifications/reminders.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'support/test_book.dart';

void main() {
  setUpAll(tzdata.initializeTimeZones);
  Event event(
    int month,
    int day, {
    int? id = 1,
    String name = '妈妈',
    Reminder reminder = Reminder.sameDay,
    String? toneId,
    int hour = 9,
    int minute = 0,
  }) => Event(
    id: id,
    name: name,
    kind: EventKind.birthday,
    date: AnnualDate(calendar: CalendarKind.solar, month: month, day: day),
    reminder: reminder,
    toneId: toneId,
    reminderHour: hour,
    reminderMinute: minute,
  );
  List<PlannedReminder> plan(Event e, tz.TZDateTime now) => planReminders(
    events: [e],
    calendar: AnnualCalendar(),
    now: now,
    capacity: 64,
  );

  test('自定义时分用于提前提醒、时区和当天未过时的预览', () {
    final now = tz.TZDateTime(tz.UTC, 2026, 12, 7, 10);
    final e = event(12, 7, hour: 18, minute: 47);
    expect(
      plan(e, now).first.fireAt,
      tz.TZDateTime(tz.UTC, 2026, 12, 7, 18, 47),
    );
    expect(
      nextReminderTime(
        AnnualCalendar().from(e.date, now),
        0,
        DateTime(2026, 12, 7, 10),
        hour: 18,
        minute: 47,
      ),
      DateTime(2026, 12, 7, 18, 47),
    );
    final ny = tz.getLocation('America/New_York');
    final spring = plan(
      event(3, 10, reminder: Reminder.threeDays, hour: 6, minute: 25),
      tz.TZDateTime(ny, 2025, 1, 1),
    ).first.fireAt;
    expect(spring.toUtc(), DateTime.utc(2025, 3, 7, 11, 25));
    final autumn = plan(
      event(11, 3, reminder: Reminder.threeDays, hour: 20, minute: 17),
      tz.TZDateTime(ny, 2025, 1, 1),
    ).first.fireAt;
    expect(autumn.toUtc(), DateTime.utc(2025, 11, 1, 0, 17));
  });

  test('修改提醒时分取消旧排程并写入新时刻', () async {
    final api = TestNotifications();
    final book = testBook(api, () => DateTime.utc(2026, 12, 7, 8));
    await book.save(event(12, 7, id: null));
    final previous = api.requests.values.toSet();
    final id = book.upcoming.single.event.id;
    await book.save(event(12, 7, id: id, hour: 18, minute: 47));
    expect(api.cancelled.length, previous.length);
    expect(api.requests.values.toSet().intersection(previous), isEmpty);
    expect(
      api.details.values.first.fireAt,
      tz.TZDateTime(tz.UTC, 2026, 12, 7, 18, 47),
    );
  });

  test('旧09点历史迁移后向西跨时区不会重发同一次提醒', () async {
    final api = TestNotifications()
      ..zone = tz.getLocation('America/Los_Angeles');
    final now = DateTime.utc(2025, 3, 2, 12);
    final book = testBook(api, () => now);
    await book.store.writeDeadlines({
      jsonEncode([1, 2025, 'solar', 3, 2, false, 0]): DateTime.utc(
        2025,
        3,
        2,
        9,
      ).millisecondsSinceEpoch,
    });
    final scheduler = ReminderScheduler(
      api,
      book.store,
      book.calendar,
      () => now,
    );
    await scheduler.sync([event(3, 2)]);
    expect(api.details.values.first.fireAt.year, 2026);
    expect(
      (await book.store.readDeadlines()).keys.every(
        (key) => (jsonDecode(key) as List).length == 9,
      ),
      isTrue,
    );
  });

  test('活动未到但提前提醒已过，保留下一年的提醒', () {
    final now = tz.TZDateTime(tz.UTC, 2025, 6, 3, 10);
    final e = event(6, 5, reminder: Reminder.threeDays);
    final reminders = plan(e, now);
    expect(reminders.first.fireAt, tz.TZDateTime(tz.UTC, 2026, 6, 2, 9));
    expect(AnnualCalendar().from(e.date, now).first.daysFrom(now), 2);
    final onTime = tz.TZDateTime(tz.UTC, 2025, 6, 2, 9);
    expect(plan(e, onTime).first.fireAt.year, 2026);
    expect(
      plan(e, onTime.subtract(const Duration(seconds: 1))).first.fireAt.year,
      2025,
    );
    expect(plan(event(6, 5, reminder: Reminder.off), now), isEmpty);
  });
  test('夏令时开始与结束前后按日历日期减，仍在当地09:00', () {
    final ny = tz.getLocation('America/New_York');
    final now = tz.TZDateTime(ny, 2025, 1, 1);
    final spring = plan(
      event(3, 10, reminder: Reminder.threeDays),
      now,
    ).first.fireAt;
    final autumn = plan(
      event(11, 3, reminder: Reminder.threeDays),
      now,
    ).first.fireAt;
    expect(spring.toUtc(), DateTime.utc(2025, 3, 7, 14));
    expect(autumn.toUtc(), DateTime.utc(2025, 10, 31, 13));
    expect([spring.hour, autumn.hour], [9, 9]);
  });
  test('按提醒日期限制五年窗口，包含跨年提前提醒', () {
    final now = tz.TZDateTime(tz.UTC, 2025, 12, 20, 17);
    final result = plan(event(1, 1, reminder: Reminder.sevenDays), now);
    expect(result.length, 5);
    expect(result.first.fireAt, tz.TZDateTime(tz.UTC, 2025, 12, 25, 9));
    expect(result.last.occurrence.calendarYear, 2030);
  });
  test('每一农历年只预排一次，闰月存在与否分别换算', () {
    final e = Event(
      id: 1,
      name: '纪念',
      kind: EventKind.anniversary,
      date: AnnualDate(
        calendar: CalendarKind.lunar,
        month: 2,
        day: 1,
        leapMonth: true,
      ),
      reminder: Reminder.oneDay,
    );
    final result = plan(e, tz.TZDateTime(tz.UTC, 2023, 1, 22));
    expect(result[0].fireAt, tz.TZDateTime(tz.UTC, 2023, 3, 21, 9));
    expect(result[1].fireAt, tz.TZDateTime(tz.UTC, 2024, 3, 9, 9));
    expect(
      result.map((r) => r.occurrence.calendarYear).toSet().length,
      result.length,
    );
  });
  test('全局选最近的64条，保留其他请求，反复对账无新增', () async {
    final api = TestNotifications()..requests[1] = 'foreign';
    final now = DateTime.utc(2025, 1, 1);
    final book = testBook(api, () => now);
    final service = ReminderScheduler(
      api,
      book.store,
      book.calendar,
      () => now,
    );
    final events = [
      for (int i = 1; i <= 80; i++) event(2, 1, id: i),
      event(2, 5, id: 81, reminder: Reminder.sevenDays),
    ];
    await service.sync(events);
    expect(api.requests.length, 64);
    expect(api.requests[1], 'foreign');
    expect(api.details.values.first.event.id, 81);
    expect(api.details.values.last.event.id, 62);
    await service.sync(events.reversed.toList());
    expect(api.scheduled, 63);
    expect(api.cancelled, isEmpty);
    // A missing OS request and a duplicate are both repaired on resume.
    final last = api.details.keys.last;
    api.requests[last] = api.details.values.first.payload;
    await service.sync(events);
    expect(api.cancelled, [last]);
    expect(api.requests.values.toSet().length, 64);
  });
  test('保存、修改、关闭和删除都会对账，并清除旧内容', () async {
    final api = TestNotifications();
    final book = testBook(api, () => DateTime.utc(2025, 1, 1));
    await book.refresh();
    await book.save(event(6, 1, id: null));
    final id = book.upcoming.single.event.id!;
    final firstPlan = api.requests.values.toSet();
    final count = api.scheduled;
    await book.refresh();
    expect(api.scheduled, count);
    await book.save(
      event(7, 2, id: id, name: '妈妈生日', reminder: Reminder.threeDays),
    );
    expect(api.cancelled.length, count);
    expect(api.requests.values.toSet().intersection(firstPlan), isEmpty);
    expect(
      api.details.values.first.fireAt,
      tz.TZDateTime(tz.UTC, 2025, 6, 29, 9),
    );
    expect(api.details.values.first.title, '妈妈生日');
    final previous = api.requests.values.toSet();
    final times = api.details.values.map((item) => item.fireAt).toList();
    await book.save(
      event(
        7,
        2,
        id: id,
        name: '妈妈生日',
        reminder: Reminder.threeDays,
        toneId: 'berry_bell',
      ),
    );
    expect(api.requests.values.toSet().intersection(previous), isEmpty);
    expect(api.details.values.map((item) => item.fireAt), times);
    expect(api.details.values.map((item) => item.event.toneId).toSet(), {
      'berry_bell',
    });
    await book.save(event(7, 2, id: id, reminder: Reminder.off));
    expect(api.requests, isEmpty);
    await book.save(event(7, 2, id: id));
    expect(api.requests, isNotEmpty);
    await Future.wait([book.refresh(), book.delete(id), book.refresh()]);
    expect(api.requests, isEmpty);
    expect(await book.store.all(), isEmpty);
  });
  test('拒绝权限仍保存，前台授权后恢复；调度失败后可以重试', () async {
    final api = TestNotifications()..granted = false;
    final book = testBook(api, () => DateTime.utc(2025, 1, 1));
    await book.refresh();
    expect(api.permissionsRequested, 0);
    await book.save(event(5, 1, id: null));
    expect(book.notifications, NotificationState.disabled);
    expect((await book.store.all()).single.name, '妈妈');
    expect(api.requests, isEmpty);
    api.granted = true;
    api.failNextSchedule = true;
    await book.refresh();
    expect(book.notifications, NotificationState.unavailable);
    await book.refresh();
    expect(book.notifications, NotificationState.ready);
    expect(api.requests.length, 5);
    api.granted = false;
    await book.refresh();
    expect(api.requests, isEmpty);
    expect(api.permissionsRequested, 1);
  });
  test('切换时区重排本地09:00；向西旅行不重复已过提醒', () async {
    var now = DateTime.utc(2025, 3, 1);
    final api = TestNotifications()..zone = tz.getLocation('Asia/Shanghai');
    final book = testBook(api, () => now);
    await book.save(event(3, 2, id: null));
    expect(
      api.details.values.first.fireAt.toUtc(),
      DateTime.utc(2025, 3, 2, 1),
    );
    api.zone = tz.getLocation('Asia/Tokyo');
    await book.refresh();
    expect(api.details.values.first.fireAt.toUtc(), DateTime.utc(2025, 3, 2));
    now = DateTime.utc(2025, 3, 2, 3);
    api.zone = tz.getLocation('America/Los_Angeles');
    // Recreate the controller as after a process restart.
    final reopened = Daybook(book.store, api, clock: () => now);
    await reopened.refresh();
    expect(api.details.values.first.fireAt.year, 2026);
    expect(api.details.values.first.fireAt.hour, 9);
  });

  test('编辑后即使时区服务暂不可用也清理旧提醒，其他记录继续保留', () async {
    final api = TestNotifications();
    final book = testBook(api, () => DateTime.utc(2025, 1, 1));
    await book.save(event(5, 1, id: null));
    final id = book.upcoming.single.event.id!;
    await book.save(event(8, 1, id: null, name: '外婆'));
    api.zoneUnavailable = true;
    await book.save(event(7, 1, id: id, name: '妈妈生日'));
    expect(api.details.values.map((p) => p.title).toSet(), {'外婆'});
    expect(book.notifications, NotificationState.unavailable);
    api.zoneUnavailable = false;
    await book.refresh();
    expect(api.details.values.map((p) => p.title).toSet(), {'妈妈生日', '外婆'});
  });
}
