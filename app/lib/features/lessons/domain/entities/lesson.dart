import 'package:flutter/foundation.dart';

/// One recorded dars of Riyad us-Saliheen.
@immutable
class Lesson {
  const Lesson({
    required this.number,
    required this.audioFile,
    required this.duration,
    required this.sizeBytes,
    required this.startPage,
    this.firstPage,
    this.lastPage,
    required this.startPageVerified,
    required this.babs,
    this.babName,
    this.moreBabs = const [],
    this.startLine,
  });

  final int number;

  /// The key of downloads and progress, and the name of a downloaded lesson.
  int get id => number;
  String get localName => audioFile;

  /// Where a download is kept inside the app's folder, named for people.
  String get savedAs => 'الدرس ${'$number'.padLeft(3, '0')}.${audioFile.split('.').last}';

  /// File name on the audio host, e.g. "243.mp4".
  final String audioFile;
  final Duration duration;
  final int sizeBytes;

  /// 1-based page of the kitab where the lesson starts (±1 unless verified).
  final int startPage;

  /// The pages shown with the lesson: up to where the next one starts, with a page to
  /// spare where a start page is not verified. Null: no limit on that side.
  final int? firstPage;
  final int? lastPage;

  final bool startPageVerified;

  /// Chapter (bab) numbers of the kitab covered; empty for the introduction.
  final List<int> babs;

  /// Short Arabic name of the first chapter.
  final String? babName;

  /// Names of the other chapters that begin in this lesson, in order.
  final List<String> moreBabs;

  /// The printed line of [startPage] where the Sheikh begins, as shares of the page's
  /// height. Null where it is not known.
  final ({double top, double bottom})? startLine;

  bool get isIntroduction => babs.isEmpty;

  @override
  bool operator ==(Object other) => other is Lesson && other.number == number;

  @override
  int get hashCode => number.hashCode;
}
