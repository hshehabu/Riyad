import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_palette.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../lessons/domain/entities/lesson.dart';
import '../../lessons/presentation/providers/lessons_providers.dart';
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

/// A locked lesson was tapped: say why in one line, and offer the two ways on.
/// [goOn] opens [at], the lesson the student is at; [settings] shows where step by step
/// is turned off.
Future<void> showLockedSheet(
  BuildContext context, {
  required Lesson lesson,
  required Lesson at,
  required VoidCallback goOn,
  required VoidCallback settings,
}) {
  final t = AppLocalizations.of(context);
  final p = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: p.secondaryNeutral,
              child: Icon(Icons.lock_outline_rounded, color: p.primary),
            ),
            const SizedBox(height: 14),
            Text(
              t.lockedTitle(lesson.number),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.title),
            ),
            const SizedBox(height: 6),
            Text(
              t.lockedBody,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: p.muted, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(sheet);
                goOn();
              },
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(t.continueLessonN(at.number)),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () {
                Navigator.pop(sheet);
                settings();
              },
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: Text(t.changeInSettings),
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            ),
          ],
        ),
      ),
    ),
  );
}
