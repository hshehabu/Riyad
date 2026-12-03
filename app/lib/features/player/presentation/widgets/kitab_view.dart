import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../l10n/gen/app_localizations.dart';

/// One document for the whole app, never disposed: opening the 552-page scan costs
/// seconds, so it is opened once and reused by every lesson. (Creating the reference
/// inside build() re-opened the PDF on every page swipe and reset the PageView.)
final _kitabRef = PdfDocumentRefAsset(ContentConfig.kitabAsset, autoDispose: false);

/// The scanned kitab as a right-to-left book: swipe right for the next page.
/// Opens at [startPage]; jumps there again whenever the lesson changes.
///
/// - Tap the page: [onTap] (the lesson page toggles focus mode).
/// - [fitWidth] (landscape): the page fills the width and scrolls vertically.
/// - [focus]: only the page itself: no border, padding, desk colour or buttons.
class KitabView extends StatefulWidget {
  const KitabView({super.key, required this.startPage, this.onTap, this.fitWidth = false, this.focus = false});

  final int startPage; // 1-based
  final VoidCallback? onTap;
  final bool fitWidth;
  final bool focus;

  @override
  State<KitabView> createState() => _KitabViewState();
}

class _KitabViewState extends State<KitabView> {
  late final PageController _pages = PageController(initialPage: widget.startPage - 1);
  late int _current = widget.startPage;
  bool _zoomed = false;

  @override
  void didUpdateWidget(KitabView old) {
    super.didUpdateWidget(old);
    if (old.startPage != widget.startPage) _goTo(widget.startPage, animate: false);
  }

  void _goTo(int page, {bool animate = true}) {
    if (!_pages.hasClients) return;
    final far = (page - _current).abs() > 2; // animating across many scans renders them all
    animate && !far
        ? _pages.animateToPage(page - 1, duration: const Duration(milliseconds: 280), curve: Curves.easeOut)
        : _pages.jumpToPage(page - 1);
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
    return ColoredBox(
      color: widget.focus ? Colors.white : p.kitabDesk,
      child: PdfDocumentViewBuilder(
        documentRef: _kitabRef,
        builder: (context, document) {
          if (document == null) return const Center(child: CircularProgressIndicator());
          final count = document.pages.length;
          return Stack(
            children: [
              // Right-to-left like the printed book, whatever the interface language.
              Directionality(
                textDirection: TextDirection.rtl,
                child: PageView.builder(
                  controller: _pages,
                  physics: _zoomed ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
                  itemCount: count,
                  onPageChanged: (i) => setState(() => _current = i + 1),
                  itemBuilder: (context, i) {
                    final pdfPage = PdfPageView(document: document, pageNumber: i + 1, backgroundColor: Colors.white);
                    final page = widget.focus
                        ? pdfPage
                        : DecoratedBox(
                            decoration: BoxDecoration(border: Border.all(color: p.border)),
                            child: pdfPage,
                          );
                    final inset = widget.focus ? 0.0 : 10.0;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onTap,
                      child: widget.fitWidth
                          ? _FitWidthPage(
                              aspect: document.pages[i].width / document.pages[i].height,
                              inset: inset,
                              child: page,
                            )
                          : _ZoomablePage(inset: inset, onZoomChanged: (z) => setState(() => _zoomed = z), child: page),
                    );
                  },
                ),
              ),
              if (!widget.focus)
                PositionedDirectional(
                  start: 12,
                  bottom: 12,
                  child: Row(
                    children: [
                      _Pill(label: t.pageN(_current)),
                      if (_current != widget.startPage) ...[
                        const SizedBox(width: 8),
                        _Pill(
                          label: t.goToStartPage,
                          icon: Icons.bookmark_rounded,
                          active: true,
                          onTap: () => _goTo(widget.startPage),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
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
  const _FitWidthPage({required this.aspect, required this.child, this.inset = 10});

  final double aspect;
  final double inset;
  final Widget child;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.symmetric(horizontal: inset * 1.6, vertical: inset),
    child: AspectRatio(aspectRatio: aspect, child: child),
  );
}

/// Pinch to zoom one page; page swiping is disabled while zoomed so panning works.
class _ZoomablePage extends StatefulWidget {
  const _ZoomablePage({required this.child, required this.onZoomChanged, this.inset = 10});

  final Widget child;
  final double inset;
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
    child: Padding(
      padding: EdgeInsets.all(widget.inset),
      child: Center(child: widget.child),
    ),
  );
}
