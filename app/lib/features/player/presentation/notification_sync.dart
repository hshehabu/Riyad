import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../lessons/presentation/providers/lessons_providers.dart';
import '../../study/presentation/study_providers.dart';
import 'player_providers.dart';

/// Gives the notification its buttons: previous and next where there is such a lesson,
/// and next only once step by step has opened it. Watched by the app.
final notificationSyncProvider = Provider<void>((ref) {
  final notification = ref.watch(lessonNotificationProvider);
  if (notification == null) return;
  notification.controls = ref.watch(playerProvider.notifier);
  final lesson = ref.watch(playerProvider.select((s) => s.lesson));
  final all = ref.watch(lessonsProvider).value;
  if (lesson == null || all == null) return;
  final step = ref.read(adjacentLessonProvider);
  notification.skips = (
    previous: step(all, lesson, -1) != null,
    next: step(all, lesson, 1) != null && !ref.watch(nextLockedProvider),
  );
});
