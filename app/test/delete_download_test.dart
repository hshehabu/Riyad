import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/app/theme/app_theme.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/downloads/presentation/widgets/download_button.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:riyad/l10n/gen/app_localizations.dart';

Lesson _lesson(int n) => Lesson(
  number: n,
  audioFile: '00$n.mp4',
  duration: const Duration(minutes: 40),
  sizeBytes: 5 * 1024 * 1024,
  startPage: 5,
  startPageVerified: true,
  babs: const [1],
);

class _Downloads extends DownloadsController {
  final deleted = <int>[];

  @override
  Future<Map<int, DownloadStatus>> build() async => {1: const Downloaded('/1.mp4')};

  @override
  Future<void> delete(int lesson) async => deleted.add(lesson);
}

/// Light dots on what is on the phone, and nothing is deleted before the question is answered.
void main() {
  setUpAll(() async {
    final cache = '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts';
    for (final (family, files) in [
      ('NotoSansEthiopic', ['assets/fonts/ui/NotoSansEthiopic-Medium.ttf']),
      ('Tajawal', ['assets/fonts/ui/Tajawal-Medium.ttf']),
      ('sans-serif', ['$cache/Roboto-Regular.ttf', '$cache/Roboto-Medium.ttf']),
      ('MaterialIcons', ['$cache/MaterialIcons-Regular.otf']),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(File(f).readAsBytes().then(ByteData.sublistView));
      }
      await loader.load();
    }
  });

  for (final (language, theme) in [
    ('am', AppTheme.sepia()),
    ('ar', AppTheme.light(arabic: true)),
    ('en', AppTheme.dark()),
  ]) {
    testWidgets('dots, menu, question: $language', (tester) async {
      tester.view.physicalSize = const Size(320, 420);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final downloads = _Downloads();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [downloadsProvider.overrideWith(() => downloads)],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme,
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Column(
                children: [
                  for (final n in [1, 2])
                    ListTile(
                      title: Text('$n'),
                      trailing: DownloadButton(lesson: _lesson(n)),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final t = AppLocalizations.of(tester.element(find.byType(Scaffold)));
      Future<void> shot(String name) async {
        if (autoUpdateGoldenFiles) {
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name-$language.png'));
        }
      }

      final dots = find.byIcon(Icons.more_vert_rounded);
      expect(dots, findsOneWidget); // only on the one that is here
      await shot('dots');
      Future<void> open() async {
        await tester.tap(dots);
        await tester.pumpAndSettle();
        expect(find.textContaining('${t.downloaded} · '), findsOneWidget);
      }

      await open();
      await shot('dots-menu');
      await tester.tapAt(const Offset(160, 400)); // beside the menu
      await tester.pumpAndSettle();
      expect(find.text(t.deleteDownload), findsNothing);

      Future<void> ask(String answer) async {
        await open();
        await tester.tap(find.text(t.deleteDownload));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(downloads.deleted, isEmpty);
        await shot('dots-sure');
        await tester.tap(find.text(answer));
        await tester.pumpAndSettle();
      }

      await ask(MaterialLocalizations.of(tester.element(find.byType(Scaffold))).cancelButtonLabel);
      expect(downloads.deleted, isEmpty);
      await ask(t.deleteDownload);
      expect(downloads.deleted, [1]);
      expect(tester.takeException(), isNull);
    });
  }
}
