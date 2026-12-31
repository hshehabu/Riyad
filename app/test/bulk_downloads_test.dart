import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/features/downloads/data/downloads_repository_impl.dart';
import 'package:riyad/features/downloads/domain/entities/bulk_downloads.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/downloads/domain/repositories/downloads_repository.dart';
import 'package:riyad/features/downloads/presentation/bulk_downloads_provider.dart';
import 'package:riyad/features/downloads/presentation/downloads_providers.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:shared_preferences/shared_preferences.dart';

Lesson _lesson(int n, {int size = 100}) => Lesson(
  number: n,
  audioFile: '$n.mp4',
  duration: const Duration(minutes: 40),
  sizeBytes: size,
  startPage: 9,
  startPageVerified: false,
  babs: const [1],
);

/// Finishes each lesson when the test says so and records what was asked of it.
class _ManualRepo implements DownloadsRepository {
  @override
  void playing(Lesson? lesson) {}
  @override
  void feed(Lesson lesson) {}

  final started = <int>[], kept = <int>[], discarded = <int>[];
  final _done = <int, Completer<String>>{};

  void finish(int n) => _done[n]!.complete('/lessons/$n.mp4');
  void fail(int n) => _done[n]!.completeError(Exception('offline'));

  @override
  Stream<({int lesson, double progress, String? path})> get changes => const Stream.empty();

  @override
  Future<Map<int, String>> downloaded() async => {};

  @override
  Future<Map<int, int>> partials() async => {};

  @override
  DownloadTask download(Lesson lesson, {required void Function(double progress) onProgress}) {
    final n = lesson.number;
    started.add(n);
    final done = _done[n] = Completer<String>();
    return DownloadTask(
      done: done.future,
      cancel: ({bool keepPartial = false}) {
        (keepPartial ? kept : discarded).add(n);
        done.completeError(const DownloadCancelled());
      },
    );
  }

  @override
  Future<void> delete(String path) async {}

  @override
  Future<Uri> listenUri(Lesson lesson) async => Uri.parse('http://phone/${lesson.localName}');

  @override
  Future<void> discardPartial(Lesson lesson) async => discarded.add(lesson.number);

  @override
  int sizeOf(Iterable<String> paths) => 0;
}

/// In-memory preferences, shared by two containers to imitate an app restart.
class _Prefs extends Fake implements SharedPreferencesWithCache {
  final lists = <String, List<String>>{};

  @override
  List<String>? getStringList(String key) => lists[key];

  @override
  Future<void> setStringList(String key, List<String> value) async => lists[key] = value;
}

/// Serves 10 bytes, honouring Range; the first request breaks off after 4.
class _RangeServer implements HttpClientAdapter {
  final ranges = <Object?>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    final range = options.headers['range'] as String?;
    ranges.add(range);
    final from = range == null ? 0 : int.parse(range.split('=').last.split('-').first);
    final bytes = Uint8List.fromList([for (var i = from; i < 10; i++) i]);
    return ResponseBody(
      Stream.value(ranges.length == 1 ? bytes.sublist(0, 4) : bytes),
      range == null ? 200 : 206,
      headers: {
        'content-length': ['${bytes.length}'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final lessons = [_lesson(1), _lesson(2), _lesson(3)];
  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 5));

  Future<(ProviderContainer, BulkDownloadsController, BulkView Function())> app(_ManualRepo repo, _Prefs prefs) async {
    final c = ProviderContainer(
      overrides: [downloadsRepositoryProvider.overrideWithValue(repo), preferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    await c.read(downloadsProvider.future);
    return (
      c,
      c.read(bulkDownloadsProvider.notifier),
      () => bulkView(lessons, c.read(downloadsProvider).value!, c.read(bulkDownloadsProvider)),
    );
  }

  test('a book downloads one lesson at a time until done', () async {
    final repo = _ManualRepo();
    final (_, bulk, view) = await app(repo, _Prefs());
    expect(view(), (phase: BulkPhase.idle, got: 0, size: 300));
    bulk.start(lessons);
    for (final n in [1, 2, 3]) {
      await settle();
      expect(repo.started.last, n);
      expect(view().phase, BulkPhase.running);
      repo.finish(n);
    }
    await settle();
    expect(repo.started, [1, 2, 3]);
    expect(view().phase, BulkPhase.done);
  });

  test('pause keeps the partial file, survives a restart and never resumes by itself', () async {
    final prefs = _Prefs();
    final repo = _ManualRepo();
    final (_, bulk, view) = await app(repo, prefs);
    bulk.start(lessons);
    await settle();
    bulk.pause(lessons);
    await settle();
    expect(repo.kept, [1]);
    expect(view().phase, BulkPhase.paused);

    final repo2 = _ManualRepo();
    final (_, bulk2, view2) = await app(repo2, prefs);
    await settle();
    expect(view2().phase, BulkPhase.paused);
    expect(repo2.started, isEmpty);
    bulk2.resume(lessons);
    await settle();
    expect(repo2.started, [1]);
  });

  test('pausing and resuming at once does not skip the lesson', () async {
    final repo = _ManualRepo();
    final (_, bulk, _) = await app(repo, _Prefs());
    bulk.start(lessons);
    await settle();
    bulk.pause(lessons);
    bulk.resume(lessons);
    await settle();
    expect(repo.started, [1, 1]);
  });

  test('the total is the whole book, also while only a part was asked for', () async {
    final repo = _ManualRepo();
    final (c, bulk, view) = await app(repo, _Prefs());
    BulkView part() => bulkView([lessons[0]], c.read(downloadsProvider).value!, c.read(bulkDownloadsProvider));
    bulk.start([lessons[0]]); // from another page
    await settle();
    expect(part().phase, BulkPhase.running);
    expect(view(), (phase: BulkPhase.idle, got: 0, size: 300)); // the rest can still be asked for
    bulk.start(lessons);
    await settle();
    expect(view(), (phase: BulkPhase.running, got: 0, size: 300));
    for (final n in [1, 2, 3]) {
      repo.finish(n);
      await settle();
      expect(view(), (phase: n == 3 ? BulkPhase.done : BulkPhase.running, got: n * 100, size: 300));
    }
    expect(repo.started, [1, 2, 3]);
  });

  test('a part that is finished or paused leaves the whole book to ask for', () async {
    final repo = _ManualRepo();
    final (_, bulk, view) = await app(repo, _Prefs());
    bulk.start([lessons[0]]);
    await settle();
    repo.finish(1);
    await settle();
    expect(view(), (phase: BulkPhase.idle, got: 100, size: 300));
    bulk.start([lessons[1]]);
    await settle();
    bulk.pause([lessons[1]]);
    expect(view().phase, BulkPhase.idle);
    bulk.start(lessons);
    await settle();
    expect(view(), (phase: BulkPhase.running, got: 100, size: 300));
  });

  test('a lost connection pauses; cancel keeps finished lessons and drops the rest', () async {
    final repo = _ManualRepo();
    final (c, bulk, view) = await app(repo, _Prefs());
    bulk.start(lessons);
    await settle();
    repo.finish(1);
    await settle();
    repo.fail(2);
    await settle();
    expect(view().phase, BulkPhase.paused);
    bulk.cancel(lessons);
    await settle();
    expect(view().phase, BulkPhase.idle);
    expect(view(), (phase: BulkPhase.idle, got: 100, size: 300));
    expect(repo.discarded, [2, 3]);
    expect(c.read(downloadsProvider.notifier).localPath(1), isNotNull);
  });

  test('an interrupted file continues from the byte where it stopped', () async {
    final dir = Directory.systemTemp.createTempSync('riyad');
    addTearDown(() => dir.deleteSync(recursive: true));
    final server = _RangeServer();
    final repo = DownloadsRepositoryImpl(
      urisFor: (f) => [Uri.parse('https://host/$f')],
      dio: Dio()..httpClientAdapter = server,
      homes: () async => [dir],
      lessons: () async => const [],
    );
    final l = _lesson(5, size: 10);
    final path = await repo.download(l, onProgress: (_) {}).done;
    expect(server.ranges, ['bytes=0-9', 'bytes=4-9']);
    expect(File(path).readAsBytesSync(), [for (var i = 0; i < 10; i++) i]);
  });
}
