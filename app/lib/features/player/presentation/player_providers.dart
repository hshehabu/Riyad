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
import '../../study/presentation/study_providers.dart';

/// The single audio engine of the app.
final audioPlayerRepositoryProvider = Provider<AudioPlayerRepository>((ref) {
  final player = JustAudioPlayerRepository();
  ref.onDispose(player.dispose);
  return player;
});

final buildAudioTrackProvider = Provider((ref) => const BuildAudioTrack());
final seekTargetProvider = Provider((ref) => const SeekTarget());

final positionProvider = StreamProvider<Duration>((ref) => ref.watch(audioPlayerRepositoryProvider).positionStream);
final playbackStateProvider = StreamProvider<PlaybackState>(
  (ref) => ref.watch(audioPlayerRepositoryProvider).stateStream,
);

final playerProvider = NotifierProvider<PlayerController, NowPlaying>(PlayerController.new);

class PlayerController extends Notifier<NowPlaying> {
  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);

  DateTime _lastSaving = DateTime.fromMillisecondsSinceEpoch(0);

  AudioPlayerRepository get _audio => ref.read(audioPlayerRepositoryProvider);

  @override
  NowPlaying build() {
    final audio = ref.watch(audioPlayerRepositoryProvider);
    audio.setSpeed(ref.read(settingsProvider).speed);
    final subs = [
      audio.positionStream.listen((pos) {
        if (DateTime.now().difference(_lastSave) >= AudioConfig.saveEvery) _save(pos);
        // The connection may be back.
        if (audio.playing && DateTime.now().difference(_lastSaving) >= AudioConfig.retrySaving) _saveAudio();
      }),
      audio.stateStream.listen((s) {
        if (!s.playing || s.phase == PlaybackPhase.completed) _save(audio.position);
        if (s.phase == PlaybackPhase.completed && s.playing) _onEnd();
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
    ref.read(progressProvider.notifier).record(lesson.id, position, _audio.duration ?? lesson.duration);
  }

  /// Keep what is being listened to on the phone (see [DownloadsController.saveWhileListening]).
  void _saveAudio() {
    final lesson = state.lesson;
    if (lesson == null || state.failed) return;
    _lastSaving = DateTime.now();
    ref.read(downloadsProvider.notifier).saveWhileListening(lesson);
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
    ref.read(progressProvider.notifier).opened(lesson.id);
    if (state.lesson == lesson && !state.failed) return;
    _save(_audio.position); // remember the previous lesson's position first
    state = NowPlaying(lesson: lesson);

    // Right after start-up the list of downloaded files may still be loading;
    // wait for it, or a downloaded lesson would be streamed.
    final downloads = ref.read(downloadsProvider.notifier);
    await ref.read(downloadsProvider.future);
    if (state.lesson != lesson) return; // another lesson was opened meanwhile
    final localPath = downloads.localPath(lesson.id);
    final uri = localPath != null ? Uri.file(localPath) : await ref.read(downloadsRepositoryProvider).listenUri(lesson);
    if (state.lesson != lesson) return;
    final track = ref.read(buildAudioTrackProvider)(lesson, uri);
    final start = ref.read(resumePositionProvider)(ref.read(progressProvider), lesson.id, lesson.duration);
    try {
      await _audio.load(track, start: start);
      if (state.lesson != lesson) return;
      _saveAudio(); // only now: the player's place comes first
      if (autoplay) unawaited(_audio.play());
    } on AudioLoadFailed {
      // The audio may have moved since the app was started: be ready for "try again".
      if (localPath == null) unawaited(ref.read(audioHostsProvider).refresh());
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
    if (next != null && ref.read(lockedByProvider(next.id)) == null) await open(next);
  }
}
