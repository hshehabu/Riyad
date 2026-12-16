import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/audio_hosts.dart';
import '../../downloads/presentation/downloads_providers.dart';
import '../../lessons/domain/entities/lesson.dart';
import '../../lessons/presentation/providers/lessons_providers.dart';
import '../../progress/presentation/progress_providers.dart';
import '../../settings/domain/entities/app_settings.dart';
import '../../settings/presentation/settings_providers.dart';
import '../data/just_audio_player_repository.dart';
import '../domain/entities/playback.dart';
import '../domain/repositories/audio_player_repository.dart';
import '../domain/usecases/build_audio_track.dart';

/// The single audio engine of the app.
final audioPlayerRepositoryProvider = Provider<AudioPlayerRepository>((ref) {
  final player = JustAudioPlayerRepository();
  ref.onDispose(player.dispose);
  return player;
});

final buildAudioTrackProvider = Provider((ref) => BuildAudioTrack(remoteUris: ref.watch(audioHostsProvider).urisFor));
final seekTargetProvider = Provider((ref) => const SeekTarget());

final positionProvider = StreamProvider<Duration>((ref) => ref.watch(audioPlayerRepositoryProvider).positionStream);
final playbackStateProvider = StreamProvider<PlaybackState>(
  (ref) => ref.watch(audioPlayerRepositoryProvider).stateStream,
);

final playerProvider = NotifierProvider<PlayerController, NowPlaying>(PlayerController.new);

class PlayerController extends Notifier<NowPlaying> {
  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);

  /// The loaded lesson comes from the network (not a downloaded file).
  bool _streaming = false;

  AudioPlayerRepository get _audio => ref.read(audioPlayerRepositoryProvider);

  @override
  NowPlaying build() {
    final audio = ref.watch(audioPlayerRepositoryProvider);
    audio.setSpeed(ref.read(settingsProvider).speed);
    final subs = [
      audio.positionStream.listen((pos) {
        if (DateTime.now().difference(_lastSave) >= AudioConfig.saveEvery) _save(pos);
      }),
      audio.stateStream.listen((s) {
        if (!s.playing || s.phase == PlaybackPhase.completed) _save(audio.position);
        if (s.phase == PlaybackPhase.completed && s.playing) _onEnd();
      }),
    ];
    // A download of the lesson being played finished: continue from the file.
    ref.listen(downloadsProvider, (_, _) => _useDownloadedFile());
    ref.onDispose(() {
      for (final s in subs) {
        s.cancel();
      }
    });
    return const NowPlaying();
  }

  void _save(Duration position) {
    final lesson = state.lesson;
    if (lesson == null) return;
    _lastSave = DateTime.now();
    ref.read(progressProvider.notifier).record(lesson.number, position, _audio.duration ?? lesson.duration);
  }

  /// The lesson played to its end.
  void _onEnd() {
    final lesson = state.lesson;
    final all = ref.read(lessonsProvider).value;
    switch (ref.read(settingsProvider).repeat) {
      case LessonRepeat.one when lesson != null:
        _audio.seek(Duration.zero); // still playing, so it starts again
      case LessonRepeat.all when lesson != null && all != null:
        final first = all.first;
        final next = ref.read(adjacentLessonProvider)(all, lesson, 1) ?? first;
        next == lesson ? _audio.seek(Duration.zero) : unawaited(open(next));
      case _:
        _audio.pause();
    }
  }

  /// Load [lesson] where the student left off and start playing. When it is already
  /// the loaded lesson nothing changes: a paused lesson stays paused (opening the
  /// page from the now-playing bar only shows the kitab).
  Future<void> open(Lesson lesson, {bool autoplay = true}) async {
    ref.read(progressProvider.notifier).opened(lesson.number);
    if (state.lesson == lesson && !state.failed) return _useDownloadedFile();
    _save(_audio.position); // remember the previous lesson's position first
    state = NowPlaying(lesson: lesson);

    // Right after start-up the list of downloaded files may still be loading;
    // wait for it, or a downloaded lesson would be streamed.
    final downloads = ref.read(downloadsProvider.notifier);
    await ref.read(downloadsProvider.future);
    if (state.lesson != lesson) return; // another lesson was opened meanwhile
    final localPath = downloads.localPath(lesson.number);
    final track = ref.read(buildAudioTrackProvider)(lesson, localPath: localPath);
    final start = ref.read(resumePositionProvider)(ref.read(progressProvider), lesson.number, lesson.duration);
    try {
      _streaming = localPath == null;
      await _audio.load(track, start: start);
      if (autoplay) unawaited(_audio.play());
    } on AudioLoadFailed {
      // The audio may have moved since the app was started: be ready for "try again".
      if (_streaming) unawaited(ref.read(audioHostsProvider).refresh());
      if (state.lesson == lesson) state = NowPlaying(lesson: lesson, failed: true);
    }
  }

  /// Switch the loaded lesson from the stream to its downloaded file, at the same
  /// position and play/pause state, so seeking no longer needs the network.
  Future<void> _useDownloadedFile() async {
    final lesson = state.lesson;
    if (lesson == null || !_streaming || state.failed) return;
    final path = ref.read(downloadsProvider.notifier).localPath(lesson.number);
    if (path == null) return;
    _streaming = false;
    final wasPlaying = _audio.playing, at = _audio.position;
    final build = ref.read(buildAudioTrackProvider);
    try {
      await _audio.load(build(lesson, localPath: path), start: at);
    } on AudioLoadFailed {
      _streaming = true; // unreadable file: go back to the stream
      try {
        await _audio.load(build(lesson), start: at);
      } on AudioLoadFailed {
        if (state.lesson == lesson) state = NowPlaying(lesson: lesson, failed: true);
        return;
      }
    }
    if (wasPlaying && state.lesson == lesson) unawaited(_audio.play());
  }

  Future<void> retry() async {
    final lesson = state.lesson;
    if (lesson == null) return;
    state = const NowPlaying();
    await open(lesson);
  }

  Future<void> togglePlay() => _audio.playing ? _audio.pause() : _audio.play();

  Future<void> seekBy(Duration delta) => _audio.seek(
    ref.read(seekTargetProvider)(_audio.position, delta, _audio.duration ?? state.lesson?.duration ?? Duration.zero),
  );

  Future<void> seekTo(Duration to) => _audio.seek(to);

  Future<void> setSpeed(double speed) async {
    await _audio.setSpeed(speed);
    ref.read(settingsProvider.notifier).setSpeed(speed);
  }

  /// Open the previous (-1) or next (+1) lesson.
  Future<void> skip(int direction) async {
    final current = state.lesson;
    final all = ref.read(lessonsProvider).value;
    if (current == null || all == null) return;
    final next = ref.read(adjacentLessonProvider)(all, current, direction);
    if (next != null) await open(next);
  }
}
