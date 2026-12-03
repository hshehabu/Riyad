import 'package:just_audio/just_audio.dart' as ja;
import 'package:just_audio_background/just_audio_background.dart';

import '../domain/entities/playback.dart';
import '../domain/repositories/audio_player_repository.dart';

/// [AudioPlayerRepository] on just_audio; just_audio_background adds the
/// notification / lock-screen controls from each track's [MediaItem].
class JustAudioPlayerRepository implements AudioPlayerRepository {
  JustAudioPlayerRepository() : _player = ja.AudioPlayer();

  final ja.AudioPlayer _player;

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
  Future<void> load(AudioTrack track, {Duration start = Duration.zero}) async {
    final source = ja.AudioSource.uri(
      track.uri,
      tag: MediaItem(
        id: track.id,
        title: track.title,
        album: 'رياض الصالحين',
        artist: 'الشيخ محمد زين',
        duration: track.duration,
      ),
    );
    try {
      await _player.setAudioSource(source, initialPosition: start);
    } on ja.PlayerInterruptedException {
      // a newer load replaced this one: not an error
    } on ja.PlayerException catch (e) {
      throw AudioLoadFailed(e);
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration to) => _player.seek(to);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> dispose() => _player.dispose();
}
