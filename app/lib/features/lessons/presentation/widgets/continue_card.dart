import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../player/presentation/pages/lesson_page.dart';
import '../../../progress/presentation/progress_providers.dart';
import '../../domain/entities/lesson.dart';
import '../../../study/presentation/study_providers.dart';

/// "Continue listening" for the last lesson opened, shown on a fresh launch.
/// (Once a lesson is loaded the mini player says the same, so home hides this.)
class ContinueCard extends ConsumerWidget {
  const ContinueCard({super.key, required this.lesson});

  final Lesson lesson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Finished, or waiting for its turn (step by step): offer the one to study instead.
    final finished = ref.watch(progressProvider.select((s) => s.completed.contains(this.lesson.id)));
    final locked = ref.watch(lockedByProvider(this.lesson.id)) != null;
    final lesson = finished || locked ? ref.watch(nextLessonProvider) ?? this.lesson : this.lesson;
    final upNext = lesson != this.lesson;
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final at = ref.watch(progressProvider.select((s) => s.positionOf(lesson.number)));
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
                      (upNext ? t.upNext : t.continueListening),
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
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: (at.inSeconds / lesson.duration.inSeconds).clamp(0.0, 1.0),
                      minHeight: 3,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              IgnorePointer(
                child: FilledButton(
                  onPressed: () {},
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(44, 44),
                    backgroundColor: AppPalette.light.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Icon(Icons.play_arrow_rounded, size: 24),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
