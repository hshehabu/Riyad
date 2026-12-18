import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../downloads/presentation/widgets/download_button.dart';
import '../../../player/presentation/pages/lesson_page.dart';
import '../../../player/presentation/player_providers.dart';
import '../../../progress/presentation/progress_providers.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/presentation/settings_providers.dart';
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
    final locked = ref.watch(lockedByProvider(lesson.id)) != null;
    // Started or finished out of order earlier: shown again when its turn comes.
    final done = ref.watch(progressProvider.select((s) => s.completed.contains(lesson.number))) && !locked;
    final listened = ref.watch(progressProvider.select((s) => s.positionOf(lesson.number)));
    final current = ref.watch(playerProvider.select((s) => s.lesson == lesson));
    final fraction = (listened.inSeconds / lesson.duration.inSeconds).clamp(0.0, 1.0);
    final pages = ref.watch(settingsProvider.select((s) => s.mode == StudyMode.kitab));
    final minutes = t.minutes(lesson.duration.inMinutes);
    final meta = pages ? '${t.pageN(lesson.startPage)} · $minutes' : minutes;

    return InkWell(
      onTap: () => LessonPage.open(context, lesson.number),
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            NumberTile(
              number: lesson.number,
              locked: locked,
              state: done
                  ? NumberTileState.completed
                  : current
                  ? NumberTileState.current
                  : NumberTileState.upcoming,
            ),
            const SizedBox(width: 14),
            Expanded(
              // Step by step: a locked lesson reads quieter; downloading still works.
              child: Opacity(
                opacity: locked ? 0.45 : 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          t.lessonN(lesson.number),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: p.title),
                        ),
                        if (showBab) ...[
                          const SizedBox(width: 8),
                          Row(
                            children: [Text(meta, style: TextStyle(fontSize: 12, color: p.muted))],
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
                    // The babs that begin further on in the lesson, or they would not be found in the list.
                    if (lesson.moreBabs.isNotEmpty)
                      Text(
                        lesson.moreBabs.join(' · '),
                        textDirection: TextDirection.rtl,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: UiFonts.classical, fontSize: 14, color: p.body, height: 1.5),
                      ),
                    if (fraction >= 0.01 && !done && !locked)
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
            ),
            DownloadButton(lesson: lesson),
          ],
        ),
      ),
    );
  }
}
