import '../entities/playback.dart';

/// The audio engine (background playback + lock-screen controls included).
abstract interface class AudioPlayerRepository {
  Stream<Duration> get positionStream;
  Stream<PlaybackState> get stateStream;
  Stream<double> get speedStream;

  /// Playback stopped in the middle, at this place: the connection was lost and the rest
  /// is not saved.
  Stream<Duration> get cutOffStream;

  Duration get position;

  /// The engine holds the sound up to this place, ready to be played.
  Duration get buffered;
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
