import '../entities/lesson.dart';

/// The lesson that explains [page]: the last one starting on or before it that has not
/// ended before it. Lessons without a known last page count only their start page.
class LessonForPage {
  const LessonForPage();

  Lesson? call(Iterable<Lesson> lessons, int page) =>
      lessons.where((l) => l.startPage <= page && page <= (l.lastPage ?? l.startPage)).lastOrNull;
}
