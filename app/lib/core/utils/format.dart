/// 1:05:09 or 05:09
String formatDuration(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

String formatMegabytes(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

/// "02:13 / 38:21" that keeps its order inside right-to-left text (Arabic):
/// wrapped in a left-to-right isolate (U+2066 ... U+2069).
String formatProgress(Duration at, Duration total) => '$_lri${formatDuration(at)} / ${formatDuration(total)}$_pdi';

final _lri = String.fromCharCode(0x2066), _pdi = String.fromCharCode(0x2069);
