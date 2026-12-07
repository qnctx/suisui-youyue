import 'dart:io';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../audio/tones.dart';
import '../audio/reminder_wave.dart';
import '../data/event_store.dart';
import 'reminders.dart';

class DeviceNotifications implements NotificationGateway {
  DeviceNotifications(this.audio, this.store);

  final ToneAudio audio;
  final EventStore store;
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
  Future<void> schedule(int id, PlannedReminder reminder) async {
    final toneId = reminder.event.toneId ?? systemTone.id;
    final sound = await audio.notificationSound(toneId);
    final androidSound = Platform.isAndroid && sound != null
        ? UriAndroidNotificationSound(sound)
        : null;
    final toneName = androidSound == null
        ? null
        : [
            systemTone,
            ...builtInTones,
            ...await store.tones(),
          ].where((tone) => tone.id == toneId).firstOrNull?.name;
    final channelTone = toneId == systemTone.id && sound != null
        ? '${toneId}_${sha256.convert(utf8.encode(sound)).toString().substring(0, 12)}'
        : toneId;
    await _plugin.zonedSchedule(
      id: id,
      title: reminder.title,
      body: reminder.body,
      payload: reminder.payload,
      scheduledDate: reminder.fireAt,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          androidSound == null
              ? _channel.id
              : 'annual_${reminderSoundVersion}_$channelTone',
          toneName == null ? _channel.name : '重要日子 · $toneName',
          importance: Importance.high,
          priority: Priority.high,
          sound: androidSound,
        ),
        iOS: DarwinNotificationDetails(sound: Platform.isIOS ? sound : null),
      ),
    );
  }
}
