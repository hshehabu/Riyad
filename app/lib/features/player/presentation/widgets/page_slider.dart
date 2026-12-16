import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/theme/app_palette.dart';

/// A thin slider over all the pages. It runs from right to left, like the book, in every
/// language. While it is dragged [target] holds the page under the thumb ([PagePreview]
/// shows it); the kitab moves there on release.
class PageSlider extends StatelessWidget {
  const PageSlider({
    super.key,
    required this.page,
    required this.target,
    required this.count,
    required this.onGo,
    this.label = _plain,
  });

  final ValueNotifier<int> page;
  final ValueNotifier<int?> target;
  final int count;
  final ValueChanged<int> onGo;

  /// The number to show for a page.
  final String Function(int page) label;

  static String _plain(int page) => '$page';

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    Widget number(int page, {bool current = false}) => SizedBox(
      width: 52,
      child: Text(
        label(page),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          fontWeight: current ? FontWeight.w500 : FontWeight.w400,
          color: current ? p.title : p.muted,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.controlSurface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: ListenableBuilder(
            listenable: Listenable.merge([page, target]),
            builder: (context, _) {
              final shown = target.value ?? page.value;
              return Row(
                children: [
                  number(shown, current: true),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 2,
                        inactiveTrackColor: p.border,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 7,
                          elevation: 0,
                          pressedElevation: 0,
                        ),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
                      ),
                      child: Slider(
                        min: 1,
                        max: count < 2 ? 2 : count.toDouble(),
                        value: shown.clamp(1, count < 2 ? 2 : count).toDouble(),
                        semanticFormatterCallback: (v) => label(v.round()),
                        onChanged: count < 2 ? null : (v) => target.value = v.round(),
                        onChangeEnd: (v) {
                          page.value = v.round();
                          onGo(v.round());
                          target.value = null;
                        },
                      ),
                    ),
                  ),
                  number(count),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A small picture of the page the slider points at, above the thumb.
class PagePreview extends StatefulWidget {
  const PagePreview({super.key, required this.document, required this.target, required this.height});

  final PdfDocument document;
  final ValueNotifier<int?> target;
  final double height;

  @override
  State<PagePreview> createState() => _PagePreviewState();
}

class _PagePreviewState extends State<PagePreview> {
  static const _kept = 40;

  /// Pictures already drawn, oldest first.
  final _pictures = <int, ui.Image>{};
  int? _shown;
  int _last = 1; // where it fades out
  bool _drawing = false;

  @override
  void initState() {
    super.initState();
    widget.target.addListener(_onTarget);
  }

  @override
  void dispose() {
    widget.target.removeListener(_onTarget);
    for (final picture in _pictures.values) {
      picture.dispose();
    }
    super.dispose();
  }

  void _onTarget() {
    setState(() => _last = widget.target.value ?? _last);
    _draw();
  }

  /// Draws the page pointed at now; pages passed meanwhile are skipped, so a fast drag
  /// never queues up work.
  Future<void> _draw() async {
    if (_drawing) return;
    _drawing = true;
    try {
      while (mounted) {
        final page = widget.target.value;
        if (page == null || page == _shown) return;
        if (!_pictures.containsKey(page)) {
          final scan = widget.document.pages[page - 1];
          final height = widget.height * MediaQuery.devicePixelRatioOf(context);
          final raw = await scan.render(fullWidth: height * scan.width / scan.height, fullHeight: height);
          if (raw == null) return;
          final picture = await raw.createImage();
          raw.dispose();
          if (!mounted) return picture.dispose();
          _pictures[page] = picture;
        }
        setState(() => _shown = page);
        if (_pictures.length > _kept) _pictures.remove(_pictures.keys.firstWhere((k) => k != page))!.dispose();
      }
    } finally {
      _drawing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final pages = widget.document.pages;
    final scan = pages[_last - 1];
    final along = pages.length < 2 ? 0.0 : (_last - 1) / (pages.length - 1);
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: widget.target.value == null ? 0 : 1,
        duration: const Duration(milliseconds: 140),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Align(
            alignment: Alignment(1 - 2 * along, 1), // page 1 is on the right
            child: Container(
              width: widget.height * scan.width / scan.height,
              height: widget.height,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 4))],
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              child: _shown == null ? null : RawImage(image: _pictures[_shown], fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}
