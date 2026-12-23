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

/// What one book or bab shows. `size` is always all its lessons and `got` what is on the phone of
/// them, so the total never changes while downloading. It only counts as running or paused when
/// every missing lesson was asked for: while just a part is (from another page), the rest can
/// still be asked for here.
typedef BulkView = ({BulkPhase phase, int got, int size});

BulkView bulkView(List<Lesson> lessons, Map<int, DownloadStatus> statuses, BulkDownloads bulk) {
  var got = 0, size = 0, missing = 0, active = 0, paused = 0;
  for (final l in lessons) {
    final status = statuses[l.number] ?? const NotDownloaded();
    size += l.sizeBytes;
    got += switch (status) {
      Downloaded() => l.sizeBytes,
      Downloading(:final progress) => (l.sizeBytes * progress).floor(),
      NotDownloaded(:final partial) => (l.sizeBytes * partial).floor(),
    };
    if (status is Downloaded) continue;
    missing++;
    if (bulk.active.contains(l.number)) {
      active++;
    } else if (bulk.paused.contains(l.number)) {
      paused++;
    }
  }
  final phase = missing == 0
      ? BulkPhase.done
      : active + paused < missing
      ? BulkPhase.idle
      : active > 0
      ? BulkPhase.running
      : BulkPhase.paused;
  return (phase: phase, got: got, size: size);
}
