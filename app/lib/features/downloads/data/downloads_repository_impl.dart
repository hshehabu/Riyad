import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../../lessons/domain/entities/lesson.dart';
import '../domain/entities/download_status.dart';
import '../domain/repositories/downloads_repository.dart';
import 'audio_server.dart';
import 'byte_ranges.dart';
import 'lesson_file.dart';

/// Lessons are saved as `{app documents}/lessons/{local name}`, each through its [LessonFile]:
/// listening and downloading fill the same file, and continue after the bytes already there.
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

  final _lessons = <String, Lesson>{};
  final _files = <String, Future<LessonFile>>{};
  late final _server = AudioServer(
    (name) async => switch (_lessons[name]) {
      final lesson? => _fileOf(lesson),
      _ => null,
    },
  );

  Future<Directory> _lessonsDir() async {
    final dir = _dir ??= Directory('${(await getApplicationDocumentsDirectory()).path}/lessons');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  Future<LessonFile> _fileOf(Lesson lesson) => _files[lesson.localName] ??= () async {
    final path = '${(await _lessonsDir()).path}/${lesson.localName}';
    return LessonFile.open(path, size: lesson.sizeBytes, fetch: (from, to, token) => _request(lesson, from, to, token));
  }();

  static const _unfinished = ['.part', '.map', '.new'];

  static int? _idOf(File f) => int.tryParse(f.uri.pathSegments.last.split('.').first);

  @override
  Future<Map<int, String>> downloaded() async => {
    for (final f in (await _lessonsDir()).listSync().whereType<File>())
      if (!_unfinished.any(f.path.endsWith)) ?_idOf(f): f.path,
  };

  @override
  Future<Map<int, int>> partials() async => {
    for (final f in (await _lessonsDir()).listSync().whereType<File>())
      if (f.path.endsWith('.part'))
        ?_idOf(f):
            (LessonFile.savedParts(f.path.substring(0, f.path.length - '.part'.length))?.$2 ?? ByteRanges()).bytes,
  };

  @override
  Future<Uri> listenUri(Lesson lesson) {
    _lessons[lesson.localName] = lesson;
    return _server.uriOf(lesson.localName);
  }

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
      },
    );
  }

  /// Ask each address in turn for the bytes `[from, to)` of the lesson.
  Future<({int start, int? size, Stream<List<int>> bytes})> _request(
    Lesson lesson,
    int from,
    int to,
    CancelToken token,
  ) async {
    final uris = urisFor(lesson.audioFile);
    for (final uri in uris) {
      try {
        final response = await _dio.getUri<ResponseBody>(
          uri,
          cancelToken: token,
          options: Options(responseType: ResponseType.stream, headers: {'range': 'bytes=$from-${to - 1}'}),
        );
        final ranged = response.statusCode == HttpStatus.partialContent;
        return (
          start: ranged ? from : 0,
          // Only the end of the header is used ("bytes 5-9/10").
          size: ranged
              ? int.tryParse(response.headers.value(HttpHeaders.contentRangeHeader)?.split('/').last ?? '')
              : int.tryParse(response.headers.value(Headers.contentLengthHeader) ?? ''),
          bytes: response.data!.stream.cast<List<int>>(),
        );
      } on DioException catch (e) {
        if (CancelToken.isCancel(e) || uri == uris.last) rethrow;
      }
    }
    throw StateError('no address');
  }

  @override
  Future<void> discardPartial(Lesson lesson) async => (await _fileOf(lesson)).discard();

  @override
  Future<void> delete(String path) async {
    _files.remove(File(path).uri.pathSegments.last);
    final f = File(path);
    if (f.existsSync()) await f.delete();
  }

  @override
  int sizeOf(Iterable<String> paths) =>
      paths.map(File.new).where((f) => f.existsSync()).fold(0, (sum, f) => sum + f.lengthSync());

  /// Stops handing out audio (tests).
  Future<void> close() => _server.close();
}
