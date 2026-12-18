import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../settings/domain/entities/app_settings.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../study/presentation/study_providers.dart';
import '../data/reminder_notifications.dart';

/// Set in main(); null in tests, where nothing is scheduled.
final reminderNotificationsProvider = Provider<ReminderNotifications?>((ref) => null);

/// Keeps the scheduled reminder in step with the settings, the language and the lesson
/// to study, so the notification names the right lesson. Watched by the app.
final reminderSyncProvider = Provider<void>((ref) {
  final notifications = ref.watch(reminderNotificationsProvider);
  if (notifications == null) return;
  final (on, minutes, days, code) = ref.watch(
    settingsProvider.select((s) => (s.reminderOn, s.reminderMinutes, s.reminderDays, s.languageCode)),
  );
  if (!on) {
    notifications.off().ignore();
    return;
  }
  final next = ref.watch(nextLessonProvider);
  final phone = PlatformDispatcher.instance.locale.languageCode;
  final t = lookupAppLocalizations(Locale(code ?? (AppSettings.supportedLanguages.contains(phone) ? phone : 'am')));
  notifications
      .weekly(
        days,
        minutes,
        title: t.reminderTitle,
        body: next == null ? t.appTitle : t.reminderNext(next.number),
        channel: t.dailyReminder,
      )
      .ignore();
});
