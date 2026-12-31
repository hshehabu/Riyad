import 'dart:io';

import 'package:riyad/app/theme/app_theme.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/lessons/presentation/pages/home_page.dart';
import 'package:riyad/features/lessons/presentation/pages/kitab_page.dart';
import 'package:riyad/features/lessons/presentation/providers/lessons_providers.dart';
import 'package:riyad/features/lessons/presentation/widgets/continue_card.dart';
import 'package:riyad/features/lessons/presentation/widgets/kitab_tile.dart';
import 'package:riyad/features/lessons/presentation/widgets/lesson_tile.dart';
import 'package:riyad/features/player/domain/entities/playback.dart';
import 'package:riyad/features/player/presentation/player_providers.dart';
import 'package:riyad/features/player/presentation/widgets/mini_player.dart';
import 'package:riyad/features/progress/domain/entities/listening_progress.dart';
import 'package:riyad/features/progress/presentation/progress_providers.dart';
import 'package:riyad/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoPreferences implements SharedPreferencesWithCache {
  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

class _Player extends PlayerController {
  _Player(this.playing);

  final bool playing;

  @override
  NowPlaying build() => NowPlaying(lesson: playing ? ref.watch(lessonsProvider).value?.first : null);
}

class _NoDownloads extends DownloadsController {
  @override
  Future<Map<int, DownloadStatus>> build() async => {};
}

class _Progress extends ProgressController {
  @override
  ListeningProgress build() => const ListeningProgress(lastLesson: 5);
}

/// The last row of a list scrolled to its end must be fully visible: above the phone's
/// navigation buttons, and above the mini player when there is one.
void main() {
  // Rows are laid out for the app's own typefaces.
  setUpAll(() async {
    for (final (family, files) in const [
      ('Amiri', ['Amiri-Bold.ttf', 'Amiri-Regular.ttf']),
      (
        'NotoSansEthiopic',
        ['NotoSansEthiopic-Bold.ttf', 'NotoSansEthiopic-Medium.ttf', 'NotoSansEthiopic-Regular.ttf'],
      ),
      ('Tajawal', ['Tajawal-Bold.ttf', 'Tajawal-Medium.ttf', 'Tajawal-Regular.ttf']),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(File('assets/fonts/ui/$f').readAsBytes().then(ByteData.sublistView));
      }
      await loader.load();
    }
    // The phone's own font, for Latin letters and digits.
    final cache = '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts';
    final roboto = FontLoader('sans-serif');
    for (final f in const ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
      roboto.addFont(File('$cache/$f').readAsBytes().then(ByteData.sublistView));
    }
    await roboto.load();
  });

  for (final (phone, bar) in [('buttons', 48.0), ('gestures', 16.0), ('no bar', 0.0)]) {
    for (final playing in [false, true]) {
      testWidgets('last row is clear of the bottom: $phone${playing ? ', playing' : ''}', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 780);
        tester.view.padding = tester.view.viewPadding = FakeViewPadding(top: 24, bottom: bar);
        addTearDown(tester.view.reset);

        for (final (page, row) in [
          (const HomePage(), find.byType(KitabTile)),
          (const KitabPage(kitab: 1), find.byType(LessonTile)),
        ]) {
          rootBundle.clear();
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              overrides: [
                preferencesProvider.overrideWithValue(_NoPreferences()),
                playerProvider.overrideWith(() => _Player(playing)),
                downloadsProvider.overrideWith(_NoDownloads.new),
                progressProvider.overrideWith(_Progress.new),
                playbackStateProvider.overrideWith((ref) => const Stream.empty()),
                positionProvider.overrideWith((ref) => const Stream.empty()),
              ],
              child: MaterialApp(
                theme: AppTheme.light(arabic: true),
                locale: const Locale('ar'), // short labels: the switch uses the phone's font, drawn extra wide in tests
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: page,
              ),
            ),
          );
          for (var i = 0; i < 6; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
            await tester.pump(const Duration(milliseconds: 200));
          }
          final list = tester.state<ScrollableState>(
            find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first,
          );
          if (page is HomePage) {
            // The card shows the lesson in the player; the bar comes once the card is out of sight.
            expect(find.byType(ContinueCard), findsOneWidget);
            expect(find.byType(MiniPlayer), findsNothing);
          }
          for (var i = 0; i < 8; i++) {
            list.position.jumpTo(list.position.maxScrollExtent);
            await tester.pump();
          }
          final limit = playing ? tester.getTopLeft(find.byType(MiniPlayer)).dy : 780 - bar;
          expect(tester.getBottomLeft(row.last).dy, lessThanOrEqualTo(limit));
          expect(find.byType(MiniPlayer), playing ? findsOneWidget : findsNothing);
        }
      });
    }
  }
}
