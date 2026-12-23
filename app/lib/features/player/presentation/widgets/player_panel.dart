import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../lessons/domain/entities/lesson.dart';
import '../../../lessons/presentation/providers/lessons_providers.dart';
import '../../../progress/presentation/progress_providers.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../player_providers.dart';
import '../../../study/presentation/study_providers.dart';

/// Seek bar + transport controls under the kitab. Media controls keep LTR order in
/// every language (Material guidance: playback controls are not mirrored).
///
/// [compact] (landscape): everything on one short row so the kitab keeps the height.
///
/// [lesson] need not be loaded: then play starts it, the jumps move its saved place, and
/// previous and next only turn to the other lesson ([onGo]).
class PlayerPanel extends ConsumerWidget {
  const PlayerPanel({super.key, this.lesson, this.onGo, this.compact = false});

  /// The player's lesson when null.
  final Lesson? lesson;
  final ValueChanged<Lesson>? onGo;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final ctrl = ref.read(playerProvider.notifier);
    final current = ref.watch(playerProvider.select((s) => s.lesson));
    final lesson = this.lesson ?? current;
    final speed = ref.watch(settingsProvider.select((s) => s.speed));
    if (lesson == null) return const SizedBox.shrink();
    final loaded = lesson == current;
    final failed = loaded && ref.watch(playerProvider.select((s) => s.failed));
    final all = ref.watch(lessonsProvider).value ?? const <Lesson>[];
    final step = ref.read(adjacentLessonProvider);
    final before = step(all, lesson, -1), after = step(all, lesson, 1);
    final locked = after != null && ref.watch(lockedByProvider(after.id)) != null;
    final play = PlayButton(lesson: lesson, size: compact ? 44 : 56);
    final speedButton = SpeedButton(speed: speed, label: t.speed, onSelected: ctrl.setSpeed);
    final prev = IconButton(
      tooltip: t.previousLesson,
      icon: const Icon(Icons.skip_previous_rounded),
      onPressed: before == null ? null : () => loaded ? ctrl.skip(-1) : onGo?.call(before),
    );
    final back = IconButton(
      tooltip: t.back10,
      icon: const Icon(Icons.replay_10_rounded),
      onPressed: () => ctrl.seekIn(lesson, -AudioConfig.skip),
    );
    final forward = IconButton(
      tooltip: t.forward10,
      icon: const Icon(Icons.forward_10_rounded),
      onPressed: () => ctrl.seekIn(lesson, AudioConfig.skip),
    );
    final next = IconButton(
      tooltip: t.nextLesson,
      visualDensity: VisualDensity.compact,
      icon: Icon(locked ? Icons.lock_outline_rounded : Icons.skip_next_rounded),
      onPressed: after == null
          ? null
          : locked
          ? () => sayFinishFirst(context)
          : () => loaded ? ctrl.skip(1) : onGo?.call(after),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.controlSurface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: compact ? const EdgeInsets.fromLTRB(8, 2, 8, 2) : const EdgeInsets.fromLTRB(12, 6, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (failed) const PlaybackFailed(),
              if (loaded) const UpNextButton(),
              Directionality(
                textDirection: TextDirection.ltr,
                child: compact
                    ? Row(
                        children: [
                          play,
                          const SizedBox(width: 4),
                          back,
                          forward,
                          Expanded(child: SeekBar(lesson: lesson)),
                          prev,
                          next,
                          speedButton,
                        ],
                      )
                    : Column(
                        children: [
                          SeekBar(lesson: lesson, wide: true),
                          // Equal shares, so the row fits the narrowest phones too.
                          Row(
                            children: [
                              for (final button in [speedButton, prev, back]) Expanded(child: Center(child: button)),
                              play,
                              for (final button in [forward, next]) Expanded(child: Center(child: button)),
                              // Balances the speed: play stays in the middle.
                              const Expanded(child: SizedBox()),
                            ],
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The lesson is over: one wide button goes on with the next one.
class UpNextButton extends ConsumerWidget {
  const UpNextButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = ref.watch(upNextProvider);
    if (next == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: FilledButton.icon(
        onPressed: () => ref.read(playerProvider.notifier).open(next),
        icon: const Icon(Icons.skip_next_rounded),
        label: Text(AppLocalizations.of(context).nextUp(next.number)),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(46),
          backgroundColor: AppPalette.light.primary,
          foregroundColor: Colors.white,
        ),
      ),
    );
  }
}

/// The next lesson is locked: a few words that go away by themselves.
void sayFinishFirst(BuildContext context) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).finishThisFirst)));

/// On to the next lesson, here and in the bar under the lists. Step by step: a lock until
/// this lesson is finished; a tap says so in a few words that go away by themselves.
class NextLessonButton extends ConsumerWidget {
  const NextLessonButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final locked = ref.watch(nextLockedProvider);
    return IconButton(
      tooltip: t.nextLesson,
      visualDensity: VisualDensity.compact,
      icon: Icon(locked ? Icons.lock_outline_rounded : Icons.skip_next_rounded),
      onPressed: locked ? () => sayFinishFirst(context) : () => ref.read(playerProvider.notifier).skip(1),
    );
  }
}

/// Play or pause [lesson]; when another one is loaded, or none, it starts this one.
class PlayButton extends ConsumerWidget {
  const PlayButton({super.key, required this.lesson, required this.size, this.shape});

  final Lesson lesson;
  final double size;
  final OutlinedBorder? shape;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (loaded, starts) = ref.watch(playerProvider.select((s) => (s.lesson == lesson, s.starts)));
    final state = loaded ? ref.watch(playbackStateProvider).value : null;
    final player = ref.read(playerProvider.notifier);
    return SizedBox.square(
      dimension: size,
      child: FilledButton(
        onPressed: loaded ? player.togglePlay : () => player.open(lesson),
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: shape,
          backgroundColor: AppPalette.light.primary, // white icon on brand green in every theme
          foregroundColor: Colors.white,
        ),
        child: state?.busy == true && (starts || state!.playing)
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
              )
            : Icon(state?.playing == true ? Icons.pause_rounded : Icons.play_arrow_rounded, size: size * .54),
      ),
    );
  }
}

/// No connection and not downloaded.
class PlaybackFailed extends ConsumerWidget {
  const PlaybackFailed({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 6, top: 4),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: p.canvas,
        borderRadius: BorderRadius.circular(AppPalette.radius),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, size: 18, color: p.destructive),
          const SizedBox(width: 8),
          Expanded(
            child: Text(t.playbackFailed, style: TextStyle(fontSize: 13, color: p.body)),
          ),
          TextButton(onPressed: ref.read(playerProvider.notifier).retry, child: Text(t.retry)),
        ],
      ),
    );
  }
}

class SpeedButton extends StatelessWidget {
  const SpeedButton({super.key, required this.speed, required this.label, required this.onSelected});

  final double speed;
  final String label;
  final ValueChanged<double> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    String fmt(double s) => '${s.toString().replaceAll(RegExp(r'\.0$'), '')}×';
    return PopupMenuButton<double>(
      tooltip: label,
      initialValue: speed,
      onSelected: onSelected,
      itemBuilder: (_) => [for (final s in AudioConfig.speeds) PopupMenuItem(value: s, child: Text(fmt(s)))],
      child: Container(
        width: 48,
        padding: const EdgeInsets.symmetric(vertical: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: speed == 1.0 ? p.canvas : p.secondaryNeutral,
          borderRadius: BorderRadius.circular(AppPalette.radius),
          border: Border.all(color: speed == 1.0 ? p.border : p.secondaryBorder),
        ),
        child: Text(
          fmt(speed),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: speed == 1.0 ? p.body : p.primary),
        ),
      ),
    );
  }
}

/// The place in [lesson]. It may not be loaded yet: then it shows where it will go on.
class SeekBar extends ConsumerStatefulWidget {
  const SeekBar({super.key, required this.lesson, this.wide = false});

  final Lesson lesson;

  /// The line takes the whole width and the times stand under its ends.
  final bool wide;

  @override
  ConsumerState<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<SeekBar> {
  double? _dragging; // seconds, while the thumb is held

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final lesson = widget.lesson;
    final loaded = ref.watch(playerProvider.select((s) => s.lesson == lesson));
    final position = loaded
        ? ref.watch(positionProvider).value ?? Duration.zero
        : ref.watch(progressProvider.select((s) => s.positionOf(lesson.id)));
    final total = (loaded ? ref.watch(audioPlayerRepositoryProvider).duration : null) ?? lesson.duration;
    final max = total.inSeconds.toDouble().clamp(1.0, double.infinity);
    final pos = (_dragging ?? position.inSeconds.toDouble()).clamp(0.0, max);
    final style = TextStyle(fontSize: 12, color: p.muted, fontFeatures: const [FontFeature.tabularFigures()]);

    final now = Text(formatDuration(Duration(seconds: pos.round())), style: style);
    final end = Text(formatDuration(total), style: style, textAlign: TextAlign.end);
    final slider = Slider(
      value: pos,
      max: max,
      padding: widget.wide ? const EdgeInsets.symmetric(horizontal: 12) : null,
      onChanged: (v) => setState(() => _dragging = v),
      onChangeEnd: (v) {
        ref.read(playerProvider.notifier).seekLesson(lesson, Duration(seconds: v.round()));
        setState(() => _dragging = null);
      },
    );

    if (widget.wide) {
      // No higher than the line with the times beside it was.
      return SizedBox(
        height: 46,
        child: Stack(
          children: [
            Positioned(left: 12, bottom: 0, child: now),
            Positioned(right: 12, bottom: 0, child: end),
            Positioned(left: 0, right: 0, top: 0, height: 36, child: slider),
          ],
        ),
      );
    }
    return Row(
      children: [
        SizedBox(width: 52, child: now),
        Expanded(child: slider),
        SizedBox(width: 52, child: end),
      ],
    );
  }
}
