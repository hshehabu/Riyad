import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../lessons/domain/entities/lesson.dart';
import '../data/downloads_repository_impl.dart';
import '../domain/entities/download_status.dart';
import '../domain/repositories/downloads_repository.dart';

final downloadsRepositoryProvider = Provider<DownloadsRepository>((ref) => DownloadsRepositoryImpl());

/// lesson number -> status; lessons missing from the map are not downloaded.
final downloadsProvider = AsyncNotifierProvider<DownloadsController, Map<int, DownloadStatus>>(DownloadsController.new);

class DownloadsController extends AsyncNotifier<Map<int, DownloadStatus>> {
  final _running = <int, DownloadTask>{};

  DownloadsRepository get _repo => ref.read(downloadsRepositoryProvider);

  @override
  Future<Map<int, DownloadStatus>> build() async {
    final files = await ref.watch(downloadsRepositoryProvider).downloaded();
    return {for (final e in files.entries) e.key: Downloaded(e.value)};
  }

  Map<int, DownloadStatus> get _map => state.value ?? const {};

  void _set(int lesson, DownloadStatus status) => state = AsyncData({..._map, lesson: status});

  DownloadStatus statusOf(int lesson) => _map[lesson] ?? const NotDownloaded();

  /// Local path when the lesson is fully downloaded.
  String? localPath(int lesson) => switch (_map[lesson]) {
    Downloaded(:final path) => path,
    _ => null,
  };

  /// Throws on network errors (not on cancel) so the UI can tell the student.
  Future<void> download(Lesson lesson) async {
    final n = lesson.number;
    if (_running.containsKey(n) || localPath(n) != null) return;
    _set(n, const Downloading(0));
    late final DownloadTask task;
    // Only the task still registered may change the status: progress that arrives
    // after a cancel must not bring the progress ring back.
    bool current() => identical(_running[n], task);
    task = _repo.download(lesson, onProgress: (p) => current() ? _set(n, Downloading(p)) : null);
    _running[n] = task;
    try {
      final path = await task.done;
      if (current()) {
        _set(n, Downloaded(path));
      } else {
        await _repo.delete(path); // finished just as it was cancelled
      }
    } on DownloadCancelled {
      // cancel() already reset the status
    } catch (_) {
      if (!current()) return;
      _set(n, const NotDownloaded());
      rethrow;
    } finally {
      if (current()) _running.remove(n);
    }
  }

  /// Stop and discard a download at once, even one that is stuck waiting for the network.
  void cancel(int lesson) {
    _running.remove(lesson)?.cancel();
    if (_map[lesson] is Downloading) _set(lesson, const NotDownloaded());
  }

  Future<void> delete(int lesson) async {
    final path = localPath(lesson);
    if (path != null) await _repo.delete(path);
    _set(lesson, const NotDownloaded());
  }

  int get totalBytes => _repo.sizeOf(_map.values.whereType<Downloaded>().map((d) => d.path));
}
