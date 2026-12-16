import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../l10n/gen/app_localizations.dart';

/// One document for the whole app, never released: opening the 552-page scan is slow,
/// so it is opened once and reused by every lesson.
///
/// Loaded in one go: with progressive loading pdfrx reports the remaining pages
/// later and clears pages it has already drawn, which shows as a white blink.
final kitabDocument = PdfDocumentRefAsset(ContentConfig.kitabAsset, autoDispose: false, useProgressiveLoading: false);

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
    this.showPageLabel = true,
    this.onPageChanged,
    this.onTap,
    this.fitWidth = false,
  });

  // Pages are 1-based PDF pages.
  final int startPage, firstPage;
  final int? lastPage;

  /// The page number in the corner, with the way back to the start page.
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
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    warmUpKitab();
  }

  void goTo(int page) {
    if (!_pages.hasClients || page == _current) return;
    final far = (page - _current).abs() > 2; // animating across many scans renders them all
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
    final border = p.border;
    return AnimatedBuilder(
      animation: widget.focus,
      builder: (context, child) =>
          ColoredBox(color: Color.lerp(p.kitabDesk, Colors.white, widget.focus.value)!, child: child),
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
                  physics: _zoomed ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
                  itemCount:
                      math.min(widget.lastPage ?? document.pages.length, document.pages.length) - widget.firstPage + 1,
                  onPageChanged: (i) {
                    setState(() => _current = widget.firstPage + i);
                    widget.onPageChanged?.call(_current);
                  },
                  itemBuilder: (context, i) {
                    final page = _ScanPage(
                      document: document,
                      number: widget.firstPage + i,
                      focus: widget.focus,
                      border: border,
                    );
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onTap,
                      child: widget.fitWidth
                          ? _FitWidthPage(focus: widget.focus, child: page)
                          : _ZoomablePage(
                              focus: widget.focus,
                              onZoomChanged: (z) => setState(() => _zoomed = z),
                              child: page,
                            ),
                    );
                  },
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
                    child: Row(
                      children: [
                        _Pill(label: t.pageN(_current)),
                        if (_current != widget.startPage) ...[
                          const SizedBox(width: 8),
                          _Pill(
                            label: t.goToStartPage,
                            icon: Icons.bookmark_rounded,
                            active: true,
                            onTap: () => goTo(widget.startPage),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One scan. It is always drawn at the full screen width and only scaled to the room
/// it gets, so entering or leaving focus mode never redraws (or blanks) it.
class _ScanPage extends StatelessWidget {
  const _ScanPage({required this.document, required this.number, required this.focus, required this.border});

  final PdfDocument document;
  final int number; // 1-based
  final Animation<double> focus;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final scan = document.pages[number - 1];
    final width = MediaQuery.sizeOf(context).width;
    return AspectRatio(
      aspectRatio: scan.width / scan.height,
      child: AnimatedBuilder(
        animation: focus,
        builder: (context, child) => DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border.all(color: border.withValues(alpha: border.a * (1 - focus.value))),
          ),
          child: child,
        ),
        child: FittedBox(
          fit: BoxFit.fill,
          child: SizedBox(
            width: width,
            height: width * scan.height / scan.width,
            child: PdfPageView(
              document: document,
              pageNumber: number,
              // Blank paper first, then the scan fades in on it.
              decorationBuilder: (context, size, page, image) => ColoredBox(
                color: Colors.white,
                child: AnimatedOpacity(
                  opacity: image == null ? 0 : 1,
                  duration: const Duration(milliseconds: 160),
                  child: image ?? const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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

/// Design-system pill: neutral (page number) or active (action).
class _Pill extends StatelessWidget {
  const _Pill({required this.label, this.icon, this.active = false, this.onTap});

  final String label;
  final IconData? icon;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: active ? p.secondaryNeutral : p.canvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppPalette.radius),
        side: BorderSide(color: active ? p.secondaryBorder : p.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppPalette.radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 16, color: p.primary), const SizedBox(width: 4)],
              Text(
                label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: active ? p.primary : p.body),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Landscape: the page fills the width (readable text) and scrolls vertically.
class _FitWidthPage extends StatelessWidget {
  const _FitWidthPage({required this.focus, required this.child});

  final Animation<double> focus;
  final Widget child;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: _FocusInset(focus: focus, inset: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), child: child),
  );
}

/// Pinch to zoom one page; page swiping is disabled while zoomed so panning works.
class _ZoomablePage extends StatefulWidget {
  const _ZoomablePage({required this.child, required this.onZoomChanged, required this.focus});

  final Widget child;
  final Animation<double> focus;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomablePage> createState() => _ZoomablePageState();
}

class _ZoomablePageState extends State<_ZoomablePage> {
  final _transform = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(() {
      final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
      if (zoomed != _zoomed) {
        setState(() => _zoomed = zoomed);
        widget.onZoomChanged(zoomed);
      }
    });
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    transformationController: _transform,
    minScale: 1,
    maxScale: 4,
    panEnabled: _zoomed,
    child: _FocusInset(
      focus: widget.focus,
      inset: const EdgeInsets.all(10),
      child: Center(child: widget.child),
    ),
  );
}

/// Room around the page that closes as focus mode opens.
class _FocusInset extends StatelessWidget {
  const _FocusInset({required this.focus, required this.inset, required this.child});

  final Animation<double> focus;
  final EdgeInsets inset;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: focus,
    builder: (context, child) => Padding(padding: inset * (1 - focus.value), child: child),
    child: child,
  );
}
