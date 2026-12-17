import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../lessons/domain/entities/lesson.dart';
import '../../lessons/presentation/providers/lessons_providers.dart';
import '../../player/presentation/player_providers.dart';
import '../../progress/presentation/progress_providers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../domain/step_by_step.dart';

final stepByStepProvider = Provider((ref) => const StepByStep());

/// The lesson to finish before lesson [id] may be opened; null when it is open,
/// and always when step by step is off.
final lockedByProvider = Provider.family<Lesson?, int>((ref, id) {
  if (!ref.watch(settingsProvider.select((s) => s.stepByStep))) return null;
  final all = ref.watch(lessonsProvider).value;
  final lesson = all?.where((l) => l.id == id).firstOrNull;
  if (all == null || lesson == null) return null;
  // Only what can open or close it: not every saved second of listening.
  ref.watch(progressProvider.select((p) => (p.completed, p.lastLesson, p.positionOf(id) > Duration.zero)));
  return ref.read(stepByStepProvider).blocker(all, lesson, ref.read(progressProvider));
});

/// The lesson to study now (see [NextLesson]); what the reminder opens.
final nextLessonProvider = Provider<Lesson?>((ref) {
  final all = ref.watch(lessonsProvider).value;
  if (all == null) return null;
  ref.watch(progressProvider.select((p) => (p.completed, p.lastLesson)));
  return const NextLesson()(all, ref.read(progressProvider));
});

/// "Finish lesson n first", with the way to it.
void showLockedMessage(BuildContext context, Lesson blocker, {void Function()? open}) {
  final t = AppLocalizations.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(t.finishFirst(blocker.number)),
        action: open == null ? null : SnackBarAction(label: t.openLesson, onPressed: open),
      ),
    );
}

/// Step by step: the lesson to finish before the next one opens, for the player's next
/// button; null when the next lesson is open or there is none.
final nextLockedByProvider = Provider<Lesson?>((ref) {
  final current = ref.watch(playerProvider.select((s) => s.lesson));
  final all = ref.watch(lessonsProvider).value;
  if (current == null || all == null) return null;
  final next = ref.read(adjacentLessonProvider)(all, current, 1);
  return next == null ? null : ref.watch(lockedByProvider(next.id));
});
