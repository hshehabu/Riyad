import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/core/config/audio_hosts.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/features/downloads/data/downloads_repository_impl.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:riyad/features/lessons/presentation/providers/lessons_providers.dart';
import 'package:riyad/features/player/domain/entities/playback.dart';
import 'package:riyad/features/player/domain/repositories/audio_player_repository.dart';
import 'package:riyad/features/player/presentation/player_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nothing saved: every read answers null.
class _NoPreferences implements SharedPreferencesWithCache {
  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

/// The website with the addresses is left alone.
class _Hosts extends Fake implements AudioHosts {
  @override
  Future<bool> refresh() async => false;
}

/// Reads what it is given to play, as the engine does: a file, or an address.
class _Audio extends Fake implements AudioPlayerRepository {
  final loads = <(Uri, Duration)>[];
  List<int> heard = const [];
  @override
  bool playing = false;
  @override
  Duration position = Duration.zero;
  @override
  Duration? get duration => const Duration(minutes: 40);
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<PlaybackState> get stateStream => const Stream.empty();
  @override
  Stream<Duration> get cutOffStream => const Stream.empty();
  @override
  Future<void> load(AudioTrack track, {Duration start = Duration.zero}) async {
    loads.add((track.uri, start));
    position = start;
    if (track.uri.isScheme('file')) {
      heard = await File.fromUri(track.uri).readAsBytes();
      return;
    }
    final client = HttpClient();
    try {
      final request = await client.getUrl(track.uri);
      request.headers.set('range', 'bytes=0-');
      final answer = await request.close();
      if (answer.statusCode >= 400) throw AudioLoadFailed('${answer.statusCode}');
      final got = <int>[];
      await for (final piece in answer) {
        got.addAll(piece);
        if (got.length >= 100000) break; // the engine has enough to begin
      }
      heard = got.sublist(0, 100000);
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> play() async => playing = true;
  @override
  Future<void> pause() async => playing = false;
  @override
  Future<void> stop() async => playing = false;
  @override
  Future<void> setSpeed(double speed) async {}
}

Lesson _lesson(int n) => Lesson(
  number: n,
  audioFile: '00$n.mp4',
  duration: const Duration(minutes: 40),
  sizeBytes: 3000000,
  startPage: 5,
  startPageVerified: true,
  babs: const [1],
);

/// Deleting the lesson that plays: it goes on over the internet, or says that it cannot.
void main() {
  final audio = Uint8List.fromList([for (var i = 0; i < 3000000; i++) i % 251]);
  final lessons = [_lesson(1), _lesson(2)];
  final first = lessons[0], second = lessons[1];
  const at = Duration(minutes: 12);

  late Directory dir;
  late HttpServer host;
  late DownloadsRepositoryImpl repo;
  late _Audio engine;
  late ProviderContainer app;
  var down = false, asked = 0;

  setUp(() async {
    down = false;
    asked = 0;
    dir = Directory.systemTemp.createTempSync('delete');
    host = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    host.listen((r) async {
      asked++;
      if (down) {
        r.response.statusCode = 404;
        return r.response.close();
      }
      final m = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(r.headers.value('range')!)!;
      final from = int.parse(m[1]!), to = int.parse(m[2]!) + 1;
      r.response
        ..statusCode = 206
        ..headers.set('content-range', 'bytes $from-${to - 1}/${audio.length}')
        ..contentLength = to - from
        ..add(audio.sublist(from, to));
      return r.response.close();
    });
    repo = DownloadsRepositoryImpl(
      urisFor: (f) => [Uri.parse('http://127.0.0.1:${host.port}/$f')],
      homes: () async => [dir],
      lessons: () async => lessons,
      pauses: const [],
    );
    app = ProviderContainer(
      overrides: [
        preferencesProvider.overrideWithValue(_NoPreferences()),
        lessonsProvider.overrideWith((ref) async => lessons),
        downloadsRepositoryProvider.overrideWithValue(repo),
        audioHostsProvider.overrideWithValue(_Hosts()),
        audioPlayerRepositoryProvider.overrideWithValue(engine = _Audio()),
      ],
    );
    app.listen(playerProvider, (_, _) {});
    for (final l in lessons) {
      await app.read(downloadsProvider.future);
      await app.read(downloadsProvider.notifier).download(l);
    }
    await app.read(playerProvider.notifier).open(first);
    expect(engine.loads.single.$1.isScheme('file'), isTrue);
    engine.position = at;
    asked = 0;
  });
  tearDown(() async {
    app.dispose();
    await repo.close();
    await host.close(force: true);
    // A busy Windows holds a file a little longer.
    for (var i = 0; dir.existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        if (i > 200) rethrow;
      }
    }
  });

  /// Until the player is through with it: [loaded] says what it comes to.
  Future<void> delete(Lesson lesson, {bool Function()? loaded}) async {
    await app.read(downloadsProvider.notifier).delete(lesson.id);
    for (var i = 0; loaded != null && !loaded() && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }

  bool streamed() => engine.loads.length == 2 && engine.heard.length == 100000;

  test('it plays on from the same place over the internet', () async {
    await delete(first, loaded: streamed);
    expect(dir.listSync(recursive: true).where((f) => f.path.endsWith(first.audioFile)), isEmpty);
    expect(engine.loads, hasLength(2));
    expect(engine.loads.last.$1.isScheme('http'), isTrue);
    expect(engine.loads.last.$2, at);
    expect(engine.heard, audio.sublist(0, 100000));
    expect(engine.playing, isTrue);
    expect(app.read(playerProvider).lesson, first);
    expect(app.read(playerProvider).failed, isFalse);
    // Not saved whole again: that was just undone. What the player loads is not shown as a download.
    double shown() => (app.read(downloadsProvider).value![first.id]! as NotDownloaded).partial;
    expect((await repo.partials())[first.id], greaterThan(0));
    expect(shown(), 0);
    // Another lesson plays: nothing of it stays on the phone.
    await app.read(playerProvider.notifier).open(second);
    for (var i = 0; i < 40 && (await repo.partials()).isNotEmpty; i++) {
      app.read(downloadsProvider.notifier).saveWhileListening(second); // as it does now and then
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(await repo.partials(), isEmpty);
    expect(shown(), 0);
    // Wanted again after all: whole.
    await app.read(downloadsProvider.notifier).download(first);
    expect(app.read(downloadsProvider).value![first.id], isA<Downloaded>());
  });

  test('paused, it stays paused', () async {
    await engine.pause();
    await delete(first, loaded: streamed);
    expect(engine.loads.last.$1.isScheme('http'), isTrue);
    expect(engine.playing, isFalse);
    expect(app.read(playerProvider).lesson, first);
  });

  test('without internet it says so, and goes on from there once it is back', () async {
    down = true;
    await delete(first, loaded: () => app.read(playerProvider).failed);
    expect(app.read(playerProvider).lesson, first);
    expect(app.read(playerProvider).failed, isTrue);
    expect(app.read(downloadsProvider).value![first.id], isA<NotDownloaded>());
    down = false;
    await app.read(playerProvider.notifier).retry();
    expect(app.read(playerProvider).failed, isFalse);
    expect(engine.loads.last.$2, at);
    expect(engine.playing, isTrue);
  });

  test('deleting another lesson changes nothing', () async {
    await delete(second);
    expect(engine.loads, hasLength(1));
    expect(engine.playing, isTrue);
    expect(asked, 0);
  });
}
