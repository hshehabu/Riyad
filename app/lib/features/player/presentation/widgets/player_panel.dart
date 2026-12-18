import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../player_providers.dart';
import '../../../study/presentation/study_providers.dart';

/// Seek bar + transport controls under the kitab. Media controls keep LTR order in
/// every language (Material guidance: playback controls are not mirrored).
///
/// [compact] (landscape): everything on one short row so the kitab keeps the height.
class PlayerPanel extends ConsumerWidget {
  const PlayerPanel({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final ctrl = ref.read(playerProvider.notifier);
    final failed = ref.watch(playerProvider.select((s) => s.failed));
    final starts = ref.watch(playerProvider.select((s) => s.starts));
    final state = ref.watch(playbackStateProvider).value;
    final speed = ref.watch(settingsProvider.select((s) => s.speed));
    final playSize = compact ? 44.0 : 56.0;

    final play = SizedBox.square(
      dimension: playSize,
      child: FilledButton(
        onPressed: ctrl.togglePlay,
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: AppPalette.light.primary, // white icon on brand green in every theme
          foregroundColor: Colors.white,
        ),
        child: state?.busy == true && (starts || state!.playing)
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
              )
            : Icon(state?.playing == true ? Icons.pause_rounded : Icons.play_arrow_rounded, size: compact ? 26 : 30),
      ),
    );
    final speedButton = _SpeedButton(speed: speed, label: t.speed, onSelected: ctrl.setSpeed);
    final prev = IconButton(
      tooltip: t.previousLesson,
      icon: const Icon(Icons.skip_previous_rounded),
      onPressed: () => ctrl.skip(-1),
    );
    final back = IconButton(
      tooltip: t.back10,
      icon: const Icon(Icons.replay_10_rounded),
      onPressed: () => ctrl.seekBy(-AudioConfig.skip),
    );
    final forward = IconButton(
      tooltip: t.forward10,
      icon: const Icon(Icons.forward_10_rounded),
      onPressed: () => ctrl.seekBy(AudioConfig.skip),
    );
    const next = NextLessonButton();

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
              if (failed)
                Container(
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
                      TextButton(onPressed: ctrl.retry, child: Text(t.retry)),
                    ],
                  ),
                ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: compact
                    ? Row(
                        children: [
                          play,
                          const SizedBox(width: 4),
                          back,
                          forward,
                          const Expanded(child: _SeekBar()),
                          prev,
                          next,
                          const _RepeatButton(),
                          const SizedBox(width: 4),
                          speedButton,
                        ],
                      )
                    : Column(
                        children: [
                          const _SeekBar(),
                          // Equal shares, so the row fits the narrowest phones too.
                          Row(
                            children: [
                              for (final button in [speedButton, prev, back]) Expanded(child: Center(child: button)),
                              play,
                              for (final button in [forward, next, const _RepeatButton()])
                                Expanded(child: Center(child: button)),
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
      onPressed: locked
          ? () => ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(t.finishThisFirst)))
          : () => ref.read(playerProvider.notifier).skip(1),
    );
  }
}

/// Off (quiet) -> all -> one (both in the brand colour), as in music players.
class _RepeatButton extends ConsumerWidget {
  const _RepeatButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final mode = ref.watch(settingsProvider.select((s) => s.repeat));
    return SizedBox(
      width: 48,
      child: IconButton(
        tooltip: switch (mode) {
          LessonRepeat.off => t.repeatOff,
          LessonRepeat.all => t.repeatAll,
          LessonRepeat.one => t.repeatOne,
        },
        style: IconButton.styleFrom(
          foregroundColor: mode == LessonRepeat.off ? p.muted : p.primary,
          backgroundColor: mode == LessonRepeat.off ? null : p.secondaryNeutral,
        ),
        icon: Icon(mode == LessonRepeat.one ? Icons.repeat_one_rounded : Icons.repeat_rounded, size: 22),
        onPressed: ref.read(settingsProvider.notifier).nextRepeat,
      ),
    );
  }
}

class _SpeedButton extends StatelessWidget {
  const _SpeedButton({required this.speed, required this.label, required this.onSelected});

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

class _SeekBar extends ConsumerStatefulWidget {
  const _SeekBar();

  @override
  ConsumerState<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<_SeekBar> {
  double? _dragging; // seconds, while the thumb is held

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final position = ref.watch(positionProvider).value ?? Duration.zero;
    final total =
        ref.watch(audioPlayerRepositoryProvider).duration ??
        ref.watch(playerProvider.select((s) => s.lesson?.duration)) ??
        Duration.zero;
    final max = total.inSeconds.toDouble().clamp(1.0, double.infinity);
    final pos = (_dragging ?? position.inSeconds.toDouble()).clamp(0.0, max);
    final style = TextStyle(fontSize: 12, color: p.muted, fontFeatures: const [FontFeature.tabularFigures()]);

    return Row(
      children: [
        SizedBox(
          width: 52,
          child: Text(formatDuration(Duration(seconds: pos.round())), style: style),
        ),
        Expanded(
          child: Slider(
            value: pos,
            max: max,
            onChanged: (v) => setState(() => _dragging = v),
            onChangeEnd: (v) {
              ref.read(playerProvider.notifier).seekTo(Duration(seconds: v.round()));
              setState(() => _dragging = null);
            },
          ),
        ),
        SizedBox(
          width: 52,
          child: Text(formatDuration(total), style: style, textAlign: TextAlign.end),
        ),
      ],
    );
  }
}
