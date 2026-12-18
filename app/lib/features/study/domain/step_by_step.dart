import '../../lessons/domain/entities/lesson.dart';
import '../../lessons/domain/usecases/adjacent_lesson.dart';
import '../../progress/domain/entities/listening_progress.dart';

/// Step by step: a lesson opens once the one before it in its kitab is finished.
/// Lessons already finished, started or last opened stay open, so turning it on never
/// takes away what the student is in the middle of. Downloading is never locked.
class StepByStep {
  const StepByStep([this._adjacent = const AdjacentLesson()]);

  final AdjacentLesson _adjacent;

  /// The lesson to finish first, or null when [lesson] may be opened.
  Lesson? blocker(List<Lesson> all, Lesson lesson, ListeningProgress progress) {
    final id = lesson.id;
    if (progress.completed.contains(id) || progress.lastLesson == id || progress.positionOf(id) > Duration.zero) {
      return null;
    }
    final before = _adjacent(all, lesson, -1);
    return before == null || progress.completed.contains(before.id) ? null : before;
  }

  /// Where the student really is on the way to [lesson]: the nearest open lesson before
  /// it (or [lesson] itself when it is open). Always open, so it is safe to offer.
  Lesson frontier(List<Lesson> all, Lesson lesson, ListeningProgress progress) {
    var at = lesson;
    for (var before = blocker(all, at, progress); before != null; before = blocker(all, at, progress)) {
      at = before;
    }
    return at;
  }
}

/// The lesson to study now: the last one opened while it is unfinished, else the one
/// after it, else the first one never finished.
class NextLesson {
  const NextLesson([this._adjacent = const AdjacentLesson()]);

  final AdjacentLesson _adjacent;

  Lesson? call(List<Lesson> all, ListeningProgress progress) {
    if (all.isEmpty) return null;
    final last = all.where((l) => l.id == progress.lastLesson).firstOrNull;
    if (last != null) {
      if (!progress.completed.contains(last.id)) return last;
      final after = _adjacent(all, last, 1);
      if (after != null && !progress.completed.contains(after.id)) return after;
    }
    return all.where((l) => !progress.completed.contains(l.id)).firstOrNull ?? last ?? all.first;
  }
}
