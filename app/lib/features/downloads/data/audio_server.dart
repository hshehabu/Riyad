import 'dart:async';
import 'dart:io';

import 'lesson_file.dart';

/// Hands the lessons to the player inside the phone. The audio engine can only read an
/// address or a complete file; this address gives it what is saved and fetches the rest.
class AudioServer {
  AudioServer(this._open);

  /// The lesson with this file name, or null when there is none.
  final Future<LessonFile?> Function(String name) _open;
  Future<HttpServer>? _server;

  Future<Uri> uriOf(String name) async {
    final server = await (_server ??= _listen());
    return Uri(scheme: 'http', host: server.address.address, port: server.port, pathSegments: [name]);
  }

  Future<HttpServer> _listen() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
      ..idleTimeout = null; // a paused player may come back much later
    server.listen((request) => _answer(request).catchError((Object _) {}));
    return server;
  }

  Future<void> _answer(HttpRequest request) async {
    final response = request.response;
    final file = await _open(request.uri.pathSegments.lastOrNull ?? '');
    final range = RegExp(r'^bytes=(\d+)-(\d*)$').firstMatch(request.headers.value(HttpHeaders.rangeHeader) ?? '');
    final from = int.parse(range?[1] ?? '0');
    if (file == null || from >= file.size) {
      response.statusCode = file == null ? HttpStatus.notFound : HttpStatus.requestedRangeNotSatisfiable;
      return response.close();
    }
    try {
      await file.ready(from);
    } on Object {
      response.statusCode = HttpStatus.serviceUnavailable; // no connection, and not saved
      return response.close();
    }
    final to = switch (int.tryParse(range?[2] ?? '')) {
      final last? when last < file.size => last + 1,
      _ => file.size,
    };
    response
      ..statusCode = range == null ? HttpStatus.ok : HttpStatus.partialContent
      ..contentLength = to - from
      ..headers.contentType = ContentType('audio', file.path.endsWith('.mp3') ? 'mpeg' : 'mp4')
      ..headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
    if (range != null) response.headers.set(HttpHeaders.contentRangeHeader, 'bytes $from-${to - 1}/${file.size}');
    await response.addStream(file.read(from, to)); // waits while the player has enough
    await response.close();
  }

  Future<void> close() async => (await _server)?.close(force: true);
}
