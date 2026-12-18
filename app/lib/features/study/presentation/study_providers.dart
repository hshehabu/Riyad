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

/// Step by step: null when lesson [id] may be opened (always when step by step is off);
/// otherwise the lesson the student is really at, the open one to go on with.
final lockedByProvider = Provider.family<Lesson?, int>((ref, id) {
  if (!ref.watch(settingsProvider.select((s) => s.stepByStep))) return null;
  final all = ref.watch(lessonsProvider).value;
  final lesson = all?.where((l) => l.id == id).firstOrNull;
  if (all == null || lesson == null) return null;
  // Only what can open or close it: not every saved second of listening.
  ref.watch(progressProvider.select((p) => (p.completed, p.lastLesson, p.positions.keys.length)));
  final progress = ref.read(progressProvider);
  final steps = ref.read(stepByStepProvider);
  final before = steps.blocker(all, lesson, progress);
  return before == null ? null : steps.frontier(all, before, progress);
});

/// The lesson to study now (see [NextLesson]); what the reminder opens.
final nextLessonProvider = Provider<Lesson?>((ref) {
  final all = ref.watch(lessonsProvider).value;
  if (all == null) return null;
  ref.watch(progressProvider.select((p) => (p.completed, p.lastLesson)));
  return const NextLesson()(all, ref.read(progressProvider));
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
/// [goOn] opens [at], the lesson the student is at; [openAnyway] turns step by step
/// off and opens [lesson].
Future<void> showLockedSheet(
  BuildContext context, {
  required Lesson lesson,
  required Lesson at,
  required VoidCallback goOn,
  required VoidCallback openAnyway,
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
            TextButton(
              onPressed: () {
                Navigator.pop(sheet);
                openAnyway();
              },
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
              child: Text(t.openWithoutSteps),
            ),
          ],
        ),
      ),
    ),
  );
}
