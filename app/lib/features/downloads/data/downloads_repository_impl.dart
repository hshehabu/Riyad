import 'dart:async';
import 'dart:io';
import 'dart:math' show Random;

import 'package:dio/dio.dart';

import '../../lessons/domain/entities/lesson.dart';
import '../domain/entities/download_status.dart';
import '../domain/repositories/downloads_repository.dart';
import 'audio_server.dart';
import 'byte_ranges.dart';
import 'lesson_file.dart';

/// Each lesson is saved through its [LessonFile]: listening and downloading fill the same
/// file, and continue after the bytes already there.
///
/// New ones go to the first of the [homes] as [Lesson.savedAs]. Those in the other homes
/// (the memory card, the hidden folder of the first versions) are found and used as well.
class DownloadsRepositoryImpl implements DownloadsRepository {
  /// [urisFor] gives every address of a lesson, in the order to try them.
  DownloadsRepositoryImpl({
    required this.urisFor,
    required this.homes,
    required this.lessons,
    this.pauses = const [Duration(milliseconds: 500), Duration(seconds: 2)],
    Dio? dio,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 20),
               // No bytes for this long (lost connection): fail instead of waiting forever.
               receiveTimeout: const Duration(seconds: 30),
             ),
           );

  final List<Uri> Function(String file) urisFor;

  /// Asked every time: the student may choose another place, or take the card out.
  final Future<List<Directory>> Function() homes;
  final Future<List<Lesson>> Function() lessons;

  /// After a hiccup of the host it is asked again this much later, and up to half as much again: so many
  /// phones do not come back all at the same moment.
  final List<Duration> pauses;
  final Dio _dio;
  final _changes = StreamController<({int lesson, double progress, String? path})>.broadcast();

  final _lessons = <String, Lesson>{};
  final _files = <String, Future<LessonFile>>{};
  late final _server = AudioServer(
    (name) async => switch (_lessons[name]) {
      final lesson? => _fileOf(lesson),
      _ => null,
    },
  );

  @override
  Stream<({int lesson, double progress, String? path})> get changes => _changes.stream;

  Future<LessonFile> _fileOf(Lesson lesson) => _files[lesson.localName] ??= _open(lesson).onError((e, trace) {
    _files.remove(lesson.localName); // the storage may be back the next time
    return Future.error(e!, trace);
  });

  Future<LessonFile> _open(Lesson lesson) async {
    final path = await _placeOf(lesson);
    File(path).parent.createSync(recursive: true);
    return LessonFile.open(
      path,
      size: lesson.sizeBytes,
      fetch: (from, to, token) => _request(lesson, from, to, token),
      onChange: (f) => _changes.add((lesson: lesson.id, progress: f.progress, path: f.complete ? f.path : null)),
    );
  }

  /// Where it already is, whole or in part; otherwise where new ones go.
  Future<String> _placeOf(Lesson lesson) async {
    final all = await homes();
    for (final home in all) {
      for (final name in [lesson.savedAs, lesson.localName]) {
        final path = '${home.path}/$name';
        if (File(path).existsSync() || File('$path.part').existsSync()) return path;
      }
    }
    return '${all.first.path}/${lesson.savedAs}';
  }

  /// Every file of a lesson in [home]: path -> the lesson. [ending] is cut off the names.
  static Map<String, Lesson> _in(Directory home, Map<String, Lesson> names, [String ending = '']) {
    if (!home.existsSync()) return const {};
    final found = <String, Lesson>{};
    for (final f in home.listSync(recursive: true).whereType<File>()) {
      final path = f.path.replaceAll(r'\', '/');
      if (!path.endsWith(ending)) continue;
      final name = path.substring(home.path.length + 1, path.length - ending.length);
      if (names[name] case final lesson?) found[path] = lesson;
    }
    return found;
  }

  Future<Map<String, Lesson>> _names() async => {
    for (final l in await lessons()) ...{l.savedAs: l, l.localName: l},
  };

  @override
  Future<Map<int, String>> downloaded() async {
    final names = await _names();
    final found = <int, String>{};
    final old = <String, Lesson>{};
    final all = await homes();
    for (final home in all) {
      for (final MapEntry(key: path, value: lesson) in _in(home, names).entries) {
        final twin = found[lesson.id];
        if (twin == null) {
          found[lesson.id] = path;
          if (home != all.first && path.endsWith('/${lesson.localName}')) old[path] = lesson;
        } else if (path.endsWith('/${lesson.localName}') && File(path).lengthSync() == File(twin).lengthSync()) {
          File(path).deleteSync(); // copied to its new place the last time (see _gather)
        }
      }
    }
    if (old.isNotEmpty) _gather(old, all.first).ignore();
    return found;
  }

  /// Copies what the first versions kept out of sight to the folder the student can see.
  /// The old file goes at the next start: it may be playing now.
  Future<void> _gather(Map<String, Lesson> old, Directory home) async {
    await Future<void>.delayed(const Duration(seconds: 10)); // after the start of the app
    for (final MapEntry(key: path, value: lesson) in old.entries) {
      final to = File('${home.path}/${lesson.savedAs}');
      if (to.existsSync() || !File(path).existsSync()) continue;
      to.parent.createSync(recursive: true);
      final copy = await File(path).copy('${to.path}.new');
      // Deleted meanwhile: then it must not come back.
      File(path).existsSync() ? await copy.rename(to.path) : await copy.delete();
    }
  }

  @override
  Future<Map<int, int>> partials() async {
    final names = await _names();
    return {
      for (final home in await homes())
        for (final MapEntry(key: path, value: lesson) in _in(home, names, '.part').entries)
          lesson.id: (LessonFile.savedParts(path.substring(0, path.length - '.part'.length))?.$2 ?? ByteRanges()).bytes,
    };
  }

  @override
  Future<Uri> listenUri(Lesson lesson) {
    _lessons[lesson.localName] = lesson;
    if (lesson != _playing) _fileOf(lesson).then((f) => lesson == _playing ? null : f.hold()).ignore();
    return _server.uriOf(lesson.localName);
  }

  Lesson? _playing;

  @override
  void playing(Lesson? lesson) {
    final before = _playing;
    if (before == lesson) return;
    _playing = lesson;
    if (before != null) _fileOf(before).then((f) => before == _playing ? null : f.hold()).ignore();
    if (lesson != null) _fileOf(lesson).then((f) => lesson == _playing ? f.release() : null).ignore();
  }

  @override
  void feed(Lesson lesson) => _files[lesson.localName]?.then((f) => f.feed()).ignore();

  @override
  DownloadTask download(Lesson lesson, {required void Function(double progress) onProgress}) {
    LessonFill? fill;
    var cancelled = false, keep = true;

    Future<String> run() async {
      final file = await _fileOf(lesson);
      if (!cancelled) await (fill = file.fill(onProgress)).done;
      if (file.complete) return file.path;
      if (!keep) await file.discard();
      throw const DownloadCancelled();
    }

    return DownloadTask(
      done: run(),
      cancel: ({bool keepPartial = false}) {
        cancelled = true;
        keep = keepPartial;
        fill?.cancel();
        // Also when it is heard: the player would take the rest of it.
        if (_playing == lesson) _playing = null;
        _fileOf(lesson).then((f) => lesson == _playing ? null : f.spare()).ignore();
      },
    );
  }

  /// Ask each address in turn for the bytes `[from, to)` of the lesson. When a host has a hiccup, all of
  /// them again after a pause; without a connection it fails at once.
  Future<({int start, int? size, Stream<List<int>> bytes})> _request(
    Lesson lesson,
    int from,
    int to,
    CancelToken token,
  ) async {
    final uris = urisFor(lesson.audioFile);
    for (var round = 0; ; round++) {
      Object? error;
      var hiccup = false;
      for (final uri in uris) {
        try {
          return await _ask(uri, from, to, token);
        } on DioException catch (e) {
          if (CancelToken.isCancel(e)) rethrow;
          error = e;
          hiccup |= switch (e.response?.statusCode ?? 0) {
            408 || 429 || >= 500 => true,
            _ => false,
          };
        }
      }
      if (!hiccup || round == pauses.length) throw error ?? StateError('no address');
      await Future<void>.delayed(pauses[round] * (1 + _random.nextDouble() / 2));
    }
  }

  static final _random = Random();
  static final _range = RegExp(r'^bytes (\S+)-\d+/(\d+)$');

  Future<({int start, int? size, Stream<List<int>> bytes})> _ask(Uri uri, int from, int to, CancelToken token) async {
    final response = await _dio.getUri<ResponseBody>(
      uri,
      cancelToken: token,
      options: Options(responseType: ResponseType.stream, headers: {'range': 'bytes=$from-${to - 1}'}),
    );
    final ranged = response.statusCode == HttpStatus.partialContent;
    final range = _range.firstMatch(response.headers.value(HttpHeaders.contentRangeHeader) ?? '');
    final start = int.tryParse(range?.group(1) ?? '') ?? from;
    final size = ranged ? range?.group(2) : response.headers.value(Headers.contentLengthHeader);
    final type = response.headers.value(Headers.contentTypeHeader) ?? '';
    // Another piece than the one asked for, or a web page that says "not here": never to be saved.
    if (ranged ? start != from : type.startsWith('text/') || type.contains('json')) {
      response.data!.stream.listen(null).cancel().ignore();
      throw DioException.badResponse(
        statusCode: response.statusCode!,
        requestOptions: response.requestOptions,
        response: response,
      );
    }
    return (start: ranged ? from : 0, size: int.tryParse(size ?? ''), bytes: response.data!.stream.cast<List<int>>());
  }

  @override
  Future<void> discardPartial(Lesson lesson) async => (await _fileOf(lesson)).discard();

  @override
  Future<void> delete(String path) async {
    final all = await homes();
    final lesson = [
      for (final home in all) ..._in(home, await _names()).entries,
    ].where((e) => e.key == path.replaceAll(r'\', '/')).firstOrNull?.value;
    _files.remove(lesson?.localName);
    // Also its copy, when it is on its way to the new folder.
    for (final f in [
      File(path),
      if (lesson != null)
        for (final home in all) ...[File('${home.path}/${lesson.savedAs}'), File('${home.path}/${lesson.localName}')],
    ]) {
      if (f.existsSync()) await f.delete();
    }
  }

  @override
  int sizeOf(Iterable<String> paths) =>
      paths.map(File.new).where((f) => f.existsSync()).fold(0, (sum, f) => sum + f.lengthSync());

  /// Stops handing out audio (tests).
  Future<void> close() => _server.close();
}
