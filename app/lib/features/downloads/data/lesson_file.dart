import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';

import 'byte_ranges.dart';

/// Opens the bytes `[from, to)` of the lesson at the host. `start` is where they really
/// begin (0 when the host ignores ranges) and `size` the whole file, when it says so.
typedef FetchBytes =
    Future<({int start, int? size, Stream<List<int>> bytes})> Function(int from, int to, CancelToken token);

/// One lesson's audio on the phone, and the only way its bytes come from the network: the
/// player reads through it and a download fills it, so every byte is paid for once.
///
/// Unfinished it is "2014.mp3.part", possibly with holes after a jump ahead, with the parts
/// that are here noted in "2014.mp3.map". Complete, it gets its own name.
class LessonFile {
  LessonFile._(this.path, this._size, this._fetch, this._onChange);

  /// [onChange]: some more is here (in whole percents), or the last of it.
  static Future<LessonFile> open(
    String path, {
    required int size,
    required FetchBytes fetch,
    void Function(LessonFile file)? onChange,
  }) async {
    final file = LessonFile._(path, size, fetch, onChange);
    final whole = File(path);
    if (whole.existsSync()) {
      file
        .._size = whole.lengthSync()
        .._complete = true;
    } else {
      final (known, ranges) = savedParts(path) ?? (size, ByteRanges());
      file._size = known ?? size;
      for (final (from, to) in ranges.parts) {
        file._here.add(from, math.min(to, file._size));
      }
      if (file._here.missing(0, file._size) == null) {
        // The app was closed just before the last step; a part without a map is not to be trusted.
        known == null ? file._here.clear() : file._finish();
      }
    }
    return file;
  }

  /// What an earlier run left of [path]: the size of the whole file, when known, and the
  /// parts. A part file without a map is an older download: everything up to its length.
  static (int?, ByteRanges)? savedParts(String path) {
    final part = File('$path.part'), map = File('$path.map');
    if (!part.existsSync()) return null;
    if (!map.existsSync()) return (null, ByteRanges([(0, part.lengthSync())]));
    try {
      final data = jsonDecode(map.readAsStringSync()) as Map<String, dynamic>;
      return (
        data['size'] as int,
        ByteRanges([for (final p in data['parts'] as List) ((p as List)[0] as int, p[1] as int)]),
      );
    } on Object {
      return (null, ByteRanges());
    }
  }

  /// While nothing asked for the whole lesson, only this much is fetched before it is needed.
  static const ahead = 512 * 1024;

  /// What the player still gets from the network while it is paused. It swallows all it is
  /// given, long before it needs it: without a limit a pause would not stop the downloading.
  static const reserve = 256 * 1024;

  /// The beginning it gets in any case: our files open with an index of up to 800 KB, and the
  /// player has not loaded the lesson before it has read that.
  static const head = 1024 * 1024;

  static const _piece = 64 * 1024;
  static const _saveEvery = 256 * 1024;

  final String path;
  final FetchBytes _fetch;
  final void Function(LessonFile file)? _onChange;
  int _told = -1;
  final _here = ByteRanges();
  final _readers = <_Reader>[];
  final _fills = <LessonFill>{};
  int _size;
  bool _complete = false;
  bool _held = false;

  Future<void>? _work;
  CancelToken? _connection;
  Object? _error;
  var _news = Completer<void>();

  int get size => _size;
  bool get complete => _complete;
  double get progress => _complete ? 1 : _here.bytes / _size;

  /// The player is reading it.
  bool get inUse => _readers.isNotEmpty;

  File get _part => File('$path.part');
  File get _map => File('$path.map');

  /// The player is paused: no more from the network than the [reserve].
  void hold() {
    if (_held) return;
    _held = true;
    for (final reader in _readers) {
      reader.limit = reader.at + reserve;
    }
    if (_wanted() == null) _connection?.cancel();
  }

  /// The student stopped the download. The player gets what is here, and from the network only what it
  /// asks for with [feed]; without this it would go on taking the lesson to its end.
  void spare() {
    _held = true;
    for (final reader in _readers) {
      reader.limit = reader.at;
    }
    if (_wanted() == null) _connection?.cancel();
  }

  /// The player has little left to play: another [reserve] for it, once the last one is used up.
  void feed() {
    if (!_held || _complete) return;
    for (final reader in _readers) {
      if (reader.at + _piece > reader.limit) reader.limit = reader.at + reserve;
    }
    _start();
    _tell();
  }

  /// It plays again.
  void release() {
    if (!_held) return;
    _held = false;
    _start();
    _tell();
  }

  // --- reading ---

  /// Completes once byte [at] is here; throws when it cannot be had.
  Future<void> ready(int at) async {
    final reader = _Reader(at);
    _readers.add(reader);
    try {
      await _until(() => _has(at));
    } finally {
      _readers.remove(reader);
    }
  }

  /// The bytes `[from, to)`: from the phone where they are here, the rest as they arrive.
  Stream<List<int>> read(int from, int to) async* {
    final reader = _Reader(from);
    _readers.add(reader);
    try {
      while (reader.at < to) {
        await _until(() => _has(reader.at));
        final end = _complete ? _size : _here.endOf(reader.at);
        final piece = await _readPiece(reader.at, math.min(math.min(end, to), reader.at + _piece));
        reader.at += piece.length;
        yield piece;
        _start(); // look ahead before the player has to wait
      }
    } finally {
      _readers.remove(reader);
    }
  }

  bool _has(int at) => _complete || _here.endOf(at) > at;

  Future<List<int>> _readPiece(int from, int to) async {
    // Opened for every piece: the file gets its final name while it is being read.
    final whole = _complete;
    final RandomAccessFile file;
    try {
      file = await File(whole ? path : _part.path).open();
    } on FileSystemException {
      if (whole || !_complete) rethrow;
      return _readPiece(from, to);
    }
    try {
      await file.setPosition(from);
      final bytes = await file.read(to - from);
      if (bytes.isEmpty) throw FileSystemException('shorter than expected', path);
      return bytes;
    } finally {
      await file.close();
    }
  }

  // --- downloading ---

  /// Get the whole lesson: the player's place first, then the rest.
  LessonFill fill(void Function(double progress) onProgress) {
    final fill = LessonFill._(this, onProgress);
    _fills.add(fill);
    fill.done = _until(() => _complete || fill._cancelled).whenComplete(() => _fills.remove(fill));
    return fill;
  }

  /// Wait until [met], fetching meanwhile. Throws what stopped the fetching.
  Future<void> _until(bool Function() met) async {
    while (!met()) {
      _start();
      if (_work == null && _held && !_complete && _here.missing(0, _size) != null) {
        _error = null;
        await _news.future; // until it plays again, or needs more
        continue;
      }
      if (_work == null) {
        // Nothing to fetch: only the last step can be missing (the file was in use).
        if (_complete || _here.missing(0, _size) != null) throw StateError('past the end');
        _finish();
        continue;
      }
      await _news.future;
      if (_error case final error? when _work == null && !met()) throw error;
    }
  }

  void _tell() {
    final news = _news;
    _news = Completer();
    news.complete();
  }

  /// The next byte to fetch, or null when nobody needs any.
  int? _wanted() {
    if (_complete) return null;
    for (final reader in _readers.reversed) {
      final at = _here.missing(reader.at, _size);
      if (at == null) continue;
      final needed = _held ? at < math.max(reader.limit, head) : at - reader.at < ahead;
      if (needed || _fills.isNotEmpty) return at;
    }
    return _fills.isEmpty ? null : _here.missing(0, _size);
  }

  void _start() {
    if (_work != null || _wanted() == null) return;
    _error = null;
    _work = _run()
        .catchError((Object e) {
          _error = e;
        })
        .whenComplete(() {
          _work = null;
          _tell();
        });
  }

  Future<void> _run() async {
    // Before any byte: a part without a map counts as whole up to its length, also with a gap in it.
    if (!_map.existsSync()) await _saveMap();
    final out = await _part.open(mode: FileMode.append); // writes anywhere, keeps what is there
    try {
      while (true) {
        final from = _wanted();
        if (from == null) break;
        final before = _here.bytes;
        try {
          await _fetchInto(out, from);
        } on Object {
          // Cut off after some bytes: go on from there. Nothing at all: give up for now.
          if (_here.bytes <= before && _wanted() != null) rethrow;
        }
      }
    } finally {
      await out.flush().whenComplete(out.close);
      if (_here.missing(0, _size) == null) {
        _finish();
      } else {
        await _saveMap();
      }
    }
  }

  Future<void> _fetchInto(RandomAccessFile out, int from) async {
    var to = _here.nextAfter(from, _size);
    // Only looking ahead: ask for a piece, so that no bytes on their way are thrown away.
    final piece = _fills.isEmpty;
    if (piece) to = math.min(to, from + (_held ? reserve : ahead));
    final token = _connection = CancelToken();
    try {
      final got = await _fetch(from, to, token);
      if (got.size case final size? when size != _size) {
        // Another recording than the one the app knows.
        final fresh = _here.bytes == 0;
        _size = size;
        if (!fresh) {
          _here.clear(); // nothing here belongs to it
          await out.truncate(0);
          throw const HttpException('the audio was replaced');
        }
        to = math.min(to, size);
      }
      var at = got.start, unsaved = 0;
      await for (final chunk in got.bytes) {
        final bytes = at + chunk.length > _size ? chunk.sublist(0, _size - at) : chunk;
        await out.setPosition(at);
        await out.writeFrom(bytes);
        _here.add(at, at += bytes.length);
        final percent = (progress * 100).floor();
        if (percent != _told) {
          _told = percent;
          _onChange?.call(this);
        }
        if ((unsaved += bytes.length) >= _saveEvery) {
          unsaved = 0;
          await out.flush(); // on the disk before it counts: the battery may die
          await _saveMap();
        }
        for (final fill in _fills.toList()) {
          fill._report(progress);
        }
        _tell();
        final next = _wanted();
        // Nobody needs more, or the student jumped elsewhere.
        if (next == null ? !piece : next < at || next > at + _piece) return;
      }
      if (at < to) throw HttpException('cut off at $at of $to bytes');
    } finally {
      token.cancel();
      _connection = null;
    }
  }

  /// Every byte is here. In one step: the file may be being read.
  void _finish() {
    _part.renameSync(path);
    _complete = true;
    if (_map.existsSync()) _map.deleteSync();
    _onChange?.call(this);
  }

  Future<void> _saveMap() async {
    final temp = File('$path.map.new');
    await temp.writeAsString(
      jsonEncode({
        'size': _size,
        'parts': [
          for (final (from, to) in _here.parts) [from, to],
        ],
      }),
    );
    await temp.rename(_map.path);
  }

  /// Forget an unfinished lesson, unless the player is reading it.
  Future<void> discard() async {
    if (_complete || inUse) return;
    await _work;
    if (_complete || inUse) return;
    _here.clear();
    for (final f in [_part, _map]) {
      if (f.existsSync()) await f.delete();
    }
  }
}

class _Reader {
  _Reader(this.at) : limit = at + LessonFile.reserve;
  int at;

  /// How far it may go while the player is paused, or the download was stopped.
  int limit;
}

/// A wish for the whole lesson.
class LessonFill {
  LessonFill._(this._file, this._onProgress);

  final LessonFile _file;
  final void Function(double progress) _onProgress;

  /// Completes when the lesson is complete or the wish was cancelled.
  late final Future<void> done;
  bool _cancelled = false;
  int _shown = -1;

  void _report(double progress) {
    final percent = (progress * 100).floor(); // whole percents: enough for a ring, few rebuilds
    if (_cancelled || percent == _shown) return;
    _shown = percent;
    _onProgress((percent / 100).clamp(0, 1).toDouble());
  }

  void cancel() {
    _cancelled = true;
    _file._fills.remove(this);
    if (_file._wanted() == null) _file._connection?.cancel(); // also one that hangs
    _file._tell();
  }
}
