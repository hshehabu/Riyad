import 'dart:math' as math;

/// The parts of a file that are already here: `[from, to)`, in order and never touching.
class ByteRanges {
  ByteRanges([Iterable<(int, int)> parts = const []]) {
    for (final (from, to) in parts) {
      add(from, to);
    }
  }

  final _parts = <(int, int)>[];

  List<(int, int)> get parts => List.unmodifiable(_parts);

  int get bytes => _parts.fold(0, (sum, p) => sum + p.$2 - p.$1);

  void add(int from, int to) {
    if (to <= from) return;
    var start = from, end = to;
    _parts.removeWhere((p) {
      if (p.$2 < start || p.$1 > end) return false;
      start = math.min(start, p.$1);
      end = math.max(end, p.$2);
      return true;
    });
    final at = _parts.indexWhere((p) => p.$1 > start);
    _parts.insert(at < 0 ? _parts.length : at, (start, end));
  }

  void clear() => _parts.clear();

  /// Where the part holding byte [at] ends; [at] itself when that byte is missing.
  int endOf(int at) {
    for (final (from, to) in _parts) {
      if (from <= at && at < to) return to;
    }
    return at;
  }

  /// The first missing byte from [from] on, or null when everything up to [size] is here.
  int? missing(int from, int size) {
    final at = endOf(from);
    return at < size ? at : null;
  }

  /// Where the next part after the missing byte [at] begins, or [size].
  int nextAfter(int at, int size) {
    for (final (from, _) in _parts) {
      if (from > at) return math.min(from, size);
    }
    return size;
  }
}
