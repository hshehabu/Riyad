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
    required this.startPageVerified,
    required this.babs,
    this.babName,
  });

  final int number;

  /// File name on the audio host, e.g. "243.mp4".
  final String audioFile;
  final Duration duration;
  final int sizeBytes;

  /// 1-based page of the kitab where the lesson starts (±1 unless verified).
  final int startPage;
  final bool startPageVerified;

  /// Chapter (bab) numbers of the kitab covered; empty for the introduction.
  final List<int> babs;

  /// Short Arabic name of the first chapter.
  final String? babName;

  bool get isIntroduction => babs.isEmpty;

  @override
  bool operator ==(Object other) => other is Lesson && other.number == number;

  @override
  int get hashCode => number.hashCode;
}
