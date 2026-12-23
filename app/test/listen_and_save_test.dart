import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/features/downloads/data/byte_ranges.dart';
import 'package:riyad/features/downloads/data/downloads_repository_impl.dart';
import 'package:riyad/features/downloads/domain/entities/download_status.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';

/// The audio host: counts every byte it sends, can break off, and answers with the
/// same broken range header as ours.
class _Host {
  _Host(this.audio);

  final Uint8List audio;
  late HttpServer server;
  int sent = 0;
  int requests = 0;
  bool down = false;
  int? cutAfter;

  /// Wait between pieces, so a test can act in the middle.
  Duration pace = Duration.zero;

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) => _answer(r).catchError((Object _) {}));
  }

  Uri uri(String file) => Uri.parse('http://127.0.0.1:${server.port}/$file');

  Future<void> _answer(HttpRequest r) async {
    requests++;
    if (down) {
      r.response.statusCode = 503;
      return r.response.close();
    }
    final m = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(r.headers.value('range')!)!;
    final from = int.parse(m[1]!), to = min(int.parse(m[2]!) + 1, audio.length);
    r.response
      ..statusCode = 206
      ..bufferOutput = false
      ..headers.set('content-range', 'bytes NaN-${audio.length - 1}/${audio.length}')
      ..contentLength = to - from;
    var here = 0;
    for (var at = from; at < to; at += 16384) {
      if (down || (cutAfter != null && here >= cutAfter!)) {
        cutAfter = null;
        return r.response.addStream(Stream.error('cut')); // closes the connection
      }
      final piece = audio.sublist(at, min(at + 16384, to));
      r.response.add(piece);
      await r.response.flush();
      sent += piece.length;
      here += piece.length;
      if (pace > Duration.zero) await Future<void>.delayed(pace);
    }
    await r.response.close();
  }
}

void main() {
  const size = 3 * 1024 * 1024 + 777;
  final random = Random(1);
  final audio = Uint8List.fromList([for (var i = 0; i < size; i++) random.nextInt(256)]);
  const lesson = Lesson(
    number: 7,
    audioFile: '007.mp4',
    duration: Duration(minutes: 40),
    sizeBytes: size,
    startPage: 9,
    startPageVerified: true,
    babs: [],
  );

  late Directory dir;
  late _Host host;
  late DownloadsRepositoryImpl repo;
  final open = <DownloadsRepositoryImpl>[];
  final client = HttpClient();

  /// A fresh start of the app on the same files.
  DownloadsRepositoryImpl startApp() {
    final r = DownloadsRepositoryImpl(
      urisFor: (f) => [host.uri(f)],
      homes: () async => [dir],
      lessons: () async => [lesson],
    );
    open.add(r);
    return repo = r;
  }

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('listen');
    host = _Host(audio);
    await host.start();
    startApp();
  });
  tearDown(() async {
    for (final r in open) {
      await r.close();
    }
    open.clear();
    await host.server.close(force: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    dir.deleteSync(recursive: true);
  });

  /// What the player does: ask for everything from [from] on, and stop after [take] bytes.
  Future<Uint8List> listen({int from = 0, int? take, bool playing = true}) async {
    if (playing) repo.playing(lesson);
    final request = await client.getUrl(await repo.listenUri(lesson));
    if (from > 0) request.headers.set('range', 'bytes=$from-');
    final response = await request.close();
    expect(response.statusCode, from > 0 ? 206 : 200);
    expect(response.contentLength, size - from);
    final out = BytesBuilder();
    await for (final piece in response) {
      out.add(piece);
      if (take != null && out.length >= take) break;
    }
    return out.takeBytes();
  }

  test('byte ranges join, and know what is missing', () {
    final r = ByteRanges()
      ..add(10, 20)
      ..add(30, 40)
      ..add(0, 5);
    expect(r.parts, [(0, 5), (10, 20), (30, 40)]);
    expect(r.missing(0, 50), 5);
    expect(r.missing(12, 50), 20);
    expect(r.nextAfter(5, 50), 10);
    expect(r.nextAfter(45, 50), 50);
    r.add(5, 30);
    expect(r.parts, [(0, 40)]);
    expect(r.missing(0, 40), isNull);
    expect(r.bytes, 40);
  });

  test('hearing a whole lesson saves it: nothing is fetched twice, then nothing at all', () async {
    expect(await listen(), audio);
    expect((await repo.download(lesson, onProgress: (_) {}).done), endsWith(lesson.savedAs)); // the last step
    expect(host.sent, size);
    final saved = await repo.downloaded();
    expect(saved.keys, [7]);
    expect(File(saved[7]!).readAsBytesSync(), audio);
    expect(dir.listSync(recursive: true).whereType<File>(), hasLength(1));

    host.down = true;
    expect(await listen(from: 1000000), audio.sublist(1000000));
    expect(host.sent, size);
  });

  test('what was heard is there after closing the app, without a connection', () async {
    await listen(take: 1200000);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final had = (await repo.partials())[7]!;
    expect(had, greaterThanOrEqualTo(1200000));

    startApp();
    host.down = true;
    final before = host.sent;
    expect((await listen(take: 1000000)).sublist(0, 1000000), audio.sublist(0, 1000000));
    expect(host.sent, before);

    host.down = false;
    expect(await repo.download(lesson, onProgress: (_) {}).done, endsWith(lesson.savedAs));
    expect(File((await repo.downloaded())[7]!).readAsBytesSync(), audio);
    expect(host.sent - before, size - had); // only the rest
  });

  test('a jump ahead plays at once, and the gap is filled later', () async {
    host.pace = const Duration(milliseconds: 2);
    final done = repo.download(lesson, onProgress: (_) {});
    await listen(take: 200000);
    expect((await listen(from: 2500000, take: 100000)).sublist(0, 100000), audio.sublist(2500000, 2600000));
    expect((await repo.partials())[7], lessThan(1200000)); // did not wait for what is between
    await done.done;
    expect(File((await repo.downloaded())[7]!).readAsBytesSync(), audio);
  });

  test('a connection that breaks off goes on where it stopped', () async {
    host.cutAfter = 700000;
    await repo.download(lesson, onProgress: (_) {}).done;
    expect(File((await repo.downloaded())[7]!).readAsBytesSync(), audio);
    expect(host.requests, 2);
  });

  test('without a connection, what is not saved fails at once instead of hanging', () async {
    host.down = true;
    final response = await (await client.getUrl(await repo.listenUri(lesson))).close();
    expect(response.statusCode, 503);
    await response.drain<void>();
    await expectLater(repo.download(lesson, onProgress: (_) {}).done, throwsA(anything));

    host.down = false;
    expect(await listen(), audio);
  });

  test('paused, only a small reserve is fetched, however much the player takes; then it goes on', () async {
    host.pace = const Duration(milliseconds: 1);
    // The host goes on counting after the connection is closed: what is saved tells.
    Future<int> saved() async => (await repo.partials()).values.single;
    Future<int> settled() async {
      // Until nothing more has come for a while: a busy computer needs longer to get there.
      var (last, same) = (-1, 0);
      for (var i = 0; i < 100 && same < 7; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final now = await saved();
        same = now == last ? same + 1 : 0;
        last = now;
      }
      expect(same, 7, reason: 'still downloading');
      return last;
    }

    final heard = listen(playing: false); // opened, not started
    expect(await settled(), inInclusiveRange(1000000, 1600000));

    repo.playing(lesson);
    final task = repo.download(lesson, onProgress: (_) {});
    while (await saved() < 1900000) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    repo.playing(null);
    task.cancel(keepPartial: true);
    await expectLater(task.done, throwsA(isA<DownloadCancelled>()));
    expect(await settled(), lessThan(2800000));

    repo.playing(lesson);
    expect(await heard, audio); // the same reading, without a break
  });

  test('cancelling a download does not stop the listening', () async {
    host.pace = const Duration(milliseconds: 1);
    final task = repo.download(lesson, onProgress: (_) {});
    final heard = listen();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    task.cancel();
    await expectLater(task.done, throwsA(isA<DownloadCancelled>()));
    expect(await heard, audio);
  });

  test('cancelling when nobody listens leaves nothing behind', () async {
    host.pace = const Duration(milliseconds: 2);
    final task = repo.download(lesson, onProgress: (_) {});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    task.cancel();
    await expectLater(task.done, throwsA(isA<DownloadCancelled>()));
    expect(dir.listSync(recursive: true).whereType<File>(), isEmpty);
  });

  test('an unfinished download of the version before goes on', () async {
    File('${dir.path}/007.mp4.part').writeAsBytesSync(audio.sublist(0, 2000000));
    expect(await repo.partials(), {7: 2000000});
    await repo.download(lesson, onProgress: (_) {}).done;
    expect(File('${dir.path}/007.mp4').readAsBytesSync(), audio);
    expect(host.sent, size - 2000000);
  });

  test('lessons in both folders are found; the hidden one empties itself at the next start', () async {
    final seen = Directory('${dir.path}/seen')..createSync(), hidden = Directory('${dir.path}/hidden')..createSync();
    DownloadsRepositoryImpl start() {
      final r = DownloadsRepositoryImpl(
        urisFor: (f) => [host.uri(f)],
        homes: () async => [seen, hidden],
        lessons: () async => [lesson],
      );
      open.add(r);
      return r;
    }

    final old = File('${hidden.path}/${lesson.localName}')..writeAsBytesSync(audio);
    expect((await start().downloaded()).values.single, endsWith('hidden/${lesson.localName}'));

    final copy = File('${seen.path}/${lesson.savedAs}');
    copy.parent.createSync(recursive: true);
    copy.writeAsBytesSync(audio); // what _gather leaves
    expect((await start().downloaded()).values.single, endsWith('seen/${lesson.savedAs}'));
    expect(old.existsSync(), isFalse);

    await start().delete('${seen.path}/${lesson.savedAs}'.replaceAll(r'\', '/'));
    expect(await start().downloaded(), isEmpty);
  });

  test('what the player reads ahead is told too, also the last of it', () async {
    final told = <double>[];
    String? path;
    final sub = repo.changes.listen((c) {
      told.add(c.progress);
      path = c.path;
    });
    await listen();
    await repo.download(lesson, onProgress: (_) {}).done; // Windows renames only after the reading
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(told.first, lessThan(0.5));
    expect(told.last, 1);
    expect(path, endsWith(lesson.savedAs));
  });

  test('jumping to the end, pausing and jumping back never sticks, and the whole lesson is saved', () async {
    final end = await listen(from: size - 60000); // jump to the last seconds and hear them out
    expect(end, audio.sublist(size - 60000));
    repo.playing(null); // paused there
    final back = await listen(from: 1000000, take: 100000, playing: false); // moved back while paused
    expect(back.sublist(0, 100000), audio.sublist(1000000, 1100000));
    final rest = await listen(from: 1000000).timeout(const Duration(seconds: 20)); // play to the end
    expect(rest, audio.sublist(1000000));
    // The download that playing started goes on to the end, holes and all.
    final saved = await repo.download(lesson, onProgress: (_) {}).done.timeout(const Duration(seconds: 20));
    expect(File(saved).readAsBytesSync(), audio);
  });
}
