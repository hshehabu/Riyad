import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/app/theme/app_theme.dart';
import 'package:riyad/features/downloads/domain/entities/bulk_downloads.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/presentation/bulk_downloads_provider.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/downloads/presentation/widgets/bulk_download.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:riyad/l10n/gen/app_localizations.dart';

const _mb = 1024 * 1024;
final _lessons = [
  for (var n = 1; n <= 2; n++)
    Lesson(
      number: n,
      audioFile: '00$n.mp4',
      duration: const Duration(minutes: 40),
      sizeBytes: n == 1 ? 1003 * _mb : 60 * _mb,
      startPage: 5,
      startPageVerified: true,
      babs: const [1],
    ),
];

class _Downloads extends DownloadsController {
  @override
  Future<Map<int, DownloadStatus>> build() async => {1: const Downloaded('/1.mp4')};
}

class _Bulk extends BulkDownloadsController {
  _Bulk(this.value);

  final BulkDownloads value;

  @override
  BulkDownloads build() => value;
}

/// The megabytes are what one looks for while a book downloads: never cut off.
void main() {
  setUpAll(() async {
    final cache = '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts';
    for (final (family, files) in [
      (
        'NotoSansEthiopic',
        ['assets/fonts/ui/NotoSansEthiopic-Medium.ttf', 'assets/fonts/ui/NotoSansEthiopic-Regular.ttf'],
      ),
      ('Tajawal', ['assets/fonts/ui/Tajawal-Medium.ttf', 'assets/fonts/ui/Tajawal-Regular.ttf']),
      ('sans-serif', ['$cache/Roboto-Regular.ttf', '$cache/Roboto-Medium.ttf']),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(File(f).readAsBytes().then(ByteData.sublistView));
      }
      await loader.load();
    }
  });

  for (final language in ['am', 'ar', 'en']) {
    for (final (phone, letters) in [(360.0, 1.0), (320.0, 1.0), (360.0, 1.5)]) {
      for (final phase in BulkPhase.values.take(3)) {
        testWidgets('$language, $phone wide, letters $letters, ${phase.name}: all numbers visible', (tester) async {
          final bulk = switch (phase) {
            BulkPhase.running => const BulkDownloads(active: {2}),
            BulkPhase.paused => const BulkDownloads(paused: {2}),
            _ => const BulkDownloads(),
          };
          final paint = GlobalKey();
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                downloadsProvider.overrideWith(_Downloads.new),
                bulkDownloadsProvider.overrideWith(() => _Bulk(bulk)),
              ],
              child: MaterialApp(
                theme: AppTheme.light(arabic: language == 'ar'),
                locale: Locale(language),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) =>
                    MediaQuery.withClampedTextScaling(minScaleFactor: letters, maxScaleFactor: letters, child: child!),
                home: Scaffold(
                  body: Center(
                    child: RepaintBoundary(
                      key: paint,
                      // What the page leaves beside the cover.
                      child: ColoredBox(
                        color: Colors.white,
                        child: SizedBox(
                          width: phone - 152,
                          child: BulkDownloadLine(lessons: _lessons),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          final text = tester.renderObject<RenderParagraph>(
            find.descendant(of: find.byType(FittedBox), matching: find.byType(RichText)),
          );
          final shown = text.text.toPlainText();
          expect(shown, contains(phase == BulkPhase.idle ? '60' : '1063'));
          if (phase != BulkPhase.idle) expect(shown, contains('1003'));
          expect(text.didExceedMaxLines, isFalse);
          final line = tester.getRect(find.byType(BulkDownloadLine));
          final at = MatrixUtils.transformRect(text.getTransformTo(null), Offset.zero & text.size);
          expect(at.left, greaterThanOrEqualTo(line.left));
          expect(at.right, lessThanOrEqualTo(line.right));
          if (phase != BulkPhase.idle) {
            for (final icon in tester.widgetList<InkResponse>(find.byType(InkResponse))) {
              expect(at.overlaps(tester.getRect(find.byWidget(icon))), isFalse);
            }
          }
          if (phone == 360 && letters == 1) expect(at.height / text.size.height, greaterThan(.8), reason: 'readable');

          final out = Platform.environment['SHOTS'];
          if (out != null) {
            await tester.runAsync(() async {
              final image = await (paint.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(
                pixelRatio: 2,
              );
              final png = await image.toByteData(format: ui.ImageByteFormat.png);
              File(
                '$out/$language-${phone.round()}-$letters-${phase.name}.png',
              ).writeAsBytesSync(png!.buffer.asUint8List());
            });
          }
        });
      }
    }
  }
}
