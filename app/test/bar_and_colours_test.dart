import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/app/theme/app_theme.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/core/theme/app_palette.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:riyad/features/lessons/presentation/providers/lessons_providers.dart';
import 'package:riyad/features/player/domain/entities/playback.dart';
import 'package:riyad/features/player/presentation/pages/kitab_reader_page.dart';
import 'package:riyad/features/player/presentation/player_providers.dart';
import 'package:riyad/features/player/presentation/widgets/kitab_view.dart';
import 'package:riyad/features/player/presentation/widgets/mini_player.dart';
import 'package:riyad/features/player/presentation/widgets/scan_colors.dart';
import 'package:riyad/features/player/presentation/widgets/scan_page.dart';
import 'package:riyad/l10n/gen/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoPreferences implements SharedPreferencesWithCache {
  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

class _NoDownloads extends DownloadsController {
  @override
  Future<Map<int, DownloadStatus>> build() async => {};
}

const _lesson = Lesson(
  number: 104,
  audioFile: '104.mp4',
  duration: Duration(minutes: 64),
  sizeBytes: 100,
  startPage: 40,
  startPageVerified: false,
  babs: [3],
);
final _asked = <String>[];

class _Player extends PlayerController {
  @override
  NowPlaying build() => const NowPlaying(lesson: _lesson);
  @override
  Future<void> skip(int direction) async => _asked.add('skip $direction');
  @override
  Future<void> togglePlay() async => _asked.add('toggle');
  @override
  Future<void> close() async {
    _asked.add('close');
    state = const NowPlaying();
  }
}

void main() {
  setUpAll(() async {
    Future<ByteData> read(String f) async => ByteData.sublistView(await File('assets/fonts/ui/$f').readAsBytes());
    await (FontLoader('Amiri')
          ..addFont(read('Amiri-Regular.ttf'))
          ..addFont(read('Amiri-Bold.ttf')))
        .load();
    await (FontLoader('Tajawal')
          ..addFont(read('Tajawal-Regular.ttf'))
          ..addFont(read('Tajawal-Medium.ttf')))
        .load();
  });

  Widget app(Widget home, ThemeData theme, String language, {double text = 1}) => ProviderScope(
    overrides: [
      preferencesProvider.overrideWithValue(_NoPreferences()),
      lessonsProvider.overrideWith((ref) async => const [_lesson]),
      downloadsProvider.overrideWith(_NoDownloads.new),
      playerProvider.overrideWith(_Player.new),
      playbackStateProvider.overrideWith((ref) => const Stream.empty()),
      positionProvider.overrideWith((ref) => const Stream.empty()),
    ],
    child: MaterialApp(
      theme: theme,
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: home,
    ),
  );

  testWidgets('the bar fits every phone, and its buttons and the swipe work', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    for (final (width, language, text) in [(320.0, 'am', 1.3), (360.0, 'ar', 1.0), (412.0, 'en', 1.0)]) {
      tester.view.physicalSize = Size(width, 700) * 2;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        app(
          const Scaffold(body: SizedBox(), bottomNavigationBar: MiniPlayer()),
          AppTheme.light(),
          language,
          text: text,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$width');
      _asked.clear();
      await tester.tap(find.byIcon(Icons.skip_previous_rounded));
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.tap(find.byIcon(Icons.skip_next_rounded));
      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(_asked, ['skip -1', 'toggle', 'skip 1', 'close']);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(const Scaffold(bottomNavigationBar: MiniPlayer()), AppTheme.light(), 'en'));
    await tester.pump();
    _asked.clear();
    await tester.fling(find.byType(MiniPlayer), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(_asked, ['close']);
  });

  testWidgets('the page takes the colours of the theme', (tester) async {
    Future<Color> shown(Color on, ThemeData theme) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: theme,
          home: Center(
            child: RepaintBoundary(
              key: key,
              child: ScanColors(
                child: ColoredBox(color: on, child: const SizedBox.square(dimension: 8)),
              ),
            ),
          ),
        ),
      );
      final image = (await tester.runAsync(
        () => (key.currentContext!.findRenderObject()! as dynamic).toImage() as Future<ui.Image>,
      ))!;
      final bytes = (await tester.runAsync(() => image.toByteData()))!;
      image.dispose();
      return Color.fromARGB(bytes.getUint8(3), bytes.getUint8(0), bytes.getUint8(1), bytes.getUint8(2));
    }

    void near(Color a, Color b) {
      for (final (x, y) in [(a.r, b.r), (a.g, b.g), (a.b, b.b)]) {
        expect(x, closeTo(y, 0.012));
      }
    }

    near(await shown(Colors.white, AppTheme.light()), Colors.white);
    near(await shown(Colors.white, AppTheme.sepia()), AppPalette.sepia.canvas);
    near(await shown(Colors.white, AppTheme.dark()), AppPalette.dark.canvas);
    near(await shown(Colors.black, AppTheme.dark()), AppPalette.dark.body);
    final red = await shown(const Color(0xFFFF0000), AppTheme.dark());
    expect(red.r, greaterThan(red.g + 0.2)); // a red heading is still red
  });

  testWidgets('reader in the dark and on paper', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => '.dart_tool',
    );
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(720, 1560);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      warmUpKitab();
      final opened = kitabDocument.resolveListenable();
      while (opened.document == null) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    // Hadith 7 on page 11: the small arrow beside the line where a lesson begins.
    for (final (name, theme) in [('light', AppTheme.light()), ('dark', AppTheme.dark())]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: KitabView(
              startPage: 11,
              firstPage: 10,
              lastPage: 12,
              startLine: (top: .4683, bottom: .5),
              focus: AlwaysStoppedAnimation(0),
            ),
          ),
          theme,
          'en',
        ),
      );
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(milliseconds: 60));
      }
      int marked() => tester.widgetList<ScanPage>(find.byType(ScanPage)).where((w) => w.marks != null).length;
      expect(marked(), 1);
      if (autoUpdateGoldenFiles) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/start-$name.png'));
      }
      await tester.fling(find.byType(KitabView), const Offset(300, 0), 1500); // on to the next page
      await tester.pumpAndSettle();
      expect(marked(), 0);
    }
    for (final (name, theme) in [('dark', AppTheme.dark()), ('sepia', AppTheme.sepia())]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(const KitabReaderPage(page: 200), theme, 'en'));
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(tester.takeException(), isNull);
      if (autoUpdateGoldenFiles) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/reader-$name.png'));
      }
    }
  });
}
