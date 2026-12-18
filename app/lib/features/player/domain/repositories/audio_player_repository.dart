import '../entities/playback.dart';

/// The audio engine (background playback + lock-screen controls included).
abstract interface class AudioPlayerRepository {
  Stream<Duration> get positionStream;
  Stream<PlaybackState> get stateStream;
  Stream<double> get speedStream;

  Duration get position;
  Duration? get duration;
  bool get playing;

  /// Throws [AudioLoadFailed] when the source cannot be opened.
  Future<void> load(AudioTrack track, {Duration start = Duration.zero});

  Future<void> play();
  Future<void> pause();

  /// Ends playback and removes the notification; [load] starts again.
  Future<void> stop();
  Future<void> seek(Duration to);
  Future<void> setSpeed(double speed);
  Future<void> dispose();
}
