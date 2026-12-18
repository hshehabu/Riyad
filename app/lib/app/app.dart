import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/lessons/presentation/pages/home_page.dart';
import '../features/lessons/presentation/providers/lessons_providers.dart';
import '../features/player/presentation/notification_sync.dart';
import '../features/player/presentation/pages/lesson_page.dart';
import '../features/reminder/presentation/reminder_providers.dart';
import '../features/settings/presentation/settings_providers.dart';
import '../features/study/presentation/study_providers.dart';
import '../l10n/gen/app_localizations.dart';
import 'theme/app_theme.dart';

/// Lets pages react to being covered / uncovered by another route (see HomePage).
final routeObserver = RouteObserver<ModalRoute<void>>();

class RiyadApp extends ConsumerStatefulWidget {
  const RiyadApp({super.key});

  @override
  ConsumerState<RiyadApp> createState() => _RiyadAppState();
}

class _RiyadAppState extends ConsumerState<RiyadApp> {
  final _navigator = GlobalKey<NavigatorState>();
  StreamSubscription<void>? _reminderTaps;

  @override
  void initState() {
    super.initState();
    final reminder = ref.read(reminderNotificationsProvider);
    if (reminder == null) return;
    _reminderTaps = reminder.taps.listen((_) => _openNextLesson());
    if (reminder.takeLaunch()) WidgetsBinding.instance.addPostFrameCallback((_) => _openNextLesson());
  }

  @override
  void dispose() {
    _reminderTaps?.cancel();
    super.dispose();
  }

  /// The reminder was tapped: straight to the lesson to study.
  Future<void> _openNextLesson() async {
    await ref.read(lessonsProvider.future);
    final next = ref.read(nextLessonProvider);
    final context = _navigator.currentContext;
    if (next != null && context != null && context.mounted) unawaited(LessonPage.open(context, next.id));
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(reminderSyncProvider); // keeps the daily reminder in step
    ref.watch(notificationSyncProvider); // and the buttons of the playback notification
    // Only what the app shell needs: other settings must not rebuild every page.
    final theme = ref.watch(settingsProvider.select((s) => s.theme));
    final languageCode = ref.watch(settingsProvider.select((s) => s.languageCode));
    final language = languageCode ?? WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final (light, dark, mode) = AppTheme.forPreference(theme, arabic: language == 'ar');
    return MaterialApp(
      navigatorKey: _navigator,
      onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
      debugShowCheckedModeBanner: false,
      navigatorObservers: [routeObserver],
      theme: light,
      darkTheme: dark,
      themeMode: mode,
      locale: languageCode == null ? null : Locale(languageCode),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Other phone languages fall back to Amharic, the language of the dars.
      localeResolutionCallback: (device, supported) =>
          supported.firstWhere((l) => l.languageCode == device?.languageCode, orElse: () => const Locale('am')),
      home: const HomePage(),
    );
  }
}
