import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/app/theme/app_theme.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/core/utils/ethiopian_time.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:riyad/features/lessons/presentation/providers/lessons_providers.dart';
import 'package:riyad/features/player/domain/entities/playback.dart';
import 'package:riyad/features/player/presentation/pages/audio_page.dart';
import 'package:riyad/features/player/presentation/player_providers.dart';
import 'package:riyad/features/reminder/presentation/widgets/time_wheel.dart';
import 'package:riyad/features/study/presentation/study_providers.dart';
import 'package:riyad/l10n/gen/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoPreferences implements SharedPreferencesWithCache {
  @override
  Object? noSuchMethod(Invocation invocation) =>
      invocation.memberName.toString().contains('"set') ? Future<void>.value() : null;
}

class _NoDownloads extends DownloadsController {
  @override
  Future<Map<int, DownloadStatus>> build() async => {};
}

Lesson _lesson(int n) => Lesson(
  number: n,
  audioFile: '$n.mp4',
  duration: const Duration(minutes: 64),
  sizeBytes: 100,
  startPage: 40 + n,
  startPageVerified: false,
  babs: const [1],
  babName: 'الإخلاص وإحضار النية',
);
final _opened = <int>[];

class _Player extends PlayerController {
  @override
  NowPlaying build() => const NowPlaying();
  @override
  Future<void> open(Lesson lesson, {bool autoplay = true}) async {
    _opened.add(lesson.number);
    state = NowPlaying(lesson: lesson);
  }
}

void main() {
  setUpAll(() async {
    Future<ByteData> read(String f) async => ByteData.sublistView(await File(f).readAsBytes());
    for (final (family, files) in [
      ('Amiri', ['Amiri-Regular.ttf', 'Amiri-Bold.ttf']),
      ('Tajawal', ['Tajawal-Regular.ttf', 'Tajawal-Medium.ttf']),
      ('NotoSansEthiopic', ['NotoSansEthiopic-Regular.ttf', 'NotoSansEthiopic-Medium.ttf']),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(read('assets/fonts/ui/$f'));
      }
      await loader.load();
    }
  });

  Widget app(Widget home, {String language = 'am', ThemeData? theme}) => ProviderScope(
    overrides: [
      preferencesProvider.overrideWithValue(_NoPreferences()),
      lessonsProvider.overrideWith((ref) async => [_lesson(1), _lesson(2), _lesson(3)]),
      downloadsProvider.overrideWith(_NoDownloads.new),
      playerProvider.overrideWith(_Player.new),
      playbackStateProvider.overrideWith((ref) => const Stream.empty()),
      positionProvider.overrideWith((ref) => const Stream.empty()),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light(),
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 300));
    if (autoUpdateGoldenFiles) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
  }

  testWidgets('audio only: nothing starts before play; previous and next only turn the page', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    for (final (size, language) in [
      (const Size(412, 892), 'am'),
      (const Size(320, 568), 'ar'),
      (const Size(740, 360), 'en'),
    ]) {
      _opened.clear();
      tester.view.physicalSize = size * 2;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(const AudioPage(lessonNumber: 2), language: language));
      await tester.pump();
      await shot(tester, 'audio-$language');
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.tap(find.byIcon(Icons.skip_next_rounded));
      await tester.pump();
      expect(_opened, isEmpty);
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      expect(_opened, [3]);
    }
  });

  testWidgets('the lock card: one line and one thing to do', (tester) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(412, 892) * 2;
    addTearDown(tester.view.reset);
    var went = 0;
    await tester.pumpWidget(
      app(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showLockedSheet(context, lessonNumber: 5, at: _lesson(2), goOn: () => went++, settings: () {}),
              child: const Text('x'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('x'));
    await tester.pumpAndSettle();
    await shot(tester, 'locked');
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pumpAndSettle();
    expect(went, 1);
  });

  test('the Ethiopian clock', () {
    expect(
      [
        for (final (h, m) in [(16, 0), (4, 30), (6, 0), (7, 5), (12, 0), (18, 0), (20, 0), (0, 15)])
          EthiopianTime.format(h * 60 + m),
      ],
      ['10:00 ከሰዓት', '10:30 ሌሊት', '12:00 ጠዋት', '1:05 ጠዋት', '6:00 ከሰዓት', '12:00 ማታ', '2:00 ማታ', '6:15 ሌሊት'],
    );
  });

  testWidgets('the wheel keeps real time under the Ethiopian one', (tester) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(412, 400) * 2;
    addTearDown(tester.view.reset);
    var at = 17 * 60;
    await tester.pumpWidget(
      app(
        Scaffold(
          body: Center(
            child: SizedBox(
              height: 180,
              child: TimeWheel(minutes: at, onChanged: (v) => at = v),
            ),
          ),
        ),
      ),
    );
    await shot(tester, 'wheel');
    expect(find.text('ከሰዓት'), findsOneWidget);
    await tester.drag(find.text('11').first, const Offset(0, -45));
    await tester.pumpAndSettle();
    expect(at, 18 * 60);
    expect(find.text('ማታ'), findsOneWidget);
  });
}
