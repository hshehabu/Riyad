import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../progress/presentation/progress_providers.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../domain/entities/kitab.dart';
import '../pages/kitab_page.dart';
import 'number_tile.dart';

/// One book on the home list: title, lesson count, start page and progress.
/// A book not taught yet is shown dimmed and does not open.
class KitabTile extends ConsumerWidget {
  const KitabTile({super.key, required this.book});

  final KitabLessons book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final kitab = book.kitab;
    final numbers = book.lessons.map((l) => l.number).toSet();
    final done = ref.watch(progressProvider.select((s) => s.completed.where(numbers.contains).length));
    final current = ref.watch(progressProvider.select((s) => numbers.contains(s.lastLesson)));
    final pages = ref.watch(settingsProvider.select((s) => s.mode == StudyMode.kitab));
    final taught = book.lessons.isNotEmpty;
    final allDone = taught && done == book.lessons.length;

    final tile = InkWell(
      onTap: taught ? () => KitabPage.open(context, kitab.number) : null,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 12, 12),
        child: Row(
          children: [
            NumberTile(
              number: kitab.number,
              icon: kitab.number == 0 ? Icons.auto_stories_outlined : null,
              state: allDone
                  ? NumberTileState.completed
                  : current
                  ? NumberTileState.current
                  : NumberTileState.upcoming,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kitab.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: UiFonts.classical,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: p.title,
                      height: 1.5,
                    ),
                  ),
                  Text(
                    !taught
                        ? t.notTaughtYet
                        : pages
                        ? '${t.lessonsInKitab(book.lessons.length)} · ${t.pageN(kitab.startPage)}'
                        : t.lessonsInKitab(book.lessons.length),
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                  if (done > 0 && !allDone)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: LinearProgressIndicator(
                        value: done / book.lessons.length,
                        minHeight: 3,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
            ),
            if (taught)
              // Mirrors itself in right-to-left languages.
              Icon(Icons.chevron_right_rounded, color: p.muted),
          ],
        ),
      ),
    );
    return taught ? tile : Opacity(opacity: 0.55, child: tile);
  }
}
