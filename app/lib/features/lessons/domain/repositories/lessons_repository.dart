import '../entities/kitab.dart';
import '../entities/lesson.dart';

abstract interface class LessonsRepository {
  /// All lessons in teaching order.
  Future<List<Lesson>> all();

  /// The books of the kitab, in order.
  Future<List<Kitab>> kutub();
}
