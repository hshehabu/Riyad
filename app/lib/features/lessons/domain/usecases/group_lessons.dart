import '../entities/kitab.dart';
import '../entities/lesson.dart';

/// Puts each lesson under the book its first bab belongs to; the introduction goes
/// to the first book. Every book is returned, even one not taught yet.
class GroupByKitab {
  const GroupByKitab();

  List<KitabLessons> call(List<Kitab> kutub, List<Lesson> lessons) {
    final sorted = [...kutub]..sort((a, b) => a.firstBab.compareTo(b.firstBab));
    final byKitab = {for (final k in sorted) k.number: <Lesson>[]};
    for (final lesson in lessons) {
      final bab = lesson.isIntroduction ? 0 : lesson.babs.first;
      final kitab = sorted.lastWhere((k) => k.firstBab <= bab, orElse: () => sorted.first);
      byKitab[kitab.number]!.add(lesson);
    }
    return [for (final k in sorted) KitabLessons(k, List.unmodifiable(byKitab[k.number]!))];
  }
}

/// Splits a book's lessons into runs that start in the same bab.
class GroupByBab {
  const GroupByBab();

  List<BabLessons> call(List<Lesson> lessons) {
    final groups = <BabLessons>[];
    for (final lesson in lessons) {
      final bab = lesson.isIntroduction ? null : lesson.babs.first;
      if (groups.isNotEmpty && groups.last.bab == bab) {
        groups.last.lessons.add(lesson);
      } else {
        groups.add(BabLessons(bab: bab, babName: lesson.babName, lessons: [lesson]));
      }
    }
    return groups;
  }
}
