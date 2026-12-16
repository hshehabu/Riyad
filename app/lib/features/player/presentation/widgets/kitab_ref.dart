import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

/// A kitab from the app's assets, opened whole from memory.
///
/// pdfrx reads files above 1 MB in pieces, asking for each one across threads. That is
/// slower, and on Windows (where the tests run) it can wait for ever for a piece.
class KitabRef extends PdfDocumentRef {
  KitabRef(this.asset) : super(key: PdfDocumentRefKey(asset), autoDispose: false);

  final String asset;

  @override
  Future<PdfDocument> loadDocument(PdfDocumentLoaderProgressCallback progressCallback) async {
    await pdfrxFlutterInitialize();
    final file = await rootBundle.load(asset);
    final size = file.lengthInBytes;
    return PdfDocument.openCustom(
      read: (buffer, position, length) {
        buffer.setRange(0, length, file.buffer.asUint8List(file.offsetInBytes, size), position);
        return length;
      },
      fileSize: size,
      sourceName: 'asset:$asset',
      maxSizeToCacheOnMemory: size,
    );
  }

  @override
  bool get firstAttemptByEmptyPassword => true;

  @override
  PdfPasswordProvider? get passwordProvider => null;
}
