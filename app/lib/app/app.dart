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
import '../features/updates/update_gate.dart';
import '../features/updates/updates.dart';
import '../features/updates/whats_new.dart';
import '../core/storage/preferences_provider.dart';
import '../l10n/gen/app_localizations.dart';
import 'theme/app_theme.dart';

/// Lets pages react to being covered / uncovered by another route (see HomePage).
final routeObserver = RouteObserver<ModalRoute<void>>();

class RiyadApp extends ConsumerStatefulWidget {
  const RiyadApp({super.key, this.news = false});

  /// Just updated: what is new is shown.
  final bool news;

  @override
  ConsumerState<RiyadApp> createState() => _RiyadAppState();
}

class _RiyadAppState extends ConsumerState<RiyadApp> {
  final _navigator = GlobalKey<NavigatorState>();
  StreamSubscription<void>? _reminderTaps;
  late final _resumed = AppLifecycleListener(onResume: _checkForUpdate);

  @override
  void initState() {
    super.initState();
    _resumed;
    final reminder = ref.read(reminderNotificationsProvider);
    final reminded = reminder?.takeLaunch() ?? false;
    _reminderTaps = reminder?.taps.listen((_) => _openNextLesson());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Someone who tapped the reminder came for the lesson: what is new waits for the next start.
      reminded ? _openNextLesson() : _showNews();
      _checkForUpdate();
    });
  }

  void _showNews() {
    final context = _navigator.currentContext;
    if (widget.news && context != null) unawaited(WhatsNew.show(context, ref.read(preferencesProvider)));
  }

  void _checkForUpdate() => unawaited(ref.read(updatesProvider.notifier).check());

  @override
  void dispose() {
    _reminderTaps?.cancel();
    _resumed.dispose();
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
    final (light, dark, mode) = AppTheme.forPreference(theme, arabic: languageCode == 'ar');
    return MaterialApp(
      navigatorKey: _navigator,
      onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
      debugShowCheckedModeBanner: false,
      navigatorObservers: [routeObserver],
      theme: light,
      darkTheme: dark,
      themeMode: mode,
      locale: Locale(languageCode),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (_, child) => UpdateGate(child: child!),
      home: const HomePage(),
    );
  }
}
