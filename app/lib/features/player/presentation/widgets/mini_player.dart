import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/sheikh_logo.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../pages/lesson_page.dart';
import '../player_providers.dart';

/// The familiar "now playing" bar under the lists while a lesson is loaded:
/// progress line on top, the Sheikh's logo as artwork, what is playing, and a
/// round play/pause button. Tap anywhere else to go back to the lesson.
/// Landscape keeps the same layout, just shorter.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lesson = ref.watch(playerProvider.select((s) => s.lesson));
    if (lesson == null) return const SizedBox.shrink();
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    final playing = ref.watch(playbackStateProvider.select((s) => s.value?.playing ?? false));
    final position = ref.watch(positionProvider).value ?? Duration.zero;
    final bab = lesson.isIntroduction ? t.introduction : (lesson.babName ?? t.babN(lesson.babs.first));
    final total = lesson.duration.inSeconds;

    return Material(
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
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 12, 0),
                  child: Row(
                    children: [
                      SheikhLogo(size: landscape ? 36 : 42),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: t.lessonN(lesson.number),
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
                              '${playing ? t.nowPlaying : t.paused} · ${formatProgress(position, lesson.duration)}',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 12,
                                color: playing ? p.primary : p.muted,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: ref.read(playerProvider.notifier).togglePlay,
                        iconSize: 26,
                        // Brand green with a white icon in every theme (dark theme primary is pale).
                        style: IconButton.styleFrom(
                          backgroundColor: AppPalette.light.primary,
                          foregroundColor: Colors.white,
                        ),
                        icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
