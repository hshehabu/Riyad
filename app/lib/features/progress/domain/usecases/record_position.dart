import '../entities/listening_progress.dart';

/// Stores the position reached in a lesson; marks it completed near the end.
class RecordPosition {
  const RecordPosition({this.completedWithin = const Duration(minutes: 2)});

  /// With less than this left the lesson counts as finished, however long it is
  /// (it usually closes with du'a).
  final Duration completedWithin;

  ListeningProgress call(ListeningProgress current, int lesson, Duration position, Duration total) {
    final done = total > Duration.zero && total - position < completedWithin;
    return current.copyWith(
      positions: {...current.positions, lesson: position},
      completed: done ? {...current.completed, lesson} : current.completed,
    );
  }
}

/// Where to start a lesson: where the student stopped, or the beginning when
/// they had (almost) finished it.
class ResumePosition {
  const ResumePosition({this.restartWithin = const Duration(seconds: 15)});

  final Duration restartWithin;

  Duration call(ListeningProgress progress, int lesson, Duration total) {
    final at = progress.positionOf(lesson);
    return at >= total - restartWithin ? Duration.zero : at;
  }
}
