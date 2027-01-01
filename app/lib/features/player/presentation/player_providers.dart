import 'dart:async';
import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/audio_hosts.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../downloads/domain/entities/download_status.dart';
import '../../downloads/presentation/downloads_providers.dart';
import '../../lessons/domain/entities/lesson.dart';
import '../../lessons/presentation/providers/lessons_providers.dart';
import '../../progress/presentation/progress_providers.dart';
import '../../settings/domain/entities/app_settings.dart';
import '../../settings/presentation/settings_providers.dart';
import '../data/just_audio_player_repository.dart';
import '../data/lesson_notification.dart';
import '../domain/entities/playback.dart';
import '../domain/repositories/audio_player_repository.dart';
import '../domain/usecases/build_audio_track.dart';
import '../../study/presentation/study_providers.dart';

/// Set in main(); null in tests.
final lessonNotificationProvider = Provider<LessonNotification?>((ref) => null);

/// The single audio engine of the app.
final audioPlayerRepositoryProvider = Provider<AudioPlayerRepository>((ref) {
  final player = JustAudioPlayerRepository(ref.watch(lessonNotificationProvider));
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

class PlayerController extends Notifier<NowPlaying> implements RemoteControls {
  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);

  DateTime _lastSaving = DateTime.fromMillisecondsSinceEpoch(0);

  DateTime _lastFeed = DateTime.fromMillisecondsSinceEpoch(0);

  bool _playing = false;

  /// A lesson is being loaded.
  bool _opening = false;

  /// The lesson being opened was just deleted from the phone: playing it does not save it again.
  bool _deleted = false;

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
        // The engine tells only once a second what it holds: asked sooner it would get more than it needs.
        if (audio.playing &&
            DateTime.now().difference(_lastFeed) >= AudioConfig.feedEvery &&
            audio.buffered - pos < AudioConfig.runsLow) {
          _feed();
        }
      }),
      audio.stateStream.listen((s) {
        final playing = s.playing && s.phase != PlaybackPhase.completed;
        if (playing != _playing) {
          _playing = playing;
          if (!s.playing) _setStarts(false);
          playing ? _saveAudio(started: true) : ref.read(downloadsProvider.notifier).listeningPaused();
        }
        // It waits for sound; its place stands still, so nothing else would tell.
        if (s.playing && s.phase == PlaybackPhase.loading) _feed();
        if (!s.playing || s.phase == PlaybackPhase.completed) _save(audio.position);
        if (s.phase == PlaybackPhase.completed && s.playing) _onEnd();
      }),
      audio.cutOffStream.listen((at) {
        if (state.lesson == null || _opening) return;
        _save(at);
        state = NowPlaying(lesson: state.lesson, failed: true);
      }),
    ];
    // Step by step turned on in the middle of a lesson that now has to wait.
    ref.listen(settingsProvider.select((s) => s.stepByStep), (_, on) {
      final lesson = state.lesson;
      if (on && lesson != null && ref.read(lockedByProvider(lesson.id)) != null) close();
    });
    // The lesson that plays was deleted from the phone: it goes on over the internet. The engine would
    // still look for the file, at the latest when the student jumps to another place.
    ref.listen(downloadsProvider, (before, now) {
      final id = state.lesson?.id;
      if (state.failed || now.value == null || before?.value?[id] is! Downloaded) return;
      if (now.value![id] is! Downloaded) unawaited(_reopen());
    });
    ref.onDispose(() {
      for (final s in subs) {
        s.cancel();
      }
    });
    return const NowPlaying();
  }

  /// While a lesson is being loaded the engine still tells the place of the one before.
  void _save(Duration position) {
    final lesson = state.lesson;
    if (lesson == null || _opening) return;
    _lastSave = DateTime.now();
    ref.read(progressProvider.notifier).record(lesson.id, position, _audio.duration ?? lesson.duration);
  }

  /// Saving goes with the audio: on while it plays, wherever the student is in the app.
  void _saveAudio({bool started = false}) {
    final lesson = state.lesson;
    if (lesson == null || state.failed) return;
    _lastSaving = DateTime.now();
    ref.read(downloadsProvider.notifier).saveWhileListening(lesson, started: started);
  }

  /// A lesson whose download was stopped still has to be heard: a little more of it.
  void _feed() {
    final lesson = state.lesson;
    if (lesson == null || state.failed) return;
    _lastFeed = DateTime.now();
    ref.read(downloadsProvider.notifier).feed(lesson);
  }

  /// The lesson played to its end. It repeats only while the choice is to listen: with
  /// the kitab there is no such button.
  void _onEnd() {
    final lesson = state.lesson;
    final all = ref.read(lessonsProvider).value;
    final settings = ref.read(settingsProvider);
    switch (settings.mode == StudyMode.audio ? settings.repeat : LessonRepeat.off) {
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
    state = NowPlaying(lesson: lesson, starts: autoplay);
    _opening = true;
    final saves = !_deleted;
    _deleted = false;

    // Right after start-up the list of downloaded files may still be loading;
    // wait for it, or a downloaded lesson would be streamed.
    final downloads = ref.read(downloadsProvider.notifier);
    await ref.read(downloadsProvider.future);
    if (state.lesson != lesson) return; // another lesson was opened meanwhile
    final localPath = downloads.localPath(lesson.id);
    final uri = localPath != null ? Uri.file(localPath) : await ref.read(downloadsRepositoryProvider).listenUri(lesson);
    if (state.lesson != lesson) return;
    final t = lookupAppLocalizations(Locale(ref.read(settingsProvider).languageCode));
    final track = ref.read(buildAudioTrackProvider)(
      lesson,
      uri,
      title: [t.lessonN(lesson.number), ?(lesson.isIntroduction ? t.introduction : lesson.babName)].join(' · '),
      teacher: t.teacher,
    );
    final start = ref.read(resumePositionProvider)(ref.read(progressProvider), lesson.id, lesson.duration);
    try {
      await _audio.load(track, start: start);
      if (state.lesson != lesson) return;
      _opening = false;
      // Only now: the player's place comes first.
      if (state.starts || _audio.playing) _saveAudio(started: saves);
      if (state.starts) {
        unawaited(_audio.play());
        state = NowPlaying(lesson: lesson);
      }
    } on AudioLoadFailed {
      if (state.lesson == lesson) _opening = false;
      // The audio may have moved since the app was started: be ready for "try again".
      if (localPath == null) unawaited(ref.read(audioHostsProvider).refresh());
      if (state.lesson == lesson) state = NowPlaying(lesson: lesson, failed: true);
    }
  }

  /// The same lesson from the same place, playing or paused as it was.
  Future<void> _reopen() async {
    final lesson = state.lesson!;
    final plays = _audio.playing || state.starts;
    _save(_audio.position);
    state = const NowPlaying();
    _deleted = true;
    await open(lesson, autoplay: plays);
  }

  Future<void> retry() async {
    final lesson = state.lesson;
    if (lesson == null) return;
    state = const NowPlaying();
    await open(lesson);
  }

  /// Stop and put the player away. The place in the lesson is kept.
  @override
  Future<void> close() async {
    _save(_audio.position);
    ref.read(downloadsProvider.notifier).listeningPaused();
    state = const NowPlaying();
    await _audio.stop();
  }

  void _setStarts(bool starts) {
    if (_opening && starts != state.starts) state = NowPlaying(lesson: state.lesson, starts: starts);
  }

  @override
  Future<void> togglePlay() async {
    if (state.failed) return retry();
    if (_opening) _setStarts(!state.starts);
    if (_audio.playing) return _audio.pause();
    if (_opening) return;
    // Played to its end: play hears it again from the start.
    if (ref.read(playbackStateProvider).value?.phase == PlaybackPhase.completed) await _audio.seek(Duration.zero);
    await _audio.play();
  }

  @override
  Future<void> seekBy(Duration delta) => seekTo(
    ref.read(seekTargetProvider)(_audio.position, delta, _audio.duration ?? state.lesson?.duration ?? Duration.zero),
  );

  @override
  Future<void> seekTo(Duration to) async {
    if (state.failed) _save(to); // "try again" starts there
    await _audio.seek(to);
  }

  /// Moves the place in [lesson], which may not be playing yet: then it starts there later.
  Future<void> seekLesson(Lesson lesson, Duration to) async {
    if (state.lesson == lesson) return seekTo(to);
    ref.read(progressProvider.notifier).record(lesson.id, to, lesson.duration);
  }

  Future<void> seekIn(Lesson lesson, Duration delta) async {
    if (state.lesson == lesson) return seekBy(delta);
    final at = ref.read(progressProvider).positionOf(lesson.id);
    return seekLesson(lesson, ref.read(seekTargetProvider)(at, delta, lesson.duration));
  }

  Future<void> setSpeed(double speed) async {
    await _audio.setSpeed(speed);
    ref.read(settingsProvider.notifier).setSpeed(speed);
  }

  /// Open the previous (-1) or next (+1) lesson.
  @override
  Future<void> skip(int direction) async {
    final current = state.lesson;
    final all = ref.read(lessonsProvider).value;
    if (current == null || all == null) return;
    final next = ref.read(adjacentLessonProvider)(all, current, direction);
    if (next != null && ref.read(lockedByProvider(next.id)) == null) await open(next);
  }
}
