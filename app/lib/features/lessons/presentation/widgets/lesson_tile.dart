import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../downloads/presentation/widgets/download_button.dart';
import '../../../player/presentation/pages/lesson_page.dart';
import '../../../player/presentation/player_providers.dart';
import '../../../progress/presentation/progress_providers.dart';
import '../../../study/presentation/study_providers.dart';
import '../../domain/entities/lesson.dart';
import 'number_tile.dart';

class LessonTile extends ConsumerWidget {
  const LessonTile({
    super.key,
    required this.lesson,
    this.showBab = true,
    this.padding = const EdgeInsetsDirectional.fromSTEB(20, 10, 16, 10),
  });

  final Lesson lesson;

  /// Off under a bab heading (book page), where the chapter is already shown.
  final bool showBab;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final done = ref.watch(progressProvider.select((s) => s.completed.contains(lesson.number)));
    final listened = ref.watch(progressProvider.select((s) => s.positionOf(lesson.number)));
    final current = ref.watch(playerProvider.select((s) => s.lesson == lesson));
    final locked = ref.watch(lockedByProvider(lesson.id)) != null;
    final fraction = (listened.inSeconds / lesson.duration.inSeconds).clamp(0.0, 1.0);
    final meta = '${t.pageN(lesson.startPage)} · ${t.minutes(lesson.duration.inMinutes)}';

    return InkWell(
      onTap: () => LessonPage.open(context, lesson.number),
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            NumberTile(
              number: lesson.number,
              state: done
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
                  Row(
                    children: [
                      Text(
                        t.lessonN(lesson.number),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: locked ? p.muted : p.title),
                      ),
                      if (showBab) ...[
                        const SizedBox(width: 8),
                        Row(
                          children: [
                            // Step by step: opens after the lesson before; downloading still works.
                            if (locked) ...[
                              Icon(Icons.lock_outline_rounded, size: 13, color: p.muted),
                              const SizedBox(width: 4),
                            ],
                            Text(meta, style: TextStyle(fontSize: 12, color: p.muted)),
                          ],
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    showBab
                        ? (lesson.isIntroduction
                              ? t.introduction
                              : '${t.babN(lesson.babs.first)} · ${lesson.babName ?? ''}')
                        : meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: showBab
                        ? TextStyle(fontFamily: UiFonts.classical, fontSize: 14, color: p.body, height: 1.5)
                        : TextStyle(fontSize: 12, color: p.muted),
                  ),
                  if (fraction >= 0.01 && !done)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: LinearProgressIndicator(
                        value: fraction,
                        minHeight: 3,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
            ),
            DownloadButton(lesson: lesson),
          ],
        ),
      ),
    );
  }
}
