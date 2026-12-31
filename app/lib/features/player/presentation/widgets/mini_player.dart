import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/sheikh_logo.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../pages/lesson_page.dart';
import '../player_providers.dart';
import 'player_panel.dart';
import '../../../study/presentation/study_providers.dart';

/// The familiar "now playing" bar under the lists while a lesson is loaded: progress line
/// on top, what is playing, previous, play and next, and a cross that stops it and puts
/// the bar away (a swipe to the side does too). Tap anywhere else to go back to the
/// lesson. Landscape keeps the same layout, just shorter.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(playerProvider.select((s) => s.lesson));
    if (current == null) return const SizedBox.shrink();
    // A finished lesson gives its place to the next one: one tap goes on.
    final upNext = ref.watch(upNextProvider);
    final lesson = upNext ?? current;
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    final playing = ref.watch(playbackStateProvider.select((s) => s.value?.playing ?? false));
    final position = upNext != null ? Duration.zero : ref.watch(positionProvider).value ?? Duration.zero;
    final bab = lesson.isIntroduction ? t.introduction : (lesson.babName ?? t.babN(lesson.babs.first));
    final total = lesson.duration.inSeconds;

    final player = ref.read(playerProvider.notifier);

    final failed = ref.watch(playerProvider.select((s) => s.failed));

    return Dismissible(
      key: ValueKey(lesson.id),
      onDismissed: (_) => player.close(),
      child: Material(
        color: p.controlSurface,
        child: InkWell(
          onTap: () => LessonPage.open(context, lesson.number),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(
                  value: total == 0 ? 0 : (position.inSeconds / total).clamp(0.0, 1.0),
                  minHeight: 2,
                  backgroundColor: p.border,
                ),
                SizedBox(
                  height: landscape ? 52 : 64,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 4, 0),
                    child: Row(
                      children: [
                        // The words come first where there is little room.
                        if (MediaQuery.sizeOf(context).width >= 400) ...[
                          SheikhLogo(size: landscape ? 36 : 42),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: upNext != null ? t.nextUp(lesson.number) : t.lessonN(lesson.number),
                                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: p.title),
                                    ),
                                    TextSpan(
                                      text: '  ·  $bab',
                                      style: TextStyle(fontFamily: UiFonts.classical, fontSize: 14, color: p.body),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                failed ? t.playbackFailed : formatProgress(position, lesson.duration),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: failed
                                      ? Theme.of(context).colorScheme.error
                                      : playing
                                      ? p.primary
                                      : p.muted,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Play controls keep their order in every language.
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: t.previousLesson,
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.skip_previous_rounded),
                                onPressed: () => player.skip(-1),
                              ),
                              IconButton.filled(
                                onPressed: upNext != null ? () => player.open(upNext) : player.togglePlay,
                                iconSize: 24,
                                // The brand colour with a white icon in every theme (dark theme primary is pale).
                                style: IconButton.styleFrom(
                                  backgroundColor: AppPalette.light.primary,
                                  foregroundColor: Colors.white,
                                ),
                                icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                              ),
                              const NextLessonButton(),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                          visualDensity: VisualDensity.compact,
                          iconSize: 18,
                          color: p.muted,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: player.close,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
