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
    if (_running.containsKey(lesson.number) || localPath(lesson.number) != null) return;
    _set(lesson.number, const Downloading(0));
    final task = _running[lesson.number] = _repo.download(
      lesson,
      onProgress: (p) => _set(lesson.number, Downloading(p)),
    );
    try {
      _set(lesson.number, Downloaded(await task.done));
    } on DownloadCancelled {
      _set(lesson.number, const NotDownloaded());
    } catch (_) {
      _set(lesson.number, const NotDownloaded());
      rethrow;
    } finally {
      _running.remove(lesson.number);
    }
  }

  void cancel(int lesson) => _running[lesson]?.cancel();

  Future<void> delete(int lesson) async {
    final path = localPath(lesson);
    if (path != null) await _repo.delete(path);
    _set(lesson, const NotDownloaded());
  }

  int get totalBytes => _repo.sizeOf(_map.values.whereType<Downloaded>().map((d) => d.path));
}
