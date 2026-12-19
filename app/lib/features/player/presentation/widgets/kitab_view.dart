import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../l10n/gen/app_localizations.dart';
import 'kitab_ref.dart';
import 'scan_colors.dart';
import 'scan_page.dart';

/// One document for the whole app, never released: opening the 552-page scan is slow,
/// so it is opened once and reused by every lesson.
///
/// Loaded in one go: with progressive loading pdfrx reports the remaining pages
/// later and clears pages it has already drawn, which shows as a white blink.
final kitabDocument = KitabRef(ContentConfig.kitabAsset);

bool _kept = false;

/// Opens the kitab ahead of the first lesson. The permanent listener matters: pdfrx
/// forgets the document when the last listener leaves, even with autoDispose off.
void warmUpKitab() {
  if (_kept) return;
  _kept = true;
  kitabDocument.resolveListenable()
    ..addListener(() {})
    ..load();
}

/// The scanned kitab as a right-to-left book: swipe right for the next page.
/// Opens at [startPage] and shows only [firstPage]..[lastPage] (by default the whole kitab).
/// Give it a new key when the lesson changes.
///
/// - Zoom and move as in any PDF reader (see [ScanPage]).
/// - Tap the page: [onTap] (the lesson page toggles focus mode).
/// - [fitWidth] (landscape): the page fills the width and scrolls vertically.
/// - [focus]: 0 → 1 as focus mode opens. At 1 only the page itself is left: no border,
///   padding, desk colour or buttons.
class KitabView extends StatefulWidget {
  const KitabView({
    super.key,
    required this.startPage,
    required this.focus,
    this.firstPage = 1,
    this.lastPage,
    this.startLine,
    this.showPageLabel = true,
    this.onPageChanged,
    this.onTap,
    this.fitWidth = false,
  });

  // Pages are 1-based PDF pages.
  final int startPage, firstPage;
  final int? lastPage;

  /// Where on [startPage] the Sheikh begins: marked beside the line.
  final ({double top, double bottom})? startLine;

  /// The page number in the corner.
  final bool showPageLabel;
  final ValueChanged<int>? onPageChanged;
  final VoidCallback? onTap;
  final bool fitWidth;
  final Animation<double> focus;

  @override
  State<KitabView> createState() => KitabViewState();
}

class KitabViewState extends State<KitabView> {
  late final PageController _pages = PageController(initialPage: widget.startPage - widget.firstPage);
  late int _current = widget.startPage;

  @override
  void initState() {
    super.initState();
    warmUpKitab();
  }

  /// [jump]: at once, as after the slider, which showed the page already.
  void goTo(int page, {bool jump = false}) {
    if (!_pages.hasClients || page == _current) return;
    final far = jump || (page - _current).abs() > 2; // animating across many scans renders them all
    final index = page - widget.firstPage;
    far
        ? _pages.jumpToPage(index)
        : _pages.animateToPage(index, duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    return AnimatedBuilder(
      animation: widget.focus,
      builder: (context, child) =>
          ColoredBox(color: Color.lerp(p.kitabDesk, ScanColors.paper(p), widget.focus.value)!, child: child),
      child: PdfDocumentViewBuilder(
        documentRef: kitabDocument,
        builder: (context, document) {
          if (document == null) return const _LateSpinner();
          return Stack(
            children: [
              // Right-to-left like the printed book, whatever the interface language.
              Directionality(
                textDirection: TextDirection.rtl,
                child: PageView.builder(
                  controller: _pages,
                  physics: const PageScrollPhysics(),
                  itemCount:
                      math.min(widget.lastPage ?? document.pages.length, document.pages.length) - widget.firstPage + 1,
                  onPageChanged: (i) {
                    setState(() => _current = widget.firstPage + i);
                    widget.onPageChanged?.call(_current);
                  },
                  itemBuilder: (context, i) => ScanPage(
                    document: document,
                    number: widget.firstPage + i,
                    focus: widget.focus,
                    marks: switch (widget.startLine) {
                      final line? when widget.firstPage + i == widget.startPage => _StartMark(line.top, line.bottom),
                      _ => null,
                    },
                    border: p.border,
                    fitWidth: widget.fitWidth,
                    onTap: widget.onTap,
                  ),
                ),
              ),
              if (widget.showPageLabel)
                PositionedDirectional(
                  start: 12,
                  bottom: 12,
                  child: AnimatedBuilder(
                    animation: widget.focus,
                    builder: (context, child) => IgnorePointer(
                      ignoring: widget.focus.value > 0,
                      child: Opacity(opacity: 1 - widget.focus.value, child: child),
                    ),
                    child: _PageLabel(t.pageN(_current)),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The Sheikh begins on this line: it is softly tinted, as with a highlighter, and an arrow
/// stands in the margin. Always on the right, where an Arabic line starts.
class _StartMark extends CustomPainter {
  const _StartMark(this.top, this.bottom);

  final double top, bottom;

  @override
  void paint(Canvas canvas, Size size) {
    const green = Color(0xFF12A268);
    final y = size.height * (top + bottom) / 2, w = size.width * .034, x = size.width * .99;
    canvas.drawRRect(
      RRect.fromLTRBR(
        size.width * .04,
        size.height * top,
        size.width * .95,
        size.height * bottom,
        Radius.circular(size.width * .01),
      ),
      Paint()..color = green.withValues(alpha: .2),
    );
    canvas.drawPath(
      Path()
        ..moveTo(x, y - w * .75)
        ..lineTo(x - w, y)
        ..lineTo(x, y + w * .75)
        ..close(),
      Paint()..color = green,
    );
  }

  @override
  bool shouldRepaint(_StartMark old) => old.top != top || old.bottom != bottom;
}

/// Only appears when the kitab is slow to open, so a quick opening never flashes it.
class _LateSpinner extends StatelessWidget {
  const _LateSpinner();

  @override
  Widget build(BuildContext context) => Center(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: const Interval(0.7, 1),
      builder: (context, opacity, child) => Opacity(opacity: opacity, child: child),
      child: const CircularProgressIndicator(),
    ),
  );
}

class _PageLabel extends StatelessWidget {
  const _PageLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.canvas,
        borderRadius: BorderRadius.circular(AppPalette.radius),
        border: Border.all(color: p.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          text,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: p.body),
        ),
      ),
    );
  }
}
