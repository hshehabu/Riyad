import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:path_provider/path_provider.dart';

import '../../../core/config/app_config.dart';
import '../domain/entities/playback.dart' show AudioTrack;

/// What the buttons of the notification, the lock screen and the headphones do.
abstract interface class RemoteControls {
  Future<void> togglePlay();
  Future<void> seekTo(Duration to);
  Future<void> seekBy(Duration delta);
  Future<void> skip(int direction);
  Future<void> close();
}

/// The lesson in the notification and on the lock screen: the kitab behind it, and
/// previous, play and next, which go from lesson to lesson as they do in the app.
class LessonNotification extends BaseAudioHandler {
  static Future<LessonNotification> start() => AudioService.init(
    builder: LessonNotification.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.muhammedzain.riyad.audio',
      androidNotificationChannelName: 'Dars playback',
      androidNotificationOngoing: true,
    ),
  );

  RemoteControls? controls;
  ja.AudioPlayer? _player;
  AudioTrack? _shown;
  final _art = <String, Uri?>{};
  var _skips = (previous: false, next: false);

  /// The system reads the pictures from files. Null: without one then.
  Future<Uri?> _file(String asset) async {
    try {
      final data = await rootBundle.load(asset);
      final file = File('${(await getApplicationSupportDirectory()).path}/now_${asset.split('/').last}');
      if (!file.existsSync() || file.lengthSync() != data.lengthInBytes) {
        await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      }
      return file.uri;
    } on Object {
      return null;
    }
  }

  void follow(ja.AudioPlayer player) {
    _player = player;
    player.playbackEventStream.listen((_) => _tell(), onError: (Object _) => _tell());
    player.playingStream.listen((_) => _tell());
    player.speedStream.listen((_) => _tell());
  }

  Future<void> show(AudioTrack track) async {
    _shown = track;
    final picture = track.picture;
    final art = picture == null ? null : _art[picture] ??= await _file(picture);
    if (!identical(_shown, track)) return; // another lesson meanwhile
    mediaItem.add(
      MediaItem(
        id: track.id,
        title: track.title,
        artist: track.subtitle,
        album: ContentConfig.folder,
        duration: track.duration,
        artUri: art,
      ),
    );
  }

  set skips(({bool previous, bool next}) skips) {
    if (skips == _skips) return;
    _skips = skips;
    _tell();
  }

  void _tell() {
    final player = _player;
    if (player == null) return;
    final state = player.processingState;
    final playing = player.playing && state != ja.ProcessingState.idle && state != ja.ProcessingState.completed;
    final buttons = [
      if (_skips.previous) MediaControl.skipToPrevious,
      playing ? MediaControl.pause : MediaControl.play,
      if (_skips.next) MediaControl.skipToNext,
    ];
    playbackState.add(
      PlaybackState(
        controls: buttons,
        androidCompactActionIndices: [for (var i = 0; i < buttons.length; i++) i],
        systemActions: const {MediaAction.seek},
        processingState: switch (state) {
          ja.ProcessingState.idle => AudioProcessingState.idle,
          ja.ProcessingState.loading => AudioProcessingState.loading,
          ja.ProcessingState.buffering => AudioProcessingState.buffering,
          ja.ProcessingState.ready => AudioProcessingState.ready,
          ja.ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
      ),
    );
  }

  @override
  Future<void> play() async {
    if (_player?.playing == false) await controls?.togglePlay();
  }

  @override
  Future<void> pause() async {
    if (_player?.playing ?? false) await controls?.togglePlay();
  }

  @override
  Future<void> stop() async => controls?.close();

  @override
  Future<void> seek(Duration position) async => controls?.seekTo(position);

  @override
  Future<void> fastForward() async => controls?.seekBy(AudioConfig.skip);

  @override
  Future<void> rewind() async => controls?.seekBy(-AudioConfig.skip);

  @override
  Future<void> skipToNext() async {
    if (_skips.next) await controls?.skip(1);
  }

  @override
  Future<void> skipToPrevious() async {
    if (_skips.previous) await controls?.skip(-1);
  }
}
