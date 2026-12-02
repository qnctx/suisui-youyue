import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminders.dart';

class DeviceNotifications implements NotificationGateway {
  final _plugin = FlutterLocalNotificationsPlugin();
  static const _channel = AndroidNotificationChannel(
    'annual_dates',
    '重要日子',
    importance: Importance.high,
  );
  bool _ready = false;

  @override
  int get capacity => Platform.isIOS ? 64 : 128;

  Future<void> _initialize() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_reminder'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);
    _ready = true;
  }

  @override
  Future<bool> allowed({required bool request}) async {
    await _initialize();
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()!;
      if (request && await android.areNotificationsEnabled() != true) {
        await android.requestNotificationsPermission();
      }
      final channels = await android.getNotificationChannels();
      final muted =
          channels?.any(
            (c) => c.id == _channel.id && c.importance == Importance.none,
          ) ??
          false;
      return !muted && await android.areNotificationsEnabled() == true;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()!;
    if (request && (await ios.checkPermissions())?.isEnabled != true) {
      await ios.requestPermissions(alert: true, sound: true, badge: false);
    }
    final permissions = await ios.checkPermissions();
    return permissions != null &&
        (permissions.isEnabled || permissions.isProvisionalEnabled);
  }

  @override
  Future<tz.Location> deviceZone() async =>
      tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier);

  @override
  Future<List<PendingReminder>> pending() async {
    await _initialize();
    return [
      for (final p in await _plugin.pendingNotificationRequests())
        (id: p.id, payload: p.payload),
    ];
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> schedule(int id, PlannedReminder reminder) =>
      _plugin.zonedSchedule(
        id: id,
        title: reminder.title,
        body: reminder.body,
        payload: reminder.payload,
        scheduledDate: reminder.fireAt,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
      );
}
