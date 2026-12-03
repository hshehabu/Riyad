import '../../../lessons/domain/entities/lesson.dart';
import '../entities/download_status.dart';

abstract interface class DownloadsRepository {
  /// Lessons fully downloaded on this device: lesson number -> local path.
  Future<Map<int, String>> downloaded();

  DownloadTask download(Lesson lesson, {required void Function(double progress) onProgress});

  Future<void> delete(String path);

  /// Total bytes used by the given downloaded files.
  int sizeOf(Iterable<String> paths);
}
