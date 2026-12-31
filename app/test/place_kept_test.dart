import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:riyad/features/lessons/presentation/providers/lessons_providers.dart';
import 'package:riyad/features/player/domain/entities/playback.dart';
import 'package:riyad/features/player/domain/repositories/audio_player_repository.dart';
import 'package:riyad/features/player/presentation/player_providers.dart';
import 'package:riyad/features/progress/presentation/progress_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nothing saved yet; what is saved is taken.
class _Prefs extends Fake implements SharedPreferencesWithCache {
  @override
  Object? noSuchMethod(Invocation i) => i.memberName.toString().contains('"set') ? Future<void>.value() : null;
}

/// As the real engine: until a lesson is loaded, place and length are still those of the lesson before.
class _Audio extends Fake implements AudioPlayerRepository {
  final states = StreamController<PlaybackState>.broadcast();
  final places = StreamController<Duration>.broadcast();
  bool offline = false;
  @override
  bool playing = false;
  @override
  Duration position = Duration.zero;
  @override
  Duration buffered = Duration.zero;
  @override
  Duration? duration;
  @override
  Stream<PlaybackState> get stateStream => states.stream;
  @override
  Stream<Duration> get positionStream => places.stream;
  @override
  Stream<Duration> get cutOffStream => const Stream.empty();

  Future<void> _say(PlaybackPhase phase) async {
    states.add(PlaybackState(playing: playing, phase: phase));
    places.add(position);
    await Future<void>.delayed(Duration.zero);
  }

  @override
  Future<void> load(AudioTrack track, {Duration start = Duration.zero}) async {
    await _say(PlaybackPhase.loading);
    if (offline) throw const AudioLoadFailed('offline');
    position = start;
    duration = const Duration(minutes: 40);
    await _say(PlaybackPhase.ready);
  }

  @override
  Future<void> play() async {
    playing = true;
    await _say(PlaybackPhase.ready);
  }

  @override
  Future<void> pause() async {
    playing = false;
    await _say(PlaybackPhase.ready);
  }

  @override
  Future<void> stop() async {
    await pause();
    await _say(PlaybackPhase.idle);
  }

  @override
  Future<void> setSpeed(double speed) async {}
}

class _NoDownloads extends DownloadsController {
  int fed = 0;
  @override
  void feed(Lesson lesson) => fed++;
  @override
  Future<Map<int, DownloadStatus>> build() async => {};
  @override
  void saveWhileListening(Lesson lesson, {bool started = false}) {}
  @override
  void listeningPaused() {}
}

void main() {
  for (final closed in [true, false]) {
    for (final offline in [true, false]) {
      test('a lesson being loaded never gets the place of the one before '
          '(player closed: $closed, no internet: $offline)', () async {
        final lessons = [
          for (var n = 1; n < 3; n++)
            Lesson(
              number: n,
              audioFile: '$n.mp4',
              duration: const Duration(minutes: 40),
              sizeBytes: 100,
              startPage: n,
              startPageVerified: true,
              babs: [n],
            ),
        ];
        final audio = _Audio();
        final c = ProviderContainer(
          overrides: [
            preferencesProvider.overrideWithValue(_Prefs()),
            lessonsProvider.overrideWith((ref) async => lessons),
            audioPlayerRepositoryProvider.overrideWithValue(audio),
            downloadsProvider.overrideWith(_NoDownloads.new),
          ],
        );
        addTearDown(c.dispose);
        await c.read(lessonsProvider.future);
        final player = c.read(playerProvider.notifier);

        // Heard to its last seconds, and stopped there.
        await player.open(lessons.first);
        await pumpEventQueue();
        audio.position = const Duration(minutes: 39, seconds: 50);
        await player.togglePlay();
        expect(c.read(progressProvider).completed, {lessons.first.id});
        if (closed) await player.close();

        audio.offline = offline;
        await player.open(lessons.last);
        await pumpEventQueue();
        final progress = c.read(progressProvider);
        expect(progress.completed, {lessons.first.id});
        expect(progress.positionOf(lessons.last.id), Duration.zero);
        expect(progress.positionOf(lessons.first.id), const Duration(minutes: 39, seconds: 50));
      });
    }
  }

  test('the player asks for more when it has little sound left, and at once when it has none', () async {
    const lesson = Lesson(
      number: 1,
      babs: [],
      audioFile: '1.mp4',
      duration: Duration(minutes: 40),
      sizeBytes: 100,
      startPage: 1,
      startPageVerified: true,
    );
    final audio = _Audio()..buffered = const Duration(seconds: 50);
    final downloads = _NoDownloads();
    final c = ProviderContainer(
      overrides: [
        preferencesProvider.overrideWithValue(_Prefs()),
        lessonsProvider.overrideWith((ref) async => [lesson]),
        audioPlayerRepositoryProvider.overrideWithValue(audio),
        downloadsProvider.overrideWith(() => downloads),
      ],
    );
    addTearDown(c.dispose);
    await c.read(playerProvider.notifier).open(lesson);
    await pumpEventQueue();
    downloads.fed = 0;

    Future<void> tick(int seconds) async {
      audio.places.add(audio.position = Duration(seconds: seconds));
      await pumpEventQueue();
    }

    await tick(5); // 45 s ready
    expect(downloads.fed, 0);
    await tick(11);
    expect(downloads.fed, 1);
    await tick(12); // the engine has not told yet what came
    expect(downloads.fed, 1);

    audio.states.add(const PlaybackState(playing: true, phase: PlaybackPhase.loading)); // silence
    await pumpEventQueue();
    expect(downloads.fed, 2);

    await audio.pause();
    audio.states.add(const PlaybackState(playing: false, phase: PlaybackPhase.loading));
    await pumpEventQueue();
    expect(downloads.fed, 2); // paused: nothing is needed
  });
}
