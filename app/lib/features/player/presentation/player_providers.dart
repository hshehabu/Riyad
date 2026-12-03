import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../downloads/presentation/downloads_providers.dart';
import '../../lessons/domain/entities/lesson.dart';
import '../../lessons/presentation/providers/lessons_providers.dart';
import '../../progress/presentation/progress_providers.dart';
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

final buildAudioTrackProvider = Provider((ref) => const BuildAudioTrack(remoteUri: AudioConfig.uriFor));
final seekTargetProvider = Provider((ref) => const SeekTarget());

final positionProvider = StreamProvider<Duration>((ref) => ref.watch(audioPlayerRepositoryProvider).positionStream);
final playbackStateProvider = StreamProvider<PlaybackState>(
  (ref) => ref.watch(audioPlayerRepositoryProvider).stateStream,
);

final playerProvider = NotifierProvider<PlayerController, NowPlaying>(PlayerController.new);

class PlayerController extends Notifier<NowPlaying> {
  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);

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
        if (s.phase == PlaybackPhase.completed) audio.pause();
      }),
    ];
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

  /// Load [lesson] where the student left off and start playing.
  Future<void> open(Lesson lesson, {bool autoplay = true}) async {
    ref.read(progressProvider.notifier).opened(lesson.number);
    if (state.lesson == lesson && !state.failed) {
      if (autoplay && !_audio.playing) await _audio.play();
      return;
    }
    _save(_audio.position); // remember the previous lesson's position first
    state = NowPlaying(lesson: lesson);

    final track = ref.read(buildAudioTrackProvider)(
      lesson,
      localPath: ref.read(downloadsProvider.notifier).localPath(lesson.number),
    );
    final start = ref.read(resumePositionProvider)(ref.read(progressProvider), lesson.number, lesson.duration);
    try {
      await _audio.load(track, start: start);
      if (autoplay) unawaited(_audio.play());
    } on AudioLoadFailed {
      if (state.lesson == lesson) state = NowPlaying(lesson: lesson, failed: true);
    }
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
