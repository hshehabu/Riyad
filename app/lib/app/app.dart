import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/lessons/presentation/pages/home_page.dart';
import '../features/settings/presentation/settings_providers.dart';
import '../l10n/gen/app_localizations.dart';
import 'theme/app_theme.dart';

/// Lets pages react to being covered / uncovered by another route (see HomePage).
final routeObserver = RouteObserver<ModalRoute<void>>();

class RiyadApp extends ConsumerWidget {
  const RiyadApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only what the app shell needs: other settings must not rebuild every page.
    final theme = ref.watch(settingsProvider.select((s) => s.theme));
    final languageCode = ref.watch(settingsProvider.select((s) => s.languageCode));
    final language = languageCode ?? WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final (light, dark, mode) = AppTheme.forPreference(theme, arabic: language == 'ar');
    return MaterialApp(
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
