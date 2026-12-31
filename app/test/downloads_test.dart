import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/domain/repositories/downloads_repository.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoPreferences implements SharedPreferencesWithCache {
  @override
  Object? noSuchMethod(Invocation invocation) =>
      invocation.memberName.toString().contains('"set') ? Future<void>.value() : null;
}

/// A download that stays stuck (no bytes, no error) until the test finishes it.
class _StuckRepo implements DownloadsRepository {
  Lesson? heard;
  final fed = <int>[];
  @override
  void playing(Lesson? lesson) => heard = lesson;
  @override
  void feed(Lesson lesson) => fed.add(lesson.id);

  final done = Completer<String>();
  void Function(double)? progress;
  bool cancelled = false;
  int started = 0;
  final deleted = <String>[];

  @override
  Stream<({int lesson, double progress, String? path})> get changes => const Stream.empty();

  @override
  Future<Map<int, String>> downloaded() async => {};

  @override
  Future<Map<int, int>> partials() async => {};

  @override
  DownloadTask download(Lesson lesson, {required void Function(double progress) onProgress}) {
    progress = onProgress;
    started++;
    return DownloadTask(
      done: done.future,
      cancel: ({bool keepPartial = false}) => cancelled = true,
    ); // ignores the cancel, like a dead connection
  }

  @override
  Future<void> delete(String path) async => deleted.add(path);

  @override
  Future<Uri> listenUri(Lesson lesson) async => Uri.parse('http://phone/${lesson.localName}');

  @override
  Future<void> discardPartial(Lesson lesson) async {}

  @override
  int sizeOf(Iterable<String> paths) => 0;
}

void main() {
  const lesson = Lesson(
    number: 7,
    audioFile: '007.mp4',
    duration: Duration(minutes: 40),
    sizeBytes: 1,
    startPage: 9,
    startPageVerified: false,
    babs: [1],
  );

  test('stop discards a stuck download at once, and late progress cannot bring it back', () async {
    final repo = _StuckRepo();
    final c = ProviderContainer(overrides: [downloadsRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(c.dispose);
    await c.read(downloadsProvider.future);
    final ctrl = c.read(downloadsProvider.notifier);

    unawaited(ctrl.download(lesson));
    await Future<void>.delayed(Duration.zero);
    repo.progress!(0.3);
    expect(ctrl.statusOf(7), isA<Downloading>());

    ctrl.cancel(lesson);
    expect(repo.cancelled, isTrue);
    expect(ctrl.statusOf(7), isA<NotDownloaded>());

    repo.progress!(0.4); // a chunk that was already on its way
    expect(ctrl.statusOf(7), isA<NotDownloaded>());

    repo.done.complete('/lessons/007.mp4'); // finished anyway: the file is removed
    await Future<void>.delayed(Duration.zero);
    expect(ctrl.statusOf(7), isA<NotDownloaded>());
    expect(repo.deleted, ['/lessons/007.mp4']);
  });

  test('as in Telegram: a download started by play goes on through pause; the cross stops it', () async {
    final repo = _StuckRepo();
    final c = ProviderContainer(
      overrides: [
        downloadsRepositoryProvider.overrideWithValue(repo),
        preferencesProvider.overrideWithValue(_NoPreferences()),
      ],
    );
    addTearDown(c.dispose);
    await c.read(downloadsProvider.future);
    final ctrl = c.read(downloadsProvider.notifier);

    ctrl.saveWhileListening(lesson, started: true);
    await Future<void>.delayed(Duration.zero);
    expect(repo.started, 1);
    repo.progress!(0.3);

    ctrl.listeningPaused(); // paused: the download goes on
    expect(repo.cancelled, isFalse);
    expect(ctrl.statusOf(7), isA<Downloading>());

    ctrl.stop(7); // the cross: it stops, and what is here stays
    expect(repo.cancelled, isTrue);
    expect((ctrl.statusOf(7) as NotDownloaded).partial, 0.3);
    ctrl.saveWhileListening(lesson); // still playing: not again by itself
    expect(repo.started, 1);
    expect(repo.heard, isNull); // the player is not let loose on it
    ctrl.saveWhileListening(lesson, started: true); // paused and played again: still stopped
    expect(repo.started, 1);
    expect(repo.heard, isNull);
    unawaited(ctrl.download(lesson)); // only the arrow goes on
    expect(repo.started, 2);
    ctrl.saveWhileListening(lesson);
    expect(repo.heard, lesson);
  });
}
