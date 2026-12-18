import 'dart:ui' as ui;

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
import 'package:riyad/features/player/presentation/pages/lesson_page.dart';
import 'package:riyad/features/player/presentation/player_providers.dart';
import 'package:riyad/features/player/presentation/widgets/kitab_view.dart';
import 'package:riyad/features/player/presentation/widgets/player_panel.dart';
import 'package:riyad/l10n/gen/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

Lesson _lesson(int n, int page) => Lesson(
  number: n,
  audioFile: '$n.mp4',
  duration: const Duration(minutes: 40),
  sizeBytes: 100,
  startPage: page,
  startPageVerified: false,
  babs: const [1],
);

final _before = _lesson(1, 40), _opened = _lesson(2, 90);

/// Another lesson is playing when the page opens; the player moves on a little later.
class _Player extends PlayerController {
  @override
  NowPlaying build() => NowPlaying(lesson: _before);

  @override
  Future<void> open(Lesson lesson, {bool autoplay = true}) async => state = NowPlaying(lesson: lesson);
}

/// Nothing saved: every read answers null.
class _NoPreferences implements SharedPreferencesWithCache {
  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

class _Silent extends Fake implements AudioPlayerRepository {
  @override
  Duration get position => Duration.zero;
  @override
  Duration? get duration => null;
  @override
  bool get playing => false;
}

class _NoDownloads extends DownloadsController {
  @override
  Future<Map<int, DownloadStatus>> build() async => {};
}

/// Uses the real kitab, frame by frame: the drawn page must never go blank, be redrawn
/// or jump while focus mode opens and closes.
void main() {
  testWidgets('opening a dars and focus mode never blink', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => '.dart_tool',
    );
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    // Opened ahead of time, as main() does after the home page.
    await tester.runAsync(() async {
      warmUpKitab();
      final opened = kitabDocument.resolveListenable();
      while (opened.document == null) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });

    for (final size in const [Size(800, 1700), Size(1700, 800)]) {
      void systemBars(bool shown) => tester.view
        ..padding = shown ? const FakeViewPadding(top: 60, bottom: 40) : FakeViewPadding.zero
        ..viewPadding = shown ? const FakeViewPadding(top: 60, bottom: 40) : FakeViewPadding.zero;
      tester.view.physicalSize = size;
      systemBars(true);

      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(size),
          overrides: [
            preferencesProvider.overrideWithValue(_NoPreferences()),
            lessonsProvider.overrideWith((ref) async => [_before, _opened]),
            audioPlayerRepositoryProvider.overrideWithValue(_Silent()),
            playerProvider.overrideWith(_Player.new),
            downloadsProvider.overrideWith(_NoDownloads.new),
            playbackStateProvider.overrideWith((ref) => const Stream.empty()),
            positionProvider.overrideWith((ref) => const Stream.empty()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const LessonPage(lessonNumber: 2),
          ),
        ),
      );

      final scan = find.descendant(of: find.byType(KitabView), matching: find.byType(RawImage));
      ui.Image? drawn() {
        final images = tester.widgetList<RawImage>(scan);
        return images.isEmpty ? null : images.first.image;
      }

      // Opening: no spinner, and never the page of the lesson that was playing.
      for (var i = 0; i < 200 && drawn() == null; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.byWidgetPredicate((w) => w is CircularProgressIndicator && w.value == null), findsNothing);
        final kitab = find.byType(KitabView);
        if (kitab.evaluate().isNotEmpty) expect(tester.widget<KitabView>(kitab).startPage, 90);
      }
      final image = drawn();
      expect(image, isNotNull);

      Rect page() => tester.getRect(scan.first);
      final normal = page();
      final panel = tester.getRect(find.byType(PlayerPanel));
      expect(panel.bottom, size.height / 2);

      for (final open in [true, false]) {
        await tester.tapAt(Offset(size.width / 4, size.height / 4));
        var last = page();
        for (var i = 0; i < 50; i++) {
          if (i == 22) systemBars(!open); // Android hides / shows them a moment later
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
          await tester.pump(const Duration(milliseconds: 16));
          expect(identical(drawn(), image), isTrue, reason: 'redrawn: $size open=$open frame=$i');
          final now = page();
          expect((now.top - last.top).abs(), lessThan(22), reason: 'jump: $size open=$open frame=$i');
          expect((now.width - last.width).abs(), lessThan(22), reason: 'jump: $size open=$open frame=$i');
          last = now;
        }
        if (open) {
          expect(last.width, closeTo(size.width / 2, 0.5));
        } else {
          expect(last, normal);
        }
      }
    }
  });
}
