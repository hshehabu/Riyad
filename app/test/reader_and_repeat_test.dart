import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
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
import 'package:riyad/features/player/presentation/widgets/player_panel.dart';
import 'package:riyad/features/player/presentation/widgets/scan_page.dart';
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
  final starts = <Duration>[];

  /// What the lock screen says.
  String? shown;

  /// Loading waits for it.
  Completer<void>? gate;
  @override
  bool playing = false;
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<PlaybackState> get stateStream => states.stream;
  final cutOffs = StreamController<Duration>.broadcast(sync: true);
  @override
  Stream<Duration> get cutOffStream => cutOffs.stream;
  @override
  Duration get position => const Duration(minutes: 40);
  @override
  Duration? get duration => const Duration(minutes: 40);
  @override
  Future<void> load(AudioTrack track, {Duration start = Duration.zero}) async {
    await gate?.future;
    log.add('load ${track.id}');
    shown = '${track.title} | ${track.subtitle}';
    starts.add(start);
  }

  @override
  Future<void> play() async => playing = true;
  @override
  Future<void> pause() async {
    playing = false;
    log.add('pause');
  }

  @override
  Future<void> stop() async => playing = false;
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
    Future<(ProviderContainer, _Audio)> playing(
      LessonRepeat mode,
      Lesson lesson, [
      StudyMode study = StudyMode.audio,
    ]) async {
      final audio = _Audio();
      final c = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(
            _Prefs()
              ..values['settings.repeat.v1'] = mode.name
              ..values['settings.mode.v1'] = study.name,
          ),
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

    test('a pause while the next one loads is kept', () async {
      final (c, audio) = await playing(LessonRepeat.all, first);
      audio.states.add(const PlaybackState(playing: true, phase: PlaybackPhase.ready));
      audio.gate = Completer();
      final opening = c.read(playerProvider.notifier).open(first);
      audio
        ..playing = false
        ..states.add(const PlaybackState(playing: false, phase: PlaybackPhase.loading));
      audio.gate!.complete();
      await opening;
      expect(audio.playing, isFalse);
    });

    test('a tap while the first one loads means: do not start', () async {
      final (c, audio) = await playing(LessonRepeat.all, first);
      final player = c.read(playerProvider.notifier);
      await player.close();
      audio
        ..playing = false
        ..gate = Completer();
      final opening = player.open(first);
      expect(c.read(playerProvider).starts, isTrue);
      await player.togglePlay();
      expect(c.read(playerProvider).starts, isFalse);
      audio.gate!.complete();
      await opening;
      expect(audio.playing, isFalse);
      await player.togglePlay();
      expect(audio.playing, isTrue);
    });

    test('cut off in the middle: it says so, and play tries again at that place', () async {
      final (c, audio) = await playing(LessonRepeat.off, first);
      final player = c.read(playerProvider.notifier);
      audio
        ..playing = false
        ..cutOffs.add(const Duration(minutes: 20));
      expect(c.read(playerProvider).failed, isTrue);
      expect(c.read(playerProvider).lesson, first);
      await player.togglePlay();
      expect(c.read(playerProvider).failed, isFalse);
      expect(audio.starts.last, const Duration(minutes: 20));
      expect(audio.playing, isTrue);

      // A place chosen while there is no connection counts too.
      audio.cutOffs.add(const Duration(minutes: 20));
      await player.seekTo(const Duration(minutes: 5));
      await player.retry();
      expect(audio.starts.last, const Duration(minutes: 5));
    });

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

    test('with the kitab it stops, whatever was chosen for listening', () async {
      final (_, audio) = await playing(LessonRepeat.one, first, StudyMode.kitab);
      expect(audio.log, ['pause']);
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

    // Opening the lesson starts nothing: the panel waits for play, and nothing is loaded.
    final container = ProviderScope.containerOf(tester.element(find.byType(LessonPage)));
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    expect(find.text('Page 40'), findsOneWidget);
    expect(find.byType(PlayerPanel), findsOneWidget);
    expect(container.read(playerProvider).lesson, isNull);
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await settle();
    expect(container.read(playerProvider).lesson, first);

    // Four pages: swiping on stops at the last one. The book runs from right to left.
    expect(find.text('Page 40'), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await tester.fling(find.byType(KitabView), const Offset(300, 0), 1200);
      await settle(8);
    }
    expect(find.text('Page 43'), findsOneWidget);

    // As fingers really move: each step after 16 ms. Back to the right one with the same the other way.
    Future<void> swipe(List<Offset> steps, {int wait = 0}) async {
      final finger = await tester.startGesture(const Offset(160, 260));
      var time = Duration.zero;
      for (final step in steps) {
        await tester.pump(const Duration(milliseconds: 16));
        await finger.moveBy(step, timeStamp: time += const Duration(milliseconds: 16));
      }
      if (wait > 0) await tester.pump(Duration(milliseconds: wait));
      await finger.up(timeStamp: time + Duration(milliseconds: wait));
      await settle(8);
    }

    final wrong = <String>[];
    var at = 43;
    for (final (name, steps, wait) in [
      ('a quick flick, far in one step', const [Offset(9, 1), Offset(48, 3), Offset(50, 3)], 0),
      (
        'a thumb that begins downwards',
        const [Offset(6, 16), Offset(9, 18), Offset(30, 12), Offset(45, 6), Offset(40, 0)],
        0,
      ),
      ('slowly a third of the way, then let go', [for (var i = 0; i < 22; i++) const Offset(5, 0)], 200),
    ]) {
      for (final way in [-1, 1]) {
        await swipe([for (final s in steps) Offset(s.dx * way, s.dy)], wait: wait);
        if (find.text('Page ${at + way}').evaluate().isEmpty) {
          wrong.add('$name, way $way');
        } else {
          at += way;
        }
      }
    }
    // Hardly moved, or begun and taken back: the page stays.
    await swipe([for (var i = 0; i < 9; i++) const Offset(-5, 0)], wait: 200);
    if (find.text('Page $at').evaluate().isEmpty) wrong.add('hardly moved');
    expect(wrong, isEmpty);
    while (at < 43) {
      await tester.fling(find.byType(KitabView), const Offset(300, 0), 1200);
      await settle(8);
      at++;
    }

    await tester.tap(find.byType(FullKitabCover));
    await settle(14);
    expect(find.byType(KitabReaderPage), findsOneWidget);
    final reader = find.descendant(of: find.byType(KitabReaderPage), matching: find.byType(PageSlider));
    expect(find.descendant(of: reader, matching: find.text('43')), findsOneWidget);

    // Dragging the slider changes the page itself; letting go leaves the kitab there.
    final slider = tester.getRect(find.descendant(of: reader, matching: find.byType(Slider)));
    final scrub = find.descendant(of: find.byType(PageScrub), matching: find.byType(RawImage));
    expect(scrub, findsNothing);
    final drag = await tester.startGesture(slider.center + const Offset(40, 0));
    await drag.moveTo(slider.center);
    await settle(12);
    expect(scrub, findsOneWidget);
    if (autoUpdateGoldenFiles) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/reader.png'));
    final shown = tester.widget<PageScrub>(find.byType(PageScrub)).target.value!;
    await drag.up();
    await settle();
    expect(scrub, findsNothing);
    expect(find.descendant(of: reader, matching: find.text('$shown')), findsOneWidget);
    expect(prefs.values['reader.page.v1'], shown);
    expect(shown, greaterThan(50));

    // A double tap goes closer, a drag then moves the page, another one goes back.
    final paper = find.descendant(of: find.byType(KitabReaderPage), matching: find.byType(PdfPageView));
    final whole = tester.getRect(paper);
    Future<void> doubleTap() async {
      await tester.tapAt(const Offset(160, 300));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(const Offset(160, 300));
      await settle();
    }

    await doubleTap();
    final close = tester.getRect(paper);
    expect(close.width, closeTo(whole.width * ScanPage.doubleTapZoom, 1));
    await tester.dragFrom(const Offset(160, 300), const Offset(60, 40));
    await settle();
    expect(tester.getRect(paper).left, greaterThan(close.left + 30));
    expect(find.descendant(of: reader, matching: find.text('$shown')), findsOneWidget); // the same page
    if (autoUpdateGoldenFiles) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/zoomed.png'));
    await doubleTap();
    expect(tester.getRect(paper), whole);

    // Two fingers.
    final one = await tester.startGesture(const Offset(140, 300), pointer: 11);
    final two = await tester.startGesture(const Offset(180, 300), pointer: 12);
    for (var i = 0; i < 4; i++) {
      await one.moveBy(const Offset(-10, 0));
      await two.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await one.up();
    await two.up();
    await settle();
    expect(tester.getRect(paper).width, greaterThan(whole.width * 1.8));
    await doubleTap();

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

    // A lesson that starts low on its page: on its side the page opens at the line, also when the
    // phone is turned with the page open; upright the whole page is seen.
    tester.view.physicalSize = const Size(1300, 640);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OrientationBuilder(
          builder: (_, turned) => Scaffold(
            body: KitabView(
              startPage: 41,
              startLine: (top: .6, bottom: .64),
              focus: kAlwaysDismissedAnimation,
              fitWidth: turned == Orientation.landscape,
            ),
          ),
        ),
      ),
    );
    await settle();
    double line() {
      final page = tester.getRect(find.byType(PdfPageView));
      return page.top + page.height * .6;
    }

    expect(line(), inInclusiveRange(20, 160));
    tester.view.physicalSize = const Size(640, 1300);
    await settle();
    expect(tester.getRect(find.byType(PdfPageView)).top, greaterThanOrEqualTo(0));
    tester.view.physicalSize = const Size(1300, 640);
    await settle();
    expect(line(), inInclusiveRange(20, 160));
    expect(tester.takeException(), isNull);
  });

  test('the lock screen speaks the language of the app', () async {
    for (final (code, says) in [
      ('am', 'ክፍል ${first.number}'),
      ('ar', 'الدرس ${first.number}'),
      ('en', 'Lesson ${first.number}'),
    ]) {
      final audio = _Audio();
      final c = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(_Prefs()),
          lessonsProvider.overrideWith((ref) async => lessons),
          audioPlayerRepositoryProvider.overrideWithValue(audio),
          downloadsProvider.overrideWith(_NoDownloads.new),
        ],
      );
      addTearDown(c.dispose);
      c.read(settingsProvider.notifier).setLanguage(code);
      await c.read(playerProvider.notifier).open(first);
      expect(audio.shown, startsWith(says));
      expect(audio.shown, endsWith(lookupAppLocalizations(Locale(code)).teacher));
    }
  });
}
