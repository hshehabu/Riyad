import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../../lessons/domain/entities/lesson.dart';
import '../domain/entities/download_status.dart';
import '../domain/repositories/downloads_repository.dart';

/// Lessons are saved as `{app documents}/lessons/243.mp4`. A download is written to
/// "243.mp4.part" and renamed when complete, so an interrupted one never looks finished
/// and the next attempt continues after the bytes it already has.
class DownloadsRepositoryImpl implements DownloadsRepository {
  /// [urisFor] gives every address of a lesson, in the order to try them.
  /// [directory] replaces the app's lessons folder in tests.
  DownloadsRepositoryImpl({required this.urisFor, Dio? dio, Directory? directory})
    : _dir = directory,
      _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              // No bytes for this long (lost connection): fail instead of waiting forever.
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

  final List<Uri> Function(String file) urisFor;
  final Dio _dio;
  Directory? _dir;

  /// The latest attempt per lesson: a new one waits for it to let go of the file.
  final _last = <int, Future<void>>{};

  Future<Directory> _lessonsDir() async {
    final dir = _dir ??= Directory('${(await getApplicationDocumentsDirectory()).path}/lessons');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  @override
  Future<Map<int, String>> downloaded() async {
    final result = <int, String>{};
    for (final f in (await _lessonsDir()).listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      if (name.endsWith('.part')) continue; // unfinished: continued when asked for again
      final n = int.tryParse(name.split('.').first);
      if (n != null) result[n] = f.path;
    }
    return result;
  }

  @override
  Future<Map<int, int>> partials() async => {
    for (final f in (await _lessonsDir()).listSync().whereType<File>())
      if (f.path.endsWith('.part')) ?int.tryParse(f.uri.pathSegments.last.split('.').first): f.lengthSync(),
  };

  Future<File> _partOf(Lesson lesson) async => File('${(await _lessonsDir()).path}/${lesson.audioFile}.part');

  @override
  DownloadTask download(Lesson lesson, {required void Function(double progress) onProgress}) {
    final token = CancelToken();
    final previous = _last[lesson.number];
    var keep = true;

    Future<String> run() async {
      await previous;
      final part = await _partOf(lesson);
      try {
        if (token.isCancelled) throw const DownloadCancelled();
        await _fetch(lesson, part, token, onProgress);
        return (await part.rename(part.path.substring(0, part.path.length - '.part'.length))).path;
      } catch (e) {
        if (!keep && part.existsSync()) part.deleteSync();
        if (e is DioException && CancelToken.isCancel(e)) throw const DownloadCancelled();
        rethrow;
      }
    }

    final done = run();
    _last[lesson.number] = done.then((_) {}, onError: (_) {});
    return DownloadTask(
      done: done,
      cancel: ({bool keepPartial = false}) {
        keep = keepPartial;
        token.cancel();
      },
    );
  }

  Future<void> _fetch(Lesson lesson, File part, CancelToken token, void Function(double) onProgress) async {
    var have = part.existsSync() ? part.lengthSync() : 0;
    if (have >= lesson.sizeBytes) have = 0; // not a usable beginning: start over
    final response = await _request(lesson, have, token);
    if (response.statusCode != 206) have = 0; // the whole file was sent
    final length = int.tryParse(response.headers.value(Headers.contentLengthHeader) ?? '');
    final total = length == null ? lesson.sizeBytes : have + length;

    final out = await part.open(mode: have > 0 ? FileMode.append : FileMode.write);
    var got = have, shown = -1;
    try {
      await for (final chunk in response.data!.stream) {
        await out.writeFrom(chunk);
        got += chunk.length;
        final percent = got * 100 ~/ total; // whole percents: enough for a ring, few rebuilds
        if (percent != shown) {
          shown = percent;
          onProgress((percent / 100).clamp(0, 1).toDouble());
        }
      }
    } finally {
      await out.close();
    }
    if (got != total) throw HttpException('got $got of $total bytes'); // cut short: continue later
  }

  /// Ask each address in turn for the lesson, from byte [from] on.
  Future<Response<ResponseBody>> _request(Lesson lesson, int from, CancelToken token) async {
    final uris = urisFor(lesson.audioFile);
    for (final uri in uris) {
      try {
        return await _dio.getUri<ResponseBody>(
          uri,
          cancelToken: token,
          options: Options(responseType: ResponseType.stream, headers: {if (from > 0) 'range': 'bytes=$from-'}),
        );
      } on DioException catch (e) {
        if (CancelToken.isCancel(e) || uri == uris.last) rethrow;
      }
    }
    throw StateError('no address');
  }

  @override
  Future<void> discardPartial(Lesson lesson) async {
    await _last[lesson.number];
    final part = await _partOf(lesson);
    if (part.existsSync()) await part.delete();
  }

  @override
  Future<void> delete(String path) async {
    final f = File(path);
    if (f.existsSync()) await f.delete();
  }

  @override
  int sizeOf(Iterable<String> paths) =>
      paths.map(File.new).where((f) => f.existsSync()).fold(0, (sum, f) => sum + f.lengthSync());
}
