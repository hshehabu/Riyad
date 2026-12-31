import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/features/downloads/data/byte_ranges.dart';
import 'package:riyad/features/downloads/data/downloads_repository_impl.dart';
import 'package:riyad/features/downloads/data/lesson_file.dart';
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

  /// The bytes of every answer.
  final asked = <(int, int)>[];
  bool down = false;
  int? cutAfter;

  /// So many requests fail for a moment, as the bucket does now and then.
  int hiccups = 0;

  /// A web page comes instead of the audio.
  bool page = false;

  /// Any of these by chance, again and again.
  Random? trouble;

  /// Wait between pieces, so a test can act in the middle.
  Duration pace = Duration.zero;

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) => _answer(r).catchError((Object _) {}));
  }

  Uri uri(String file) => Uri.parse('http://127.0.0.1:${server.port}/$file');

  Future<void> _answer(HttpRequest r) async {
    requests++;
    final chance = trouble?.nextInt(100) ?? 100;
    if (chance >= 45 && chance < 100) cutAfter = 30000 + trouble!.nextInt(500000);
    if (down || hiccups > 0 || chance < 30) {
      if (hiccups > 0) hiccups--;
      r.response.statusCode = down ? 503 : 500;
      return r.response.close();
    }
    if (page || (chance >= 30 && chance < 45)) {
      r.response
        ..headers.contentType = ContentType.html
        ..write('<html>${'Not here. ' * 2000}</html>');
      return r.response.close();
    }
    final m = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(r.headers.value('range')!)!;
    final from = int.parse(m[1]!), to = min(int.parse(m[2]!) + 1, audio.length);
    asked.add((from, to));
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
  const other = Lesson(
    number: 8,
    audioFile: '008.mp4',
    duration: Duration(minutes: 40),
    sizeBytes: size,
    startPage: 9,
    startPageVerified: true,
    babs: [],
  );

  late Directory dir;
  var away = false;
  late _Host host;
  late DownloadsRepositoryImpl repo;
  final open = <DownloadsRepositoryImpl>[];
  final client = HttpClient();

  /// A fresh start of the app on the same files.
  DownloadsRepositoryImpl startApp() {
    final r = DownloadsRepositoryImpl(
      urisFor: (f) => [host.uri(f)],
      homes: () async => away ? throw const FileSystemException('no storage') : [dir],
      lessons: () async => [lesson, other],
      pauses: const [Duration(milliseconds: 20), Duration(milliseconds: 40)],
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
    if (response.statusCode == 503) throw const HttpException('no connection');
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
    host.pace = const Duration(milliseconds: 5);
    final done = repo.download(lesson, onProgress: (_) {});
    await listen(take: 200000);
    expect((await listen(from: 2500000, take: 100000)).sublist(0, 100000), audio.sublist(2500000, 2600000));
    expect((await repo.partials())[7], lessThan(2500000)); // did not wait for what is between
    await done.done;
    expect(File((await repo.downloaded())[7]!).readAsBytesSync(), audio);
  });

  test('closed right after a jump ahead, the app does not take the gap for audio', () async {
    host.pace = const Duration(milliseconds: 5);
    final done = repo.download(lesson, onProgress: (_) {});
    await listen(take: 60000);
    await listen(from: 2500000, take: 10000);
    // What a phone that stops the app now leaves behind.
    final before = dir, left = Directory.systemTemp.createTempSync('left');
    addTearDown(() => before.deleteSync(recursive: true));
    for (final end in ['.map', '.part']) {
      for (final f in dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith(end))) {
        final to = File(left.path + f.path.substring(before.path.length))..parent.createSync(recursive: true);
        f.copySync(to.path);
      }
    }
    await done.done;

    host.pace = Duration.zero;
    dir = left;
    startApp();
    expect((await repo.partials()).keys, [7]); // found, but not taken for more than it is
    expect((await repo.partials())[7], lessThan(300000));
    await repo.download(lesson, onProgress: (_) {}).done;
    expect(File((await repo.downloaded())[7]!).readAsBytesSync(), audio);
  });

  test('a connection that breaks off goes on where it stopped', () async {
    host.cutAfter = 700000;
    await repo.download(lesson, onProgress: (_) {}).done;
    expect(File((await repo.downloaded())[7]!).readAsBytesSync(), audio);
    expect(host.requests, 2);
  });

  test('a hiccup of the host is passed over quietly', () async {
    host.hiccups = 2;
    expect(await listen(), audio);
    expect(host.requests, (size / LessonFile.ahead).ceil() + 2);

    host.hiccups = 1000; // not a hiccup any more
    final before = host.requests;
    await expectLater(startApp().download(other, onProgress: (_) {}).done, throwsA(anything));
    expect(host.requests - before, 3); // and it is not asked for ever
  });

  test('a web page in the place of the audio is never saved, and harms nothing that is here', () async {
    host.cutAfter = 700000;
    host.trouble = null;
    await listen(take: 300000);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final had = (await repo.partials()).values.single;
    expect(had, greaterThan(250000));
    host.page = true;
    await expectLater(startApp().download(lesson, onProgress: (_) {}).done, throwsA(anything));
    expect(await repo.downloaded(), isEmpty);
    expect((await repo.partials()).values.single, greaterThanOrEqualTo(had));
    host.page = false;
    await repo.download(lesson, onProgress: (_) {}).done;
    expect(File((await repo.downloaded())[7]!).readAsBytesSync(), audio);
  });

  test('storage that was away for a moment is found again without closing the app', () async {
    away = true;
    await expectLater(repo.download(lesson, onProgress: (_) {}).done, throwsA(anything));
    away = false;
    await repo.download(lesson, onProgress: (_) {}).done;
    expect(File((await repo.downloaded())[7]!).readAsBytesSync(), audio);
  });

  for (var day = 1; day <= 6; day++) {
    test('a bad day at the host, and a student who jumps around: every byte is right in the end ($day)', () async {
      final chance = Random(day);
      host.trouble = Random(day * 100);
      Future<void> student(int times) async {
        for (var i = 0; i < times; i++) {
          final from = 1 + chance.nextInt(size - 1), take = 1 + chance.nextInt(200000);
          try {
            final heard = await listen(from: from, take: take);
            expect(heard, audio.sublist(from, from + heard.length));
          } on IOException {
            // No connection: another place.
          }
        }
      }

      Future<void> save() async {
        final why = <String>[];
        for (var i = 0; i < 100; i++) {
          try {
            await repo.download(lesson, onProgress: (_) {}).done;
            return;
          } on Object catch (e) {
            why.add('$e'.split('\n').first); // tried again
            // Windows gives no file another name while it is being read (Android does).
            if (e is FileSystemException) await Future<void>.delayed(const Duration(milliseconds: 50));
          }
        }
        fail('never came: ${why.toSet()}');
      }

      await student(6);
      host.down = true; // the app is closed, and opened again
      await Future<void>.delayed(const Duration(milliseconds: 300));
      host.down = false;
      startApp();
      await Future.wait([student(8), save()]);
      expect(File((await repo.downloaded())[7]!).readAsBytesSync(), audio);
      host.trouble = null;
      expect(await listen(from: 1234), audio.sublist(1234));
    });
  }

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
    Future<int> saved() async => (await repo.partials()).values.firstOrNull ?? 0;
    Future<int> settled() async {
      // Until nothing more has come for a while: a busy computer needs longer to get there, also to the first byte.
      var (last, same) = (-1, 0);
      for (var i = 0; i < 100 && same < 7; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final now = await saved();
        same = now > 0 && now == last ? same + 1 : 0;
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
    final more = Timer.periodic(const Duration(milliseconds: 20), (_) => repo.feed(lesson)); // as it plays on
    addTearDown(more.cancel);
    expect(await heard, audio);
  });

  test('the cross stops the download also while the lesson is heard; then only small pieces come', () async {
    host.pace = const Duration(milliseconds: 1);
    Future<int> saved() async => (await repo.partials()).values.firstOrNull ?? 0;
    final task = repo.download(lesson, onProgress: (_) {});
    final heard = listen(); // takes all it is given, long before it plays it
    while (await saved() < 1200000) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    task.cancel(keepPartial: true);
    await expectLater(task.done, throwsA(isA<DownloadCancelled>()));
    await Future<void>.delayed(const Duration(milliseconds: 500));
    var had = await saved();
    expect(had, lessThan(1500000));
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(await saved(), had, reason: 'nothing more comes by itself');

    // Little left to play: one piece, and it stops again.
    host.asked.clear();
    final stoppedAt = had;
    repo.feed(lesson);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(await saved() - had, inInclusiveRange(LessonFile.reserve ~/ 2, LessonFile.reserve * 2));
    had = await saved();
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(await saved(), had);

    // Heard to its end that way, without a break and without a byte fetched twice.
    var done = false;
    final all = heard.whenComplete(() => done = true);
    while (!done) {
      repo.feed(lesson);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(await all, audio);
    var at = stoppedAt;
    for (final (from, to) in host.asked) {
      expect(from, at);
      expect(to - from, lessThanOrEqualTo(LessonFile.reserve));
      at = to;
    }
    expect(at, size);
  });

  test('stopped with the cross, the download button goes on from there, playing or not', () async {
    host.pace = const Duration(milliseconds: 1);
    final task = repo.download(lesson, onProgress: (_) {});
    final heard = listen();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    task.cancel(keepPartial: true);
    await expectLater(task.done, throwsA(isA<DownloadCancelled>()));
    repo.download(lesson, onProgress: (_) {}).done.ignore();
    expect(await heard.timeout(const Duration(seconds: 30)), audio); // nobody feeds it: the download does
    final path = await repo.download(lesson, onProgress: (_) {}).done; // Windows renames only after the reading
    expect(File(path).readAsBytesSync(), audio);
  });

  test('cancelling when nobody listens leaves nothing behind', () async {
    host.pace = const Duration(milliseconds: 5);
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
