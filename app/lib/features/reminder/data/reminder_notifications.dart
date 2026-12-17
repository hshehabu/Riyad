import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// The daily reminder, made by the phone itself: no server and no internet.
/// Tapping it opens the app at the lesson to study (see [taps] and [takeLaunch]).
class ReminderNotifications {
  ReminderNotifications([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<void>.broadcast();
  bool _launched = false;
  static const _id = 1;

  /// A tap on the reminder while the app is running.
  Stream<void> get taps => _taps.stream;

  /// Never stops the app from starting: without it there is only no reminder.
  Future<void> init() async {
    try {
      await _init();
    } catch (_) {}
  }

  Future<void> _init() async {
    // The phone's own offset, named so Android understands it ("+03:00"): no time zone
    // database in the app. Scheduled again at every start, so a clock change is caught.
    final offset = DateTime.now().timeZoneOffset;
    final m = offset.inMinutes.abs();
    final name = '${offset.isNegative ? '-' : '+'}${'${m ~/ 60}'.padLeft(2, '0')}:${'${m % 60}'.padLeft(2, '0')}';
    tz.setLocalLocation(tz.Location(name, [tz.minTime], [0], [tz.TimeZone(offset, isDst: false, abbreviation: name)]));
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
      onDidReceiveNotificationResponse: (_) => _taps.add(null),
    );
    _launched = (await _plugin.getNotificationAppLaunchDetails())?.didNotificationLaunchApp ?? false;
  }

  /// Whether the app was opened by tapping the reminder; true only once.
  bool takeLaunch() {
    final launched = _launched;
    _launched = false;
    return launched;
  }

  /// Asks the phone (Android 13 and later) to show notifications; false when refused.
  Future<bool> allow() async {
    try {
      return await _plugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          true;
    } catch (_) {
      return false;
    }
  }

  /// Every day at [minutes] after midnight, replacing the one before.
  Future<void> daily(int minutes, {required String title, required String body, required String channel}) async {
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      id: _id,
      scheduledDate: at,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'reminder',
          channel,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
        ),
      ),
      // A few minutes late at most, and no special permission is needed.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> off() => _plugin.cancel(id: _id);
}
