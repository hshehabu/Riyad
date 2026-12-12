import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/config/app_config.dart';
import '../../lessons/domain/entities/lesson.dart';
import '../domain/entities/download_status.dart';
import '../domain/repositories/downloads_repository.dart';

/// Lessons are saved as `{app documents}/lessons/243.mp4`. A download is written to
/// "243.mp4.part" and renamed when complete, so an interrupted one never looks finished.
class DownloadsRepositoryImpl implements DownloadsRepository {
  DownloadsRepositoryImpl({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              // No bytes for this long (lost connection): fail instead of waiting forever.
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

  final Dio _dio;
  Directory? _dir;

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
      if (name.endsWith('.part')) {
        f.deleteSync(); // left over from an interrupted download
        continue;
      }
      final n = int.tryParse(name.split('.').first);
      if (n != null) result[n] = f.path;
    }
    return result;
  }

  @override
  DownloadTask download(Lesson lesson, {required void Function(double progress) onProgress}) {
    final token = CancelToken();
    Future<String> run() async {
      final target = File('${(await _lessonsDir()).path}/${lesson.audioFile}');
      final part = File('${target.path}.part');
      try {
        await _dio.downloadUri(
          AudioConfig.uriFor(lesson.audioFile),
          part.path,
          cancelToken: token,
          onReceiveProgress: (got, total) => onProgress((got / (total > 0 ? total : lesson.sizeBytes)).clamp(0, 1)),
        );
        await part.rename(target.path);
        return target.path;
      } on DioException catch (e) {
        if (part.existsSync()) part.deleteSync();
        if (CancelToken.isCancel(e)) throw const DownloadCancelled();
        rethrow;
      }
    }

    return DownloadTask(done: run(), cancel: token.cancel);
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
