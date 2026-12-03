import '../entities/lesson.dart';

/// Number search on the lesson list: a lesson number (prefix) or the page the
/// student has open in the book (lessons starting on that page, or the lesson
/// being taught there when none starts on it).
class SearchLessons {
  const SearchLessons();

  List<Lesson> call(List<Lesson> lessons, String query) {
    final q = query.trim();
    final n = int.tryParse(q);
    if (n == null) return lessons;
    final byNumber = lessons.where((l) => '${l.number}'.startsWith(q));
    final byPage = lessons.where((l) => l.startPage == n).toList();
    if (byPage.isEmpty) {
      final before = lessons.where((l) => l.startPage <= n).lastOrNull; // still teaching that page
      if (before != null) byPage.add(before);
    }
    return {...byNumber, ...byPage}.toList()..sort((a, b) => a.number.compareTo(b.number));
  }
}
