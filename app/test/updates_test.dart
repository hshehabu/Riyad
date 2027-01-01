import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/app/app.dart';
import 'package:riyad/core/config/app_config.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/lessons/presentation/pages/home_page.dart';
import 'package:riyad/features/player/domain/entities/playback.dart';
import 'package:riyad/features/player/domain/repositories/audio_player_repository.dart';
import 'package:riyad/features/player/presentation/player_providers.dart';
import 'package:riyad/features/updates/app_store.dart';
import 'package:riyad/features/updates/update_notice.dart';
import 'package:riyad/features/updates/updates.dart';
import 'package:riyad/features/updates/whats_new.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Prefs implements SharedPreferencesWithCache {
  _Prefs([Map<String, Object>? start]) : all = {...?start};
  final Map<String, Object> all;

  @override
  Set<String> get keys => all.keys.toSet();
  @override
  String? getString(String key) => all[key] as String?;
  @override
  int? getInt(String key) => all[key] as int?;
  @override
  Future<void> setString(String key, String value) async => all[key] = value;
  @override
  Future<void> setInt(String key, int value) async => all[key] = value;
  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

class _Store implements AppStore {
  _Store({this.fromPlay = false, this.play});
  final bool fromPlay;
  PlayAnswer? play;
  bool downloads = true;
  int pages = 0, restarts = 0;

  @override
  Future<InstalledApp?> installed() async => (code: 14, fromPlay: fromPlay);
  @override
  Future<PlayAnswer?> ask(InstalledApp app) async => play;
  @override
  Future<bool> download() async => downloads;
  @override
  Future<bool> restart() async => ++restarts > 0;
  @override
  Future<void> openPage() async => pages++;
}

/// The website; without a [file] the phone is offline.
class _Site implements HttpClientAdapter {
  _Site(this.file, {this.date});
  String? file;
  DateTime? date;
  int asked = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    asked++;
    if (file == null) throw const SocketException('offline');
    return ResponseBody.fromBytes(
      utf8.encode(file!),
      200,
      headers: {
        if (date != null) 'date': [HttpDate.format(date!)],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Audio extends Fake implements AudioPlayerRepository {
  @override
  bool playing = false;
}

class _Player extends PlayerController {
  @override
  NowPlaying build() => const NowPlaying();
}

class _NoDownloads extends DownloadsController {
  @override
  Future<Map<int, DownloadStatus>> build() async => {};
}

const _newer = (newer: true, inside: true, downloaded: false);
const _nothing = (newer: false, inside: false, downloaded: false);

String _file({String latest = '9.0.0', String? minimum, String? from}) => jsonEncode({
  'other': {'latest': '99.0.0', 'minimum': '99.0.0'},
  UpdateConfig.key: {'latest': latest, 'minimum': ?minimum, 'from': ?from},
});

void main() {
  final audio = _Audio();
  setUp(() => audio.playing = false);

  overrides(_Prefs prefs, _Store store, _Site site) => [
    preferencesProvider.overrideWithValue(prefs),
    appStoreProvider.overrideWithValue(store),
    updateDioProvider.overrideWithValue(Dio()..httpClientAdapter = site),
    audioPlayerRepositoryProvider.overrideWithValue(audio),
  ];

  /// One start of the app.
  Future<(UpdateState, ProviderContainer)> start(_Site site, {_Store? store, _Prefs? prefs}) async {
    final c = ProviderContainer(overrides: overrides(prefs ?? _Prefs(), store ?? _Store(), site));
    addTearDown(c.dispose);
    c.listen(updatesProvider, (_, _) {});
    await c.read(updatesProvider.notifier).check();
    return (c.read(updatesProvider), c);
  }

  test('the version is the one of pubspec.yaml, and the news are not of a version to come', () {
    final pubspec = File('pubspec.yaml').readAsStringSync().replaceAll('\r', '');
    expect(pubspec, contains('\nversion: ${AppInfo.version}+'));
    expect(compareVersions(WhatsNew.version, AppInfo.version), lessThanOrEqualTo(0));
  });

  test('versions are compared by number', () {
    expect(compareVersions('1.10.0', '1.9.9'), 1);
    expect(compareVersions('1.2', '1.2.0'), 0);
    expect(compareVersions('1.2.3', '1.3'), -1);
  });

  group('the file', () {
    UpdateNotice? read(Object? entry) => UpdateNotice.parse(jsonEncode({UpdateConfig.key: entry}), UpdateConfig.key);
    final now = DateTime(2027, 5, 20);

    test('broken, foreign or without a version: nothing', () {
      for (final bad in ['', '<html>', '[]', '{}']) {
        expect(UpdateNotice.parse(bad, UpdateConfig.key), isNull, reason: bad);
      }
      for (final bad in [
        null,
        [],
        {},
        {'latest': 3},
        {'latest': 'new'},
      ]) {
        expect(read(bad), isNull, reason: '$bad');
      }
    });

    test('a mistake in it never forces anyone', () {
      for (final bad in [
        {'latest': '1.4.0', 'minimum': '1.5.0'}, // no version would do
        {'latest': '1.4.0', 'minimum': 'all'},
        {'latest': '1.4.0', 'minimum': '1.4.0', 'from': 'June'},
        {'latest': '1.4.0', 'minimum': '1.4.0', 'from': 5},
      ]) {
        final notice = read(bad)!;
        expect(notice.requires('1.0.0', now), isFalse, reason: '$bad');
        expect(notice.isNewerThan('1.0.0'), isTrue, reason: '$bad');
      }
    });

    test('first a friendly offer, then a count of days, then it has to be', () {
      final notice = read({'latest': '1.5.0', 'minimum': '1.4.0', 'from': '2027-06-01'})!;
      expect(notice.daysLeft('1.3.0', now), 12);
      expect(notice.daysLeft('1.3.0', DateTime(2027, 5, 31, 23)), 1);
      expect(notice.requires('1.3.0', DateTime(2027, 5, 31, 23)), isFalse);
      expect(notice.requires('1.3.0', DateTime(2027, 6, 1)), isTrue);
      expect(notice.daysLeft('1.3.0', DateTime(2027, 6, 1)), isNull);
      // New enough: only offered, for ever.
      expect(notice.daysLeft('1.4.0', now), isNull);
      expect(notice.requires('1.4.0', DateTime(2028)), isFalse);
      expect(notice.isNewerThan('1.4.0'), isTrue);
    });
  });

  test('an app from Telegram hears of it from the website, and is led to Google Play', () async {
    final store = _Store();
    final (state, c) = await start(_Site(_file()), store: store);
    expect((state.stage, state.required), (UpdateStage.offered, false));
    await c.read(updatesProvider.notifier).update();
    expect(store.pages, 1);
  });

  test('up to date, offline, or a broken file: nothing', () async {
    for (final file in [_file(latest: AppInfo.version), _file(latest: '1.0.0'), null, '<html>']) {
      expect((await start(_Site(file))).$1.stage, UpdateStage.none, reason: file);
    }
  });

  test('from Play, the website alone offers nothing that Play does not have for this phone yet', () async {
    final file = _file(minimum: '9.0.0');
    expect((await start(_Site(file), store: _Store(fromPlay: true, play: _nothing))).$1.stage, UpdateStage.none);
    expect((await start(_Site(file), store: _Store(fromPlay: true))).$1.stage, UpdateStage.none);
    expect((await start(_Site(file), store: _Store(fromPlay: true, play: _newer))).$1.required, isTrue);
  });

  test('from Play it downloads inside the app, then restarts; refused, it is offered again', () async {
    final store = _Store(fromPlay: true, play: _newer);
    final (state, c) = await start(_Site(null), store: store);
    expect(state.stage, UpdateStage.offered); // Play alone is enough
    final updates = c.read(updatesProvider.notifier);
    store.downloads = false;
    await updates.update();
    expect(c.read(updatesProvider).stage, UpdateStage.offered);
    store.downloads = true;
    final done = updates.update();
    await pumpEventQueue(times: 1);
    await done;
    expect(c.read(updatesProvider).stage, UpdateStage.ready);
    await updates.update();
    expect((store.restarts, store.pages), (1, 0));
  });

  test('downloaded before: ready at the next start', () async {
    final store = _Store(fromPlay: true, play: (newer: false, inside: false, downloaded: true));
    expect((await start(_Site(null), store: store)).$1.stage, UpdateStage.ready);
  });

  test('too old: nothing else, but without internet the app opens as always', () async {
    final prefs = _Prefs(), site = _Site(_file(minimum: '9.0.0'));
    expect((await start(site, prefs: prefs)).$1.required, isTrue);
    site.file = null;
    final (offline, _) = await start(site, prefs: prefs);
    expect((offline.stage, offline.required), (UpdateStage.offered, false));
    // Back online it is asked at once, not half a day later.
    site.file = _file(minimum: '9.0.0');
    expect((await start(site, prefs: prefs)).$1.required, isTrue);
    // And the website can take it back.
    site.file = _file();
    expect((await start(site, prefs: prefs)).$1.required, isFalse);
  });

  test('a lesson that plays is not interrupted', () async {
    audio.playing = true;
    final (state, _) = await start(_Site(_file(minimum: '9.0.0')));
    expect((state.stage, state.required), (UpdateStage.offered, false));
  });

  test('the day counts by the clock of the website, not by a wrong one of the phone', () async {
    final day = DateTime.now().add(const Duration(days: 30)).toIso8601String();
    final file = _file(minimum: '9.0.0', from: day);
    expect((await start(_Site(file))).$1.required, isFalse);
    expect((await start(_Site(file))).$1.daysLeft, 30);
    final later = DateTime.now().add(const Duration(days: 31)).toUtc();
    expect((await start(_Site(file, date: later))).$1.required, isTrue);
  });

  test('the website is asked twice a day at most', () async {
    final prefs = _Prefs(), site = _Site(_file());
    await start(site, prefs: prefs);
    final (again, c) = await start(site, prefs: prefs);
    expect((again.stage, site.asked), (UpdateStage.offered, 1)); // remembered
    await c.read(updatesProvider.notifier).check();
    expect(site.asked, 1);
    prefs.all['updates.checked.v1'] = DateTime.now().subtract(const Duration(hours: 13)).millisecondsSinceEpoch;
    await start(site, prefs: prefs);
    expect(site.asked, 2);
  });

  test('"not now" is heard for three days, unless a day is set', () async {
    final prefs = _Prefs(), site = _Site(_file());
    final (_, c) = await start(site, prefs: prefs);
    c.read(updatesProvider.notifier).later();
    expect(c.read(updatesProvider).stage, UpdateStage.none);
    expect((await start(site, prefs: prefs)).$1.stage, UpdateStage.none);
    final day = DateTime.now().add(const Duration(days: 5)).toIso8601String();
    prefs.all.remove('updates.checked.v1');
    expect(
      (await start(
        _Site(_file(minimum: '9.0.0', from: day)),
        prefs: prefs,
      )).$1.stage,
      UpdateStage.offered,
    );
    prefs.all['updates.later.v1'] = DateTime.now().millisecondsSinceEpoch - 1;
    expect((await start(site, prefs: prefs)).$1.stage, UpdateStage.offered);
  });

  group('on the screen', () {
    Future<void> open(WidgetTester tester, _Site site, {_Prefs? prefs, _Store? store, bool news = false}) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...overrides(prefs ?? _Prefs(), store ?? _Store(), site),
            playerProvider.overrideWith(_Player.new),
            downloadsProvider.overrideWith(_NoDownloads.new),
            playbackStateProvider.overrideWith((ref) => const Stream.empty()),
            positionProvider.overrideWith((ref) => const Stream.empty()),
          ],
          child: RiyadApp(news: news),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      // The answer, the card coming in, the card at rest.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
    }

    testWidgets('one card: update, then restart', (tester) async {
      final store = _Store(fromPlay: true, play: _newer);
      await open(tester, _Site(_file()), store: store);
      await tester.tap(find.text('አዘምን'));
      await tester.pump();
      await tester.pump();
      expect(find.text('አዲሱ እትም ዝግጁ ነው'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
      await tester.tap(find.text('እንደገና ክፈት'));
      await tester.pump();
      expect((store.restarts, store.pages), (1, 0));
    });

    testWidgets('a phone that cannot update inside the app is led to the Play Store', (tester) async {
      final store = _Store(fromPlay: true, play: (newer: true, inside: false, downloaded: false));
      await open(tester, _Site(null), store: store);
      await tester.tap(find.text('አዘምን'));
      await tester.pump();
      expect(store.pages, 1);
      expect(find.text('አዲስ እትም ወጥቷል'), findsOneWidget);
    });

    testWidgets('the cross puts the card away', (tester) async {
      await open(tester, _Site(_file()));
      expect(find.text('አዲስ እትም ወጥቷል'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('አዲስ እትም ወጥቷል'), findsNothing);
    });

    testWidgets('too old: the whole app is behind one page with one button', (tester) async {
      final store = _Store();
      await open(tester, _Site(_file(minimum: '9.0.0')), store: store);
      expect(find.text('ለመቀጠል መተግበሪያውን ያዘምኑ'), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(store.pages, 1);
    });

    testWidgets('what is new is shown once after an update', (tester) async {
      final prefs = _Prefs({'progress.last.v1': 1});
      expect(WhatsNew.due(prefs), isTrue);
      await open(tester, _Site(null), prefs: prefs, news: true);
      expect(find.text('ምን አዲስ ነገር አለ?'), findsOneWidget);
      expect(WhatsNew.due(prefs), isFalse);
      await tester.tap(find.text('እሺ'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('ምን አዲስ ነገር አለ?'), findsNothing);
    });

    test('someone new to the app is not told what is new', () {
      final prefs = _Prefs();
      expect(WhatsNew.due(prefs), isFalse);
      prefs.all['progress.last.v1'] = 1;
      expect(WhatsNew.due(prefs), isFalse);
    });
  });
}
