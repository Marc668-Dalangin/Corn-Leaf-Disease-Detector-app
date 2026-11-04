import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

class DailyReminderNotificationService {
  DailyReminderNotificationService._();

  static final DailyReminderNotificationService instance =
      DailyReminderNotificationService._();

  static const int reminderHour = 14;
  static const int reminderMinute = 50;
  static const int _notificationId = 1;

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  Future<void>? _initialization;

  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> initialize() {
    if (!isSupported) return Future<void>.value();
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    timezone_data.initializeTimeZones();
    final localTimeZone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimeZone));

    final initialized = await _notifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    if (initialized == false) {
      throw StateError('The local notification plugin did not initialize.');
    }
  }

  Future<bool> setDailyReminderEnabled(bool enabled) async {
    if (!isSupported) return false;
    await initialize();

    if (!enabled) {
      await _notifications.cancel(_notificationId);
      return true;
    }

    if (!await _requestNotificationPermission()) return false;
    await _scheduleDailyReminder();
    return true;
  }

  Future<bool> _requestNotificationPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidPlugin =
          _notifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin == null) {
        throw StateError('Android notification support is unavailable.');
      }
      return await androidPlugin.requestNotificationsPermission() ?? true;
    }

    final iosPlugin = _notifications.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (iosPlugin == null) {
      throw StateError('iOS notification support is unavailable.');
    }
    return await iosPlugin.requestPermissions(
          alert: true,
          badge: false,
          sound: true,
        ) ??
        true;
  }

  Future<void> _scheduleDailyReminder() async {
    final now = timezone.TZDateTime.now(timezone.local);
    var firstReminder = timezone.TZDateTime(
      timezone.local,
      now.year,
      now.month,
      now.day,
      reminderHour,
      reminderMinute,
    );
    if (!firstReminder.isAfter(now)) {
      firstReminder = timezone.TZDateTime(
        timezone.local,
        now.year,
        now.month,
        now.day + 1,
        reminderHour,
        reminderMinute,
      );
    }

    await _notifications.zonedSchedule(
      _notificationId,
      'Check your corn plants',
      'Take a moment to look for possible leaf diseases.',
      firstReminder,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_plant_reminder',
          'Daily plant reminders',
          channelDescription: 'Daily reminders to check your corn plants.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
}
