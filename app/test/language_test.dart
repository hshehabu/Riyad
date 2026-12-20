import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/app/app.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/lessons/presentation/pages/home_page.dart';
import 'package:riyad/features/player/domain/entities/playback.dart';
import 'package:riyad/features/player/presentation/player_providers.dart';
import 'package:riyad/features/settings/presentation/settings_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ignore: must_be_immutable, a stand-in that remembers one value
class _Preferences implements SharedPreferencesWithCache {
  _Preferences(this.language);

  String? language;

  @override
  String? getString(String key) => key == 'settings.language.v1' ? language : null;

  @override
  Future<void> setString(String key, String value) async {
    if (key == 'settings.language.v1') language = value;
  }

  @override
  Object? noSuchMethod(Invocation invocation) =>
      invocation.memberName.toString().contains('"set') ? Future<void>.value() : null;
}

class _Player extends PlayerController {
  @override
  NowPlaying build() => const NowPlaying();
}

class _NoDownloads extends DownloadsController {
  @override
  Future<Map<int, DownloadStatus>> build() async => {};
}

void main() {
  String shown(WidgetTester tester) => Localizations.localeOf(tester.element(find.byType(HomePage))).languageCode;

  Future<void> open(WidgetTester tester, _Preferences preferences, String phone) async {
    tester.platformDispatcher.localesTestValue = [Locale(phone)];
    tester.platformDispatcher.localeTestValue = Locale(phone);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          preferencesProvider.overrideWithValue(preferences),
          playerProvider.overrideWith(_Player.new),
          downloadsProvider.overrideWith(_NoDownloads.new),
          playbackStateProvider.overrideWith((ref) => const Stream.empty()),
          positionProvider.overrideWith((ref) => const Stream.empty()),
        ],
        child: const RiyadApp(),
      ),
    );
    await tester.pump();
  }

  for (final phone in ['en', 'ar', 'am', 'om']) {
    testWidgets('a new user sees Amharic on a phone set to $phone', (tester) async {
      await open(tester, _Preferences(null), phone);
      expect(shown(tester), 'am');
    });
  }

  testWidgets('a chosen language is used and kept for the next launch', (tester) async {
    final preferences = _Preferences(null);
    await open(tester, preferences, 'en');
    ProviderScope.containerOf(tester.element(find.byType(HomePage))).read(settingsProvider.notifier).setLanguage('en');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(shown(tester), 'en');
    expect(preferences.language, 'en');
    await open(tester, preferences, 'am');
    expect(shown(tester), 'en');
  });
}
