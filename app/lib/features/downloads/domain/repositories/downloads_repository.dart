import '../../../lessons/domain/entities/lesson.dart';
import '../entities/download_status.dart';

abstract interface class DownloadsRepository {
  /// Lessons fully downloaded on this device: lesson number -> local path.
  Future<Map<int, String>> downloaded();

  /// Bytes already here of unfinished downloads: lesson number -> size.
  Future<Map<int, int>> partials();

  /// The lesson heard now, null in a pause: only then more of it is fetched than is needed.
  void playing(Lesson? lesson);

  /// The player has little left of a lesson whose download was stopped: a small piece more for it.
  void feed(Lesson lesson);

  /// Continues after the bytes a paused or interrupted download left behind.
  DownloadTask download(Lesson lesson, {required void Function(double progress) onProgress});

  /// An address on this phone to listen to the lesson. What is saved is played from the
  /// phone; the rest comes from the network once, and is saved on the way.
  Future<Uri> listenUri(Lesson lesson);

  /// More of a lesson is here, however it came: by a download or only by listening.
  /// `path` once it is complete.
  Stream<({int lesson, double progress, String? path})> get changes;

  Future<void> delete(String path);

  /// Drop what a paused or interrupted download left behind.
  Future<void> discardPartial(Lesson lesson);

  /// Total bytes used by the given downloaded files.
  int sizeOf(Iterable<String> paths);
}
