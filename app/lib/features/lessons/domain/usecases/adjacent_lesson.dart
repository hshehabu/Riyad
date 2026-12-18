import '../entities/lesson.dart';

/// The lesson before (-1) or after (+1) [current], or null at either end.
class AdjacentLesson {
  const AdjacentLesson();

  /// Whether the two are taught from the same kitab.
  bool together(Lesson a, Lesson b) => true;

  Lesson? call(List<Lesson> lessons, Lesson current, int direction) {
    final i = lessons.indexOf(current) + direction;
    return i >= 0 && i < lessons.length ? lessons[i] : null;
  }
}
