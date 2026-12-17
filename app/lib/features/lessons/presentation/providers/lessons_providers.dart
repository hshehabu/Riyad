import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/lessons_asset_data_source.dart';
import '../../data/repositories/lessons_repository_impl.dart';
import '../../domain/entities/kitab.dart';
import '../../domain/entities/lesson.dart';
import '../../domain/repositories/lessons_repository.dart';
import '../../domain/usecases/adjacent_lesson.dart';
import '../../domain/usecases/lesson_for_page.dart';
import '../../domain/usecases/group_lessons.dart';
import '../../domain/usecases/search_lessons.dart';

final lessonsRepositoryProvider = Provider<LessonsRepository>(
  (ref) => LessonsRepositoryImpl(const LessonsAssetDataSource()),
);

final searchLessonsProvider = Provider((ref) => const SearchLessons());
final adjacentLessonProvider = Provider((ref) => const AdjacentLesson());
final lessonForPageProvider = Provider((ref) => const LessonForPage());

final lessonsProvider = FutureProvider<List<Lesson>>((ref) => ref.watch(lessonsRepositoryProvider).all());

/// Text typed in the lesson-list search field.
final lessonQueryProvider = NotifierProvider<LessonQuery, String>(LessonQuery.new);

class LessonQuery extends Notifier<String> {
  @override
  String build() => '';

  void set(String query) => state = query;
}

final filteredLessonsProvider = Provider<AsyncValue<List<Lesson>>>((ref) {
  final query = ref.watch(lessonQueryProvider);
  final search = ref.watch(searchLessonsProvider);
  return ref.watch(lessonsProvider).whenData((all) => search(all, query));
});

final lessonByNumberProvider = Provider.family<Lesson?, int>(
  (ref, n) => ref.watch(lessonsProvider).value?.where((l) => l.number == n).firstOrNull,
);

final groupByKitabProvider = Provider((ref) => const GroupByKitab());
final groupByBabProvider = Provider((ref) => const GroupByBab());

final kutubProvider = FutureProvider<List<Kitab>>((ref) => ref.watch(lessonsRepositoryProvider).kutub());

/// Every book with its lessons, for the home list.
final kitabLessonsProvider = FutureProvider<List<KitabLessons>>((ref) async {
  final kutub = await ref.watch(kutubProvider.future);
  final lessons = await ref.watch(lessonsProvider.future);
  return ref.watch(groupByKitabProvider)(kutub, lessons);
});

/// One book's lessons in runs by bab, for the book page.
final babLessonsProvider = Provider.family<List<BabLessons>, int>((ref, kitab) {
  final book = ref.watch(kitabLessonsProvider).value?.where((k) => k.kitab.number == kitab).firstOrNull;
  return book == null ? const [] : ref.watch(groupByBabProvider)(book.lessons);
});
