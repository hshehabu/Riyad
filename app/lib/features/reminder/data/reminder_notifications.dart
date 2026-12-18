import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// The reminder, made by the phone itself: no server and no internet.
/// Tapping it opens the app at the lesson to study (see [taps] and [takeLaunch]).
class ReminderNotifications {
  ReminderNotifications([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<void>.broadcast();
  bool _launched = false;

  /// One notification for each day of the week, with the day as its id.
  static const _week = [1, 2, 3, 4, 5, 6, 7];
  int _turn = 0;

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

  /// At [minutes] after midnight on these [days] (1 = Monday), replacing those before.
  Future<void> weekly(
    Set<int> days,
    int minutes, {
    required String title,
    required String body,
    required String channel,
  }) async {
    final turn = ++_turn;
    final now = tz.TZDateTime.now(tz.local);
    for (final day in _week) {
      if (turn != _turn) return; // changed again meanwhile
      if (!days.contains(day)) {
        await _plugin.cancel(id: day);
        continue;
      }
      tz.TZDateTime on(int ahead) =>
          tz.TZDateTime(tz.local, now.year, now.month, now.day + ahead, minutes ~/ 60, minutes % 60);
      final ahead = (day - now.weekday) % 7;
      await _plugin.zonedSchedule(
        id: day,
        scheduledDate: on(ahead).isAfter(now) ? on(ahead) : on(ahead + 7),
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
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  Future<void> off() async {
    _turn++;
    for (final day in _week) {
      await _plugin.cancel(id: day);
    }
  }
}
