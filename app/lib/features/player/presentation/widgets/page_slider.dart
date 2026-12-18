import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/theme/app_palette.dart';
import 'scan_colors.dart';
import 'scan_page.dart';
import 'scan_pictures.dart';

/// A thin slider over all the pages. It runs from right to left, like the book, in every
/// language. While it is dragged [target] holds the page under the thumb, which [PageScrub]
/// shows in the place of the kitab; the kitab itself moves there on release.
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

/// The page itself while the slider is dragged: it changes under the thumb, over the kitab.
class PageScrub extends StatefulWidget {
  const PageScrub({super.key, required this.document, required this.target, required this.fitWidth});

  final PdfDocument document;
  final ValueNotifier<int?> target;
  final bool fitWidth;

  @override
  State<PageScrub> createState() => _PageScrubState();
}

class _PageScrubState extends State<PageScrub> {
  late final _pictures = ScanPictures.of(widget.document);
  ui.Image? _picture;
  int? _page; // the one in the picture
  bool _drawing = false;

  @override
  void initState() {
    super.initState();
    widget.target.addListener(_onTarget);
  }

  @override
  void dispose() {
    widget.target.removeListener(_onTarget);
    _picture?.dispose();
    super.dispose();
  }

  void _onTarget() {
    if (widget.target.value == null) {
      // The kitab has moved there and begins with the same picture: nothing is seen to change.
      _picture?.dispose();
      setState(() => _picture = _page = null);
    } else {
      _draw();
    }
  }

  /// Draws the page pointed at now; pages passed meanwhile are skipped, so a fast drag
  /// never queues up work, and the last picture stays until the next one is ready.
  Future<void> _draw() async {
    if (_drawing) return;
    _drawing = true;
    try {
      while (mounted) {
        final page = widget.target.value;
        if (page == null || page == _page) return;
        await _pictures.draw(page, MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context) * 0.55);
        final picture = _pictures.copyOf(page);
        if (picture == null) return;
        if (!mounted || widget.target.value == null) return picture.dispose();
        final old = _picture;
        setState(() {
          _picture = picture;
          _page = page;
        });
        old?.dispose();
      }
    } finally {
      _drawing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final picture = _picture, page = _page;
    if (picture == null || page == null) return const SizedBox.shrink();
    final p = AppPalette.of(context);
    final inset = scanInset(widget.fitWidth);
    return IgnorePointer(
      child: ColoredBox(
        color: p.kitabDesk,
        child: LayoutBuilder(
          builder: (context, box) {
            final size = scanSize(
              widget.document.pages[page - 1],
              inset.deflateSize(box.biggest),
              fitWidth: widget.fitWidth,
            );
            return ClipRect(
              child: Padding(
                padding: inset,
                child: OverflowBox(
                  alignment: widget.fitWidth ? Alignment.topCenter : Alignment.center,
                  maxHeight: double.infinity,
                  child: Container(
                    width: size.width,
                    height: size.height,
                    foregroundDecoration: BoxDecoration(border: Border.all(color: p.border)),
                    child: ScanColors(
                      child: RawImage(image: picture, fit: BoxFit.fill),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
