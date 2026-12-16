import 'package:flutter/foundation.dart';

import '../../../lessons/domain/entities/lesson.dart';
import 'download_status.dart';

/// Lessons asked for together (a whole book or bab), by lesson number.
@immutable
class BulkDownloads {
  const BulkDownloads({this.active = const {}, this.paused = const {}});

  /// Downloading now (the first one) or waiting their turn.
  final Set<int> active;
  final Set<int> paused;
}

enum BulkPhase { idle, running, paused, done }

/// What one book or bab shows. Counts cover the lessons already downloaded plus
/// those asked for; when idle, `size` is what is left to download.
typedef BulkView = ({BulkPhase phase, int done, int total, int got, int size});

BulkView bulkView(List<Lesson> lessons, Map<int, DownloadStatus> statuses, BulkDownloads bulk) {
  var done = 0, total = 0, got = 0, size = 0, left = 0;
  var active = false, paused = false;
  for (final l in lessons) {
    final status = statuses[l.number] ?? const NotDownloaded();
    if (status is Downloaded) {
      done++;
      total++;
      got += l.sizeBytes;
      size += l.sizeBytes;
      continue;
    }
    left += l.sizeBytes;
    final isActive = bulk.active.contains(l.number), isPaused = bulk.paused.contains(l.number);
    if (!isActive && !isPaused) continue;
    active |= isActive;
    paused |= isPaused;
    total++;
    size += l.sizeBytes;
    got += switch (status) {
      Downloading(:final progress) => (l.sizeBytes * progress).round(),
      NotDownloaded(:final partial) => (l.sizeBytes * partial).round(),
      Downloaded() => 0,
    };
  }
  final phase = active
      ? BulkPhase.running
      : paused
      ? BulkPhase.paused
      : left == 0
      ? BulkPhase.done
      : BulkPhase.idle;
  return (phase: phase, done: done, total: total, got: got, size: phase == BulkPhase.idle ? left : size);
}
