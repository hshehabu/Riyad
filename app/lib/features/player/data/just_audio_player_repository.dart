import 'dart:async';

import 'package:just_audio/just_audio.dart' as ja;

import '../domain/entities/playback.dart';
import '../domain/repositories/audio_player_repository.dart';
import 'lesson_notification.dart';

/// [AudioPlayerRepository] on just_audio; [LessonNotification] shows it outside the app.
class JustAudioPlayerRepository implements AudioPlayerRepository {
  JustAudioPlayerRepository([this._notification]) : _player = ja.AudioPlayer() {
    _notification?.follow(_player);
    _subs = [
      _player.errorStream.listen((_) {
        if (_loading || _stopped || _track == null) return;
        _stopped = true;
        _player.pause(); // the engine stopped, but the buttons would still say it plays
        _cutOff.add(_lastPosition);
      }),
      _player.positionStream.listen((at) {
        if (_player.processingState != ja.ProcessingState.idle) _lastPosition = at;
      }),
    ];
  }

  final ja.AudioPlayer _player;

  /// Null in tests.
  final LessonNotification? _notification;
  late final List<StreamSubscription<Object?>> _subs;

  final _cutOff = StreamController<Duration>.broadcast();

  AudioTrack? _track;

  /// Playback stopped on an error (the connection was lost and the rest is not saved).
  bool _stopped = false;
  bool _loading = false;

  /// Where playback was before an error (the engine forgets it).
  Duration _lastPosition = Duration.zero;

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<double> get speedStream => _player.speedStream;

  @override
  Stream<Duration> get cutOffStream => _cutOff.stream;

  @override
  Stream<PlaybackState> get stateStream => _player.playerStateStream.map(
    (s) => PlaybackState(
      playing: s.playing,
      phase: switch (s.processingState) {
        ja.ProcessingState.idle => PlaybackPhase.idle,
        ja.ProcessingState.loading || ja.ProcessingState.buffering => PlaybackPhase.loading,
        ja.ProcessingState.ready => PlaybackPhase.ready,
        ja.ProcessingState.completed => PlaybackPhase.completed,
      },
    ),
  );

  @override
  Duration get position => _stopped ? _lastPosition : _player.position;

  @override
  Duration get buffered => _player.bufferedPosition;

  @override
  Duration? get duration => _player.duration;

  @override
  bool get playing => _player.playing;

  @override
  Future<void> load(AudioTrack track, {Duration start = Duration.zero}) async {
    _track = track;
    _loading = true;
    _stopped = false;
    unawaited(_notification?.show(track));
    try {
      await _player.setAudioSource(ja.AudioSource.uri(track.uri), initialPosition: start);
    } on ja.PlayerInterruptedException {
      return; // a newer load replaced this one: not an error
    } on ja.PlayerException catch (e) {
      if (!identical(_track, track)) return;
      throw AudioLoadFailed(e);
    } finally {
      if (identical(_track, track)) _loading = false;
    }
  }

  @override
  Future<void> play() async {
    final track = _track;
    if (_stopped && track != null) {
      final at = _lastPosition;
      try {
        await load(track, start: at);
      } on AudioLoadFailed {
        _stopped = true; // still no connection: the next tap tries again
        _lastPosition = at;
        return _player.pause();
      }
      if (!identical(_track, track)) return;
    }
    await _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() async {
    _track = null;
    _stopped = false;
    await _player.pause(); // or the next lesson would start by itself while loading
    await _player.stop();
  }

  @override
  Future<void> seek(Duration to) {
    if (_stopped) _lastPosition = to;
    return _player.seek(to);
  }

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await _cutOff.close();
    await _player.dispose();
  }
}
