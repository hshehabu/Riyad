import '../../../lessons/domain/entities/lesson.dart';
import '../entities/download_status.dart';

abstract interface class DownloadsRepository {
  /// Lessons fully downloaded on this device: lesson number -> local path.
  Future<Map<int, String>> downloaded();

  /// Bytes already here of unfinished downloads: lesson number -> size.
  Future<Map<int, int>> partials();

  /// Continues after the bytes a paused or interrupted download left behind.
  DownloadTask download(Lesson lesson, {required void Function(double progress) onProgress});

  Future<void> delete(String path);

  /// Drop what a paused or interrupted download left behind.
  Future<void> discardPartial(Lesson lesson);

  /// Total bytes used by the given downloaded files.
  int sizeOf(Iterable<String> paths);
}
