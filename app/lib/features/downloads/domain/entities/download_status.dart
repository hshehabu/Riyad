sealed class DownloadStatus {
  const DownloadStatus();
}

class NotDownloaded extends DownloadStatus {
  const NotDownloaded([this.partial = 0]);

  /// 0..1 already on the phone from a paused or interrupted download.
  final double partial;
}

class Downloading extends DownloadStatus {
  const Downloading(this.progress);

  /// 0..1; 0 until the first bytes arrive.
  final double progress;
}

class Downloaded extends DownloadStatus {
  const Downloaded(this.path);

  /// Local file path, played instead of streaming.
  final String path;
}

/// A running download: completes with the local path, or throws
/// [DownloadCancelled] when [cancel] was called. With `keepPartial` the bytes
/// received so far stay, and the next download continues after them.
class DownloadTask {
  const DownloadTask({required this.done, required this.cancel});

  final Future<String> done;
  final void Function({bool keepPartial}) cancel;
}

class DownloadCancelled implements Exception {
  const DownloadCancelled();
}
