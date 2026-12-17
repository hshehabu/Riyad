import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/config/audio_hosts.dart';
import 'core/storage/preferences_provider.dart';
import 'features/lessons/data/datasources/lessons_asset_data_source.dart';
import 'features/lessons/data/repositories/lessons_repository_impl.dart';
import 'features/lessons/presentation/providers/lessons_providers.dart';
import 'features/reminder/data/reminder_notifications.dart';
import 'features/reminder/presentation/reminder_providers.dart';
import 'features/player/presentation/widgets/kitab_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // All needed before the first frame, and none waits for another: background playback +
  // lock-screen controls (must precede any AudioPlayer), the preferences (theme, language,
  // progress), and the bundled lesson catalogue.
  final lessons = LessonsRepositoryImpl(const LessonsAssetDataSource());
  final reminder = ReminderNotifications();
  final (_, preferences, _, _) = await (
    JustAudioBackground.init(
      androidNotificationChannelId: 'com.muhammedzain.riyad.audio',
      androidNotificationChannelName: 'Dars playback',
      androidNotificationOngoing: true,
    ),
    SharedPreferencesWithCache.create(cacheOptions: const SharedPreferencesWithCacheOptions()),
    lessons.kutub(), // so the first frame shows the list, not a spinner
    reminder.init(), // and whether a tap on the reminder opened the app
  ).wait;

  final hosts = AudioHosts(preferences);
  runApp(
    ProviderScope(
      overrides: [
        audioHostsProvider.overrideWithValue(hosts),
        preferencesProvider.overrideWithValue(preferences),
        reminderNotificationsProvider.overrideWithValue(reminder),
        lessonsRepositoryProvider.overrideWithValue(lessons),
      ],
      child: const RiyadApp(),
    ),
  );
  unawaited(hosts.refresh()); // the remembered addresses are used meanwhile

  // Once the home page has settled, so the first dars opens straight on its page.
  WidgetsBinding.instance.addPostFrameCallback((_) => Future.delayed(const Duration(milliseconds: 500), warmUpKitab));
}
