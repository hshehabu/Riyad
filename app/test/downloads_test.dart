import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/domain/repositories/downloads_repository.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';

/// A download that stays stuck (no bytes, no error) until the test finishes it.
class _StuckRepo implements DownloadsRepository {
  final done = Completer<String>();
  void Function(double)? progress;
  bool cancelled = false;
  int started = 0;
  final deleted = <String>[];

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

  test('a lesson saves itself only while its page is open', () async {
    final repo = _StuckRepo();
    final c = ProviderContainer(overrides: [downloadsRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(c.dispose);
    await c.read(downloadsProvider.future);
    final ctrl = c.read(downloadsProvider.notifier);
    final page = c.read(lessonOnScreenProvider.notifier);

    ctrl.saveWhileListening(lesson); // playing from the bar, page closed: nothing more is fetched
    expect(repo.started, 0);

    page.show(7);
    ctrl.saveWhileListening(lesson);
    expect(repo.started, 1);
    expect(repo.cancelled, isFalse);

    page.hide(7); // the student went back: what is saved stays, the rest is not fetched
    expect(repo.cancelled, isTrue);
    expect(ctrl.statusOf(7), isA<NotDownloaded>());
  });
}
