import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_palette.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../lessons/domain/entities/lesson.dart';
import '../../lessons/presentation/providers/lessons_providers.dart';
import '../../player/domain/entities/playback.dart';
import '../../player/presentation/player_providers.dart';
import '../../progress/presentation/progress_providers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../domain/step_by_step.dart';

final stepByStepProvider = Provider((ref) => const StepByStep());

/// The lessons that wait for their turn; empty when step by step is off.
final _waitingProvider = Provider<Map<int, Lesson>>((ref) {
  if (!ref.watch(settingsProvider.select((s) => s.stepByStep))) return const {};
  final all = ref.watch(lessonsProvider).value ?? const [];
  return ref.read(stepByStepProvider).waiting(all, ref.watch(progressProvider.select((p) => p.completed)));
});

/// Null when lesson [id] may be opened; otherwise the open one to go on with.
final lockedByProvider = Provider.family<Lesson?, int>((ref, id) => ref.watch(_waitingProvider.select((w) => w[id])));

/// The lesson to study now (see [NextLesson]); what the reminder opens.
final nextLessonProvider = Provider<Lesson?>((ref) {
  final all = ref.watch(lessonsProvider).value;
  if (all == null) return null;
  ref.watch(progressProvider.select((p) => (p.completed, p.lastLesson)));
  final inOrder = ref.watch(settingsProvider.select((s) => s.stepByStep));
  return const NextLesson()(all, ref.read(progressProvider), inOrder: inOrder);
});

/// Step by step: whether the player's next lesson waits for the one playing.
final nextLockedProvider = Provider<bool>((ref) {
  final current = ref.watch(playerProvider.select((s) => s.lesson));
  final all = ref.watch(lessonsProvider).value;
  if (current == null || all == null) return false;
  final next = ref.read(adjacentLessonProvider)(all, current, 1);
  return next != null && ref.watch(lockedByProvider(next.id)) != null;
});

/// The lesson played to its end and stopped: the one to go on with, offered in the bars
/// instead of the finished one. Null while it plays, and at the last lesson.
final upNextProvider = Provider<Lesson?>((ref) {
  final state = ref.watch(playbackStateProvider).value;
  final current = ref.watch(playerProvider.select((s) => s.lesson));
  if (current == null || state == null || state.playing || state.phase != PlaybackPhase.completed) return null;
  final all = ref.watch(lessonsProvider).value;
  final next = all == null ? null : ref.read(adjacentLessonProvider)(all, current, 1);
  return next == null || ref.watch(lockedByProvider(next.id)) != null ? null : next;
});

/// A locked lesson was tapped. A picture says why (the open lesson, then the lock), one
/// line says what to do, and the filled button does it: [goOn] opens [at], the lesson the
/// student is at. [settings] shows where step by step is turned off.
Future<void> showLockedSheet(
  BuildContext context, {
  required int lessonNumber,
  required Lesson at,
  required VoidCallback goOn,
  required VoidCallback settings,
}) {
  final t = AppLocalizations.of(context);
  final p = AppPalette.of(context);
  Widget circle(Widget child, {required bool open}) => Container(
    width: 56,
    height: 56,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: open ? AppPalette.light.primary : p.controlSurface,
      border: Border.all(color: open ? AppPalette.light.primary : p.border),
    ),
    child: child,
  );
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  circle(
                    Text(
                      '${at.number}',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500, color: Colors.white),
                    ),
                    open: true,
                  ),
                  for (var i = 0; i < 3; i++)
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: p.muted),
                    ),
                  circle(
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_outline_rounded, size: 18, color: p.muted),
                        Text('$lessonNumber', style: TextStyle(fontSize: 13, height: 1.2, color: p.muted)),
                      ],
                    ),
                    open: false,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              t.finishFirst(at.number),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: p.title),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () {
                      Navigator.pop(sheet);
                      settings();
                    },
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      backgroundColor: p.secondaryNeutral,
                      foregroundColor: p.title,
                    ),
                    child: Text(t.settings),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(sheet);
                      goOn();
                    },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(t.lessonN(at.number)),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
