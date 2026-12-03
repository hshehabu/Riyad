import 'package:flutter/foundation.dart';

/// Where the student is in each lesson, which lessons are done, and the last one opened.
@immutable
class ListeningProgress {
  const ListeningProgress({this.positions = const {}, this.completed = const {}, this.lastLesson});

  /// lesson number -> position reached.
  final Map<int, Duration> positions;
  final Set<int> completed;
  final int? lastLesson;

  Duration positionOf(int lesson) => positions[lesson] ?? Duration.zero;

  ListeningProgress copyWith({Map<int, Duration>? positions, Set<int>? completed, int? lastLesson}) =>
      ListeningProgress(
        positions: positions ?? this.positions,
        completed: completed ?? this.completed,
        lastLesson: lastLesson ?? this.lastLesson,
      );
}
