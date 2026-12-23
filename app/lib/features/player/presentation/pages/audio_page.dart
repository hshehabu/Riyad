import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/soft_back_button.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../downloads/presentation/widgets/download_button.dart';
import '../../../lessons/domain/entities/lesson.dart';
import '../../../lessons/presentation/providers/lessons_providers.dart';
import '../../../lessons/presentation/widgets/kitab_cover.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../../study/presentation/study_providers.dart';
import '../player_providers.dart';
import '../widgets/player_panel.dart';
import '../../../bookmarks/bookmarks_page.dart';
import 'lesson_page.dart';

/// A lesson without the kitab: only to listen. Nothing starts (and nothing is fetched)
/// before the play button is tapped; whatever was playing goes on until then.
class AudioPage extends ConsumerStatefulWidget {
  const AudioPage({super.key, required this.lessonNumber, this.play = false});

  final int lessonNumber;

  /// Opened by a play button: start at once.
  final bool play;

  @override
  ConsumerState<AudioPage> createState() => _AudioPageState();
}

class _AudioPageState extends ConsumerState<AudioPage> {
  late int _number = widget.lessonNumber;

  @override
  void initState() {
    super.initState();
    if (!widget.play) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final lesson = ref.read(lessonByNumberProvider(_number));
      if (lesson == null) return;
      final player = ref.read(playerProvider.notifier);
      if (ref.read(playerProvider).lesson != lesson) {
        player.open(lesson);
      } else if (!(ref.read(playbackStateProvider).value?.playing ?? false)) {
        player.togglePlay();
      }
    });
  }

  /// While this lesson plays, the next one plays on; otherwise only the page turns.
  void _go(Lesson lesson, Lesson to) {
    final playing = ref.read(playbackStateProvider).value?.playing ?? false;
    if (playing && ref.read(playerProvider).lesson == lesson) {
      ref.read(playerProvider.notifier).open(to);
    }
    setState(() => _number = to.number);
  }

  @override
  Widget build(BuildContext context) {
    // Also when the notification or the headphones go to another lesson.
    ref.listen(playerProvider.select((s) => s.lesson), (before, now) {
      if (now != null && before?.number == _number) setState(() => _number = now.number);
    });
    final lesson = ref.watch(lessonByNumberProvider(_number));
    if (lesson == null) return const Scaffold(body: SizedBox());
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final all = ref.watch(lessonsProvider).value ?? const [];
    final step = ref.read(adjacentLessonProvider);
    final previous = step(all, lesson, -1), next = step(all, lesson, 1);
    final locked = next != null && ref.watch(lockedByProvider(next.id)) != null;
    final failed = ref.watch(playerProvider.select((s) => s.failed && s.lesson == lesson));
    final player = ref.read(playerProvider.notifier);
    final speed = ref.watch(settingsProvider.select((s) => s.speed));
    final bab = lesson.isIntroduction ? t.introduction : lesson.babName ?? t.babN(lesson.babs.first);

    Widget round(String label, IconData icon, VoidCallback? onPressed, {double size = 28}) =>
        IconButton(tooltip: label, iconSize: size, color: p.title, icon: Icon(icon), onPressed: onPressed);

    final words = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          t.lessonN(lesson.number),
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500, color: p.title),
        ),
        const SizedBox(height: 4),
        Text(
          bab,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: UiFonts.classical, fontSize: 19, height: 1.5, color: p.muted),
        ),
      ],
    );

    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (failed) const PlaybackFailed(),
        if (ref.watch(playerProvider.select((s) => s.lesson == lesson))) const UpNextButton(),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              SeekBar(lesson: lesson),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  round(
                    t.previousLesson,
                    Icons.skip_previous_rounded,
                    previous == null ? null : () => _go(lesson, previous),
                  ),
                  round(t.back10, Icons.replay_10_rounded, () => player.seekIn(lesson, -AudioConfig.skip)),
                  PlayButton(lesson: lesson, size: 72, shape: const CircleBorder()),
                  round(t.forward10, Icons.forward_10_rounded, () => player.seekIn(lesson, AudioConfig.skip)),
                  round(
                    t.nextLesson,
                    locked ? Icons.lock_outline_rounded : Icons.skip_next_rounded,
                    next == null
                        ? null
                        : locked
                        ? () => sayFinishFirst(context)
                        : () => _go(lesson, next),
                    size: locked ? 22 : 28,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SpeedButton(speed: speed, label: t.speed, onSelected: player.setSpeed),
            const SizedBox(width: 8),
            const _RepeatButton(),
            const SizedBox(width: 8),
            // The other way to study: the same lesson with its pages.
            OutlinedButton.icon(
              onPressed: () => LessonPage.open(context, lesson.number, kitab: true),
              icon: const Icon(Icons.auto_stories_outlined, size: 18),
              label: Text('${t.modeKitab} · ${lesson.startPage}'),
              style: OutlinedButton.styleFrom(
                foregroundColor: p.primary,
                side: BorderSide(color: p.border),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
      ],
    );

    Widget cover(double width) => DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 28, offset: Offset(0, 12))],
      ),
      child: KitabCover(width: width, radius: 14),
    );

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 60,
        leading: const Center(child: SoftBackButton()),
        backgroundColor: Colors.transparent,
        shape: const Border(),
        actions: [
          BookmarkButton(lesson: lesson, page: () => lesson.startPage),
          DownloadButton(lesson: lesson),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth > box.maxHeight
                ? Row(
                    children: [
                      cover((box.maxHeight - 24).clamp(80, 400) * KitabCover.aspectRatio),
                      const SizedBox(width: 24),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            child: Column(children: [words, const SizedBox(height: 8), controls]),
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      const Spacer(flex: 2),
                      cover((box.maxHeight * .4 * KitabCover.aspectRatio).clamp(90, 230)),
                      const Spacer(flex: 2),
                      words,
                      const Spacer(flex: 2),
                      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: controls),
                      const Spacer(),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Grey: the lesson ends and stops. Green: the next one follows, or with a 1, this one again.
class _RepeatButton extends ConsumerWidget {
  const _RepeatButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final repeat = ref.watch(settingsProvider.select((s) => s.repeat));
    final on = repeat != LessonRepeat.off;
    return IconButton(
      tooltip: switch (repeat) {
        LessonRepeat.off => t.repeatOff,
        LessonRepeat.all => t.repeatAll,
        LessonRepeat.one => t.repeatOne,
      },
      iconSize: 22,
      color: on ? p.primary : p.muted,
      style: IconButton.styleFrom(backgroundColor: on ? p.secondaryNeutral : null),
      icon: Icon(repeat == LessonRepeat.one ? Icons.repeat_one_rounded : Icons.repeat_rounded),
      onPressed: ref.read(settingsProvider.notifier).nextRepeat,
    );
  }
}
