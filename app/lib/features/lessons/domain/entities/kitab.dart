import 'package:flutter/foundation.dart';

import 'lesson.dart';

/// One of the books (kutub) of Riyad us-Saliheen. It runs from [firstBab] up to the
/// next book's first bab. Number 0 is the opening chapters, which have no book heading.
@immutable
class Kitab {
  const Kitab({required this.number, required this.title, required this.firstBab, required this.startPage});

  final int number;

  /// Arabic title as printed (shortened when very long).
  final String title;
  final int firstBab;
  final int startPage;

  @override
  bool operator ==(Object other) => other is Kitab && other.number == number;

  @override
  int get hashCode => number.hashCode;
}

/// A book with the lessons that teach it, in order (possibly none yet).
@immutable
class KitabLessons {
  const KitabLessons(this.kitab, this.lessons);

  final Kitab kitab;
  final List<Lesson> lessons;
}

/// Consecutive lessons that start in the same bab ([bab] is null for the introduction).
@immutable
class BabLessons {
  const BabLessons({required this.bab, required this.babName, required this.lessons});

  final int? bab;
  final String? babName;
  final List<Lesson> lessons;
}
