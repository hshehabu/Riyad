import '../../lessons/domain/entities/lesson.dart';
import '../../lessons/domain/usecases/adjacent_lesson.dart';
import '../../progress/domain/entities/listening_progress.dart';

/// Step by step: in every kitab the lessons open strictly in order, each once all those
/// before it are finished. One started out of order earlier waits for its turn like the
/// others; its saved place is kept, and comes back then or when step by step is off.
class StepByStep {
  const StepByStep([this._adjacent = const AdjacentLesson()]);

  final AdjacentLesson _adjacent;

  /// Lessons that are not open yet -> the one to go on with in their kitab.
  Map<int, Lesson> waiting(List<Lesson> all, Set<int> completed) {
    final waiting = <int, Lesson>{};
    Lesson? before, at; // [at]: the first one not finished in this kitab
    for (final lesson in all) {
      if (before != null && !_adjacent.together(before, lesson)) at = null;
      if (at != null) {
        waiting[lesson.id] = at;
      } else if (!completed.contains(lesson.id)) {
        at = lesson;
      }
      before = lesson;
    }
    return waiting;
  }
}

/// The lesson to study now: the last one opened while it is unfinished, else the one
/// after it, else the first one never finished. With [inOrder] (step by step): the first
/// one not finished in the kitab last opened.
class NextLesson {
  const NextLesson([this._adjacent = const AdjacentLesson()]);

  final AdjacentLesson _adjacent;

  Lesson? call(List<Lesson> all, ListeningProgress progress, {bool inOrder = false}) {
    if (all.isEmpty) return null;
    bool unfinished(Lesson l) => !progress.completed.contains(l.id);
    final last = all.where((l) => l.id == progress.lastLesson).firstOrNull;
    if (last != null && inOrder) {
      final at = all.where((l) => _adjacent.together(l, last) && unfinished(l)).firstOrNull;
      if (at != null) return at;
    } else if (last != null) {
      if (unfinished(last)) return last;
      final after = _adjacent(all, last, 1);
      if (after != null && unfinished(after)) return after;
    }
    return all.where(unfinished).firstOrNull ?? last ?? all.first;
  }
}
