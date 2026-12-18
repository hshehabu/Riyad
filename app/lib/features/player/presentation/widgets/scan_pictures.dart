import 'dart:ui' as ui;

import 'package:pdfrx/pdfrx.dart';

/// Small pictures of the pages passed with the slider, the last ones only. Drawn at about
/// half the sharpness of the screen: fast enough to follow the thumb.
class ScanPictures {
  ScanPictures._(this._document);

  static final _all = Expando<ScanPictures>();
  static ScanPictures of(PdfDocument document) => _all[document] ??= ScanPictures._(document);

  static const _kept = 24;

  final PdfDocument _document;
  final _pictures = <int, ui.Image>{}; // oldest first

  bool has(int page) => _pictures.containsKey(page);

  /// A copy to show, also after this one is dropped; the caller disposes it.
  ui.Image? copyOf(int page) => _pictures[page]?.clone();

  Future<void> draw(int page, double width) async {
    if (has(page)) return;
    final scan = _document.pages[page - 1];
    final raw = await scan.render(fullWidth: width, fullHeight: width * scan.height / scan.width);
    if (raw == null) return;
    final picture = await raw.createImage();
    raw.dispose();
    _pictures[page]?.dispose();
    _pictures[page] = picture;
    while (_pictures.length > _kept) {
      _pictures.remove(_pictures.keys.first)!.dispose();
    }
  }
}
