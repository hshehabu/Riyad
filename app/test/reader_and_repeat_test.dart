import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/app/theme/app_theme.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:riyad/features/lessons/presentation/providers/lessons_providers.dart';
import 'package:riyad/features/player/domain/entities/playback.dart';
import 'package:riyad/features/player/domain/repositories/audio_player_repository.dart';
import 'package:riyad/features/player/presentation/pages/kitab_reader_page.dart';
import 'package:riyad/features/player/presentation/pages/lesson_page.dart';
import 'package:riyad/features/player/presentation/player_providers.dart';
import 'package:riyad/features/player/presentation/widgets/full_kitab_cover.dart';
import 'package:riyad/features/player/presentation/widgets/kitab_view.dart';
import 'package:riyad/features/player/presentation/widgets/page_slider.dart';
import 'package:riyad/features/settings/domain/entities/app_settings.dart';
import 'package:riyad/features/settings/presentation/settings_providers.dart';
import 'package:riyad/l10n/gen/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Prefs extends Fake implements SharedPreferencesWithCache {
  final values = <String, Object>{};
  @override
  bool? getBool(String key) => values[key] as bool?;
  @override
  Future<void> setBool(String key, bool value) async => values[key] = value;
  @override
  int? getInt(String key) => values[key] as int?;
  @override
  double? getDouble(String key) => values[key] as double?;
  @override
  String? getString(String key) => values[key] as String?;
  @override
  List<String>? getStringList(String key) => values[key] as List<String>?;
  @override
  Future<void> setInt(String key, int value) async => values[key] = value;
  @override
  Future<void> setDouble(String key, double value) async => values[key] = value;
  @override
  Future<void> setString(String key, String value) async => values[key] = value;
  @override
  Future<void> setStringList(String key, List<String> value) async => values[key] = value;
  @override
  Future<void> remove(String key) async => values.remove(key);
}

class _Audio extends Fake implements AudioPlayerRepository {
  final states = StreamController<PlaybackState>.broadcast(sync: true);
  final log = <String>[];
  @override
  bool playing = false;
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<PlaybackState> get stateStream => states.stream;
  @override
  Duration get position => const Duration(minutes: 40);
  @override
  Duration? get duration => const Duration(minutes: 40);
  @override
  Future<void> load(AudioTrack track, {Duration start = Duration.zero}) async => log.add('load ${track.id}');
  @override
  Future<void> play() async => playing = true;
  @override
  Future<void> pause() async {
    playing = false;
    log.add('pause');
  }

  @override
  Future<void> seek(Duration to) async => log.add('seek ${to.inSeconds}');
  @override
  Future<void> setSpeed(double speed) async {}

  void end() => states.add(const PlaybackState(playing: true, phase: PlaybackPhase.completed));
}

class _NoDownloads extends DownloadsController {
  @override
  Future<Map<int, DownloadStatus>> build() async => {};
}

Lesson _lesson(int n, int page, int last) => Lesson(
  number: n,
  audioFile: '$n.mp4',
  duration: const Duration(minutes: 40),
  sizeBytes: 100,
  startPage: page,
  firstPage: page,
  startPageVerified: true,
  babs: const [1],
  lastPage: last,
);

void main() {
  final lessons = [_lesson(1, 40, 43), _lesson(2, 43, 50)];
  final first = lessons[0], second = lessons[1];

  group('when a lesson ends', () {
    Future<(ProviderContainer, _Audio)> playing(LessonRepeat mode, Lesson lesson) async {
      final audio = _Audio();
      final c = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(_Prefs()..values['settings.repeat.v1'] = mode.name),
          lessonsProvider.overrideWith((ref) async => lessons),
          audioPlayerRepositoryProvider.overrideWithValue(audio),
          downloadsProvider.overrideWith(_NoDownloads.new),
        ],
      );
      addTearDown(c.dispose);
      await c.read(lessonsProvider.future);
      await c.read(playerProvider.notifier).open(lesson);
      audio.log.clear();
      audio.end();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      return (c, audio);
    }

    test('off: it stops', () async {
      final (c, audio) = await playing(LessonRepeat.off, first);
      expect(audio.log, ['pause']);
      expect(c.read(playerProvider).lesson, first);
    });

    test('one: it starts again', () async {
      final (_, audio) = await playing(LessonRepeat.one, first);
      expect(audio.log, ['seek 0']);
      expect(audio.playing, isTrue);
    });

    test('all: the next one plays, and after the last the first', () async {
      final (c, audio) = await playing(LessonRepeat.all, first);
      expect(audio.log, ['load ${second.number}']);
      expect(c.read(playerProvider).lesson, second);
      final (c2, audio2) = await playing(LessonRepeat.all, second);
      expect(audio2.log, ['load ${first.number}']);
      expect(c2.read(playerProvider).lesson, first);
    });

    test('the button goes off, all, one, off and is remembered', () {
      final prefs = _Prefs();
      final c = ProviderContainer(overrides: [preferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      final seen = <LessonRepeat>[];
      for (var i = 0; i < 3; i++) {
        c.read(settingsProvider.notifier).nextRepeat();
        seen.add(c.read(settingsProvider).repeat);
      }
      expect(seen, [LessonRepeat.all, LessonRepeat.one, LessonRepeat.off]);
    });
  });

  testWidgets('a lesson shows only its pages; the cover opens the full kitab', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => '.dart_tool',
    );
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(640, 1300);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      warmUpKitab();
      final opened = kitabDocument.resolveListenable();
      while (opened.document == null) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    Future<void> settle([int frames = 10]) async {
      for (var i = 0; i < frames; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    final prefs = _Prefs();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          lessonsProvider.overrideWith((ref) async => lessons),
          audioPlayerRepositoryProvider.overrideWithValue(_Audio()),
          downloadsProvider.overrideWith(_NoDownloads.new),
          positionProvider.overrideWith((ref) => const Stream.empty()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LessonPage(lessonNumber: first.number),
        ),
      ),
    );
    await settle();

    // Four pages: swiping on stops at the last one. The book runs from right to left.
    expect(find.text('Page 40'), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await tester.fling(find.byType(KitabView), const Offset(300, 0), 1200);
      await settle(8);
    }
    expect(find.text('Page 43'), findsOneWidget);

    await tester.tap(find.byType(FullKitabCover));
    await settle(14);
    expect(find.byType(KitabReaderPage), findsOneWidget);
    final reader = find.descendant(of: find.byType(KitabReaderPage), matching: find.byType(PageSlider));
    expect(find.descendant(of: reader, matching: find.text('43')), findsOneWidget);

    // Dragging the slider shows the page it would go to; letting go moves there.
    final slider = tester.getRect(find.descendant(of: reader, matching: find.byType(Slider)));
    double opacity() => tester
        .widget<AnimatedOpacity>(find.descendant(of: find.byType(PagePreview), matching: find.byType(AnimatedOpacity)))
        .opacity;
    expect(opacity(), 0);
    final drag = await tester.startGesture(slider.center + const Offset(40, 0));
    await drag.moveTo(slider.center);
    await settle(12);
    expect(opacity(), 1);
    expect(find.descendant(of: find.byType(PagePreview), matching: find.byType(RawImage)), findsOneWidget);
    if (autoUpdateGoldenFiles) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/reader.png'));
    final shown = tester.widget<PagePreview>(find.byType(PagePreview)).target.value!;
    await drag.up();
    await settle();
    expect(opacity(), 0);
    expect(find.descendant(of: reader, matching: find.text('$shown')), findsOneWidget);
    expect(prefs.values['reader.page.v1'], shown);
    expect(shown, greaterThan(50));

    // Tapping the page hides the bars; back brings them back, then returns to the lesson.
    await tester.tapAt(const Offset(160, 300));
    await settle();
    expect(tester.getSize(find.ancestor(of: reader, matching: find.byType(ClipRect)).first).height, 0);
    await tester.binding.handlePopRoute();
    await settle();
    expect(find.byType(KitabReaderPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(14);
    expect(find.byType(KitabReaderPage), findsNothing);
    expect(find.text('Page 43'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
