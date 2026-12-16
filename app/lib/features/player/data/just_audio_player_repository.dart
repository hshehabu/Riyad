import 'dart:async';

import 'package:just_audio/just_audio.dart' as ja;
import 'package:just_audio_background/just_audio_background.dart';

import '../domain/entities/playback.dart';
import '../domain/repositories/audio_player_repository.dart';

/// [AudioPlayerRepository] on just_audio; just_audio_background adds the
/// notification / lock-screen controls from each track's [MediaItem].
class JustAudioPlayerRepository implements AudioPlayerRepository {
  JustAudioPlayerRepository() : _player = ja.AudioPlayer() {
    _subs = [
      _player.errorStream.listen((_) => _switchAddress()),
      _player.positionStream.listen((at) {
        if (_player.processingState != ja.ProcessingState.idle) _lastPosition = at;
      }),
    ];
  }

  final ja.AudioPlayer _player;
  late final List<StreamSubscription<Object?>> _subs;

  /// The loaded track and the addresses of it not tried yet.
  AudioTrack? _track;
  List<Uri> _untried = const [];
  bool _loading = false;

  /// Where playback was before an error (the engine forgets it).
  Duration _lastPosition = Duration.zero;

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<double> get speedStream => _player.speedStream;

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
  Duration get position => _player.position;

  @override
  Duration? get duration => _player.duration;

  @override
  bool get playing => _player.playing;

  @override
  Future<void> load(AudioTrack track, {Duration start = Duration.zero}) {
    _track = track;
    _untried = track.uris;
    return _loadNext(track, start);
  }

  /// Open [track] from the first untried address that works.
  Future<void> _loadNext(AudioTrack track, Duration start) async {
    _loading = true;
    Object cause = StateError('no address');
    while (_untried.isNotEmpty) {
      final uri = _untried.first;
      _untried = _untried.sublist(1);
      try {
        await _player.setAudioSource(_source(track, uri), initialPosition: start);
        if (identical(_track, track)) _loading = false;
        return;
      } on ja.PlayerInterruptedException {
        return; // a newer load replaced this one: not an error
      } on ja.PlayerException catch (e) {
        if (!identical(_track, track)) return;
        cause = e;
      }
    }
    _loading = false;
    throw AudioLoadFailed(cause);
  }

  /// The address in use stopped working in the middle of a lesson: continue from the next
  /// one at the same place. Each is tried once, so a lost connection cannot loop.
  Future<void> _switchAddress() async {
    final track = _track;
    if (_loading || track == null || _untried.isEmpty) return;
    final wasPlaying = _player.playing;
    try {
      await _loadNext(track, _lastPosition);
    } on AudioLoadFailed {
      return;
    }
    if (wasPlaying && identical(_track, track)) unawaited(_player.play());
  }

  ja.AudioSource _source(AudioTrack track, Uri uri) => ja.AudioSource.uri(
    uri,
    tag: MediaItem(
      id: track.id,
      title: track.title,
      album: 'رياض الصالحين',
      artist: 'الشيخ محمد زين',
      duration: track.duration,
    ),
  );

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration to) => _player.seek(to);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await _player.dispose();
  }
}
