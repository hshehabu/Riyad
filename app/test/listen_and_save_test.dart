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
    final r = DownloadsRepositoryImpl(urisFor: (f) => [host.uri(f)], directory: dir);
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
  Future<Uint8List> listen({int from = 0, int? take}) async {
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
    expect((await repo.download(lesson, onProgress: (_) {}).done), endsWith('007.mp4')); // the last step
    expect(host.sent, size);
    final saved = await repo.downloaded();
    expect(saved.keys, [7]);
    expect(File(saved[7]!).readAsBytesSync(), audio);
    expect(dir.listSync(), hasLength(1));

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
    expect(await repo.download(lesson, onProgress: (_) {}).done, endsWith('007.mp4'));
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
    expect(dir.listSync(), isEmpty);
  });

  test('an unfinished download of the version before goes on', () async {
    File('${dir.path}/007.mp4.part').writeAsBytesSync(audio.sublist(0, 2000000));
    expect(await repo.partials(), {7: 2000000});
    await repo.download(lesson, onProgress: (_) {}).done;
    expect(File('${dir.path}/007.mp4').readAsBytesSync(), audio);
    expect(host.sent, size - 2000000);
  });
}
