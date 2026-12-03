sealed class DownloadStatus {
  const DownloadStatus();
}

class NotDownloaded extends DownloadStatus {
  const NotDownloaded();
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
/// [DownloadCancelled] when [cancel] was called.
class DownloadTask {
  const DownloadTask({required this.done, required this.cancel});

  final Future<String> done;
  final void Function() cancel;
}

class DownloadCancelled implements Exception {
  const DownloadCancelled();
}
