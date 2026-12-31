import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../player/presentation/pages/lesson_page.dart';
import '../../../player/presentation/player_providers.dart';
import '../../../player/presentation/widgets/player_panel.dart';
import '../../../progress/presentation/progress_providers.dart';
import '../../domain/entities/lesson.dart';
import '../../../study/presentation/study_providers.dart';

/// The lesson in hand: "Continue listening". The card opens it, the way chosen with the switch over it; the play button
/// starts it right here, and pauses it.
class ContinueCard extends ConsumerWidget {
  const ContinueCard({super.key, required this.lesson});

  /// The lesson last opened.
  final Lesson lesson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The one in the player (at its end the next one). Else finished, or waiting for its turn (step by step): the one to
    // study instead.
    final inPlayer = ref.watch(playerProvider.select((s) => s.lesson));
    final finished = ref.watch(progressProvider.select((s) => s.completed.contains(this.lesson.id)));
    final locked = ref.watch(lockedByProvider(this.lesson.id)) != null;
    final lesson =
        ref.watch(upNextProvider) ??
        inPlayer ??
        (finished || locked ? ref.watch(nextLessonProvider) ?? this.lesson : this.lesson);
    final loaded = lesson == inPlayer, failed = loaded && ref.watch(playerProvider.select((s) => s.failed));
    final playing = loaded && ref.watch(playbackStateProvider.select((s) => s.value?.playing ?? false));
    final upNext = lesson != this.lesson && !loaded;
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final Duration at =
        (loaded ? ref.watch(positionProvider).value : null) ??
        ref.watch(progressProvider.select<Duration>((s) => s.positionOf(lesson.number)));
    final bab = lesson.isIntroduction ? t.introduction : (lesson.babName ?? '');

    return Material(
      color: p.controlSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppPalette.radius),
        side: BorderSide(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => LessonPage.open(context, lesson.number),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      playing
                          ? t.nowPlaying
                          : upNext
                          ? t.upNext
                          : t.continueListening,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0.3, color: p.muted),
                    ),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: t.lessonN(lesson.number),
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: p.title),
                          ),
                          TextSpan(
                            text: '  ${formatProgress(at, lesson.duration)}',
                            style: TextStyle(fontSize: 12, color: p.muted),
                          ),
                        ],
                      ),
                      maxLines: 1,
                    ),
                    Text(
                      bab,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: UiFonts.classical, fontSize: 13, color: p.body, height: 1.5),
                    ),
                    if (failed)
                      Text(t.playbackFailed, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.error))
                    else ...[
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: (at.inSeconds / lesson.duration.inSeconds).clamp(0.0, 1.0),
                        minHeight: 3,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 14),
              PlayButton(lesson: lesson, size: 44),
            ],
          ),
        ),
      ),
    );
  }
}
