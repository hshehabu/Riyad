import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:pdfrx/pdfrx.dart';

import 'scan_colors.dart';
import 'scan_pictures.dart';

/// Where a page sits before zooming: as large as fits, or as wide as the screen.
Size scanSize(PdfPage scan, Size room, {required bool fitWidth}) {
  final ratio = scan.width / scan.height;
  final width = fitWidth ? room.width : math.min(room.width, room.height * ratio);
  return Size(math.max(width, 1), math.max(width, 1) / ratio);
}

EdgeInsets scanInset(bool fitWidth) =>
    fitWidth ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10) : const EdgeInsets.all(10);

/// One page of the kitab, moved like in any PDF reader: pinch or double tap to zoom, drag
/// and fling to move about. At the edge of the page a drag turns to the next one. Once it
/// rests, the part in view is drawn again at full sharpness.
class ScanPage extends StatefulWidget {
  const ScanPage({
    super.key,
    required this.document,
    required this.number,
    required this.focus,
    required this.border,
    this.fitWidth = false,
    this.onTap,
    this.marks,
    this.line,
  });

  final PdfDocument document;
  final int number; // 1-based
  final Animation<double> focus;
  final Color border;
  final bool fitWidth;
  final VoidCallback? onTap;

  /// Painted over the page: the words searched for.
  final CustomPainter? marks;

  /// Where the reading starts, as a share of the height: a page higher than its room ([fitWidth]) opens there.
  final double? line;

  static const maxZoom = 5.0, doubleTapZoom = 2.5;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with TickerProviderStateMixin {
  double _zoom = 1;

  /// The corner of the page in the view.
  Offset _at = Offset.zero;

  /// Still to be brought to [ScanPage.line].
  late bool _toLine = widget.fitWidth && widget.line != null;

  // As laid out last.
  Size _room = Size.zero, _base = Size.zero;
  EdgeInsets _inset = EdgeInsets.zero;

  // The pinch: the zoom it began with, and the place on the page under the fingers.
  double _zoomBefore = 1;
  Offset _held = Offset.zero;

  late final Ticker _fling;
  (Simulation, Simulation)? _glide;
  late final AnimationController _jump;
  Offset _tapped = Offset.zero;

  /// The part in view at full sharpness, as a share of the page.
  final _sharp = ValueNotifier<(ui.Image, Rect)?>(null);
  int _drawing = 0;

  PdfPage get _scan => widget.document.pages[widget.number - 1];

  @override
  void initState() {
    super.initState();
    _fling = createTicker(_onFling);
    _jump = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  }

  @override
  void didUpdateWidget(ScanPage old) {
    super.didUpdateWidget(old);
    if (old.fitWidth != widget.fitWidth) {
      _still();
      _zoom = 1;
      _at = Offset.zero;
      _toLine = widget.fitWidth && widget.line != null;
      _blur();
    }
  }

  @override
  void dispose() {
    _drawing++;
    _fling.dispose();
    _jump.dispose();
    _sharp.value?.$1.dispose();
    _sharp.dispose();
    super.dispose();
  }

  // --- where the page may be ---

  static double _keep(double at, double size, double room, double before, double after) => size + before + after <= room
      ? before + (room - before - after - size) / 2
      : at.clamp(room - after - size, before);

  Offset _kept(Offset at) => Offset(
    _keep(at.dx, _base.width * _zoom, _room.width, _inset.left, _inset.right),
    _keep(at.dy, _base.height * _zoom, _room.height, _inset.top, _inset.bottom),
  );

  /// Whether the page itself can follow this drag; otherwise it turns to the next page.
  bool _canMove(Offset move) {
    final to = _kept(_at + move) - _kept(_at);
    return move.dx.abs() > move.dy.abs() ? to.dx.abs() > 0.5 : to.dy.abs() > 0.5;
  }

  // --- moving it ---

  void _still() {
    if (_fling.isActive) _fling.stop();
    _jump.stop();
  }

  void _onStart(ScaleStartDetails d) {
    _still();
    _at = _kept(_at);
    _zoomBefore = _zoom;
    _held = (d.localFocalPoint - _at) / _zoom;
  }

  void _onUpdate(ScaleUpdateDetails d) => setState(() {
    _zoom = (_zoomBefore * d.scale).clamp(1, ScanPage.maxZoom);
    _at = _kept(d.localFocalPoint - _held * _zoom);
  });

  void _onEnd(ScaleEndDetails d) {
    if (d.pointerCount > 0) return; // a finger is still down
    // Hardly closer, as after two fingers that only touched: whole again, or it would hold the next swipe.
    if (_zoom > 1 && _zoom < 1.08) {
      setState(() => _zoom = 1);
      _blur();
      return;
    }
    final v = d.velocity.pixelsPerSecond;
    if (v.distance < kMinFlingVelocity) {
      _sharpen();
      return;
    }
    _glide = (
      ClampingScrollSimulation(position: _at.dx, velocity: v.dx),
      ClampingScrollSimulation(position: _at.dy, velocity: v.dy),
    );
    _fling.start();
  }

  void _onFling(Duration elapsed) {
    final (x, y) = _glide!;
    final t = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final before = _at;
    setState(() => _at = _kept(Offset(x.x(t), y.x(t))));
    if ((x.isDone(t) && y.isDone(t)) || (_at == before && t > 0.05)) {
      _fling.stop();
      _sharpen();
    }
  }

  /// Closer to the place tapped, or back to the whole page.
  Future<void> _onDoubleTap() async {
    _still();
    final from = _zoom, to = _zoom > 1.05 ? 1.0 : ScanPage.doubleTapZoom;
    final place = (_tapped - _kept(_at)) / from;
    void step() {
      final t = Curves.easeOutCubic.transform(_jump.value);
      setState(() {
        _zoom = from + (to - from) * t;
        _at = _kept(_tapped - place * _zoom);
      });
    }

    _jump.addListener(step);
    try {
      await _jump.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    } finally {
      _jump.removeListener(step);
    }
    if (mounted) _sharpen();
  }

  // --- sharpness ---

  void _blur() {
    _drawing++;
    final old = _sharp.value?.$1;
    _sharp.value = null;
    old?.dispose();
  }

  /// The page is drawn once at the width of the screen; zoomed in, only what is in view is
  /// drawn again at the size it has now, which costs one screen of memory at any zoom.
  Future<void> _sharpen() async {
    final size = _base * _zoom;
    if (size.width <= MediaQuery.sizeOf(context).width * 1.1) return _blur();
    final at = _kept(_at);
    final seen = (Offset.zero & _room).intersect(at & size).shift(-at);
    if (seen.isEmpty) return;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final turn = ++_drawing;
    final raw = await _scan.render(
      x: (seen.left * dpr).floor(),
      y: (seen.top * dpr).floor(),
      width: (seen.width * dpr).ceil(),
      height: (seen.height * dpr).ceil(),
      fullWidth: size.width * dpr,
      fullHeight: size.height * dpr,
    );
    if (raw == null) return;
    final image = await raw.createImage();
    raw.dispose();
    if (turn != _drawing) return image.dispose(); // moved on meanwhile
    final old = _sharp.value?.$1;
    _sharp.value = (
      image,
      Rect.fromLTRB(seen.left / size.width, seen.top / size.height, seen.right / size.width, seen.bottom / size.height),
    );
    old?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = _Paper(
      document: widget.document,
      number: widget.number,
      focus: widget.focus,
      border: widget.border,
      marks: widget.marks,
      sharp: _sharp,
    );
    final settings = MediaQuery.maybeGestureSettingsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onDoubleTapDown: (d) => _tapped = d.localPosition,
      onDoubleTap: _onDoubleTap,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          _PageGestures: GestureRecognizerFactoryWithHandlers<_PageGestures>(
            _PageGestures.new,
            (g) => g
              ..slop = settings?.touchSlop ?? kTouchSlop
              ..canMove = _canMove
              ..onTouch = _still
              ..onStart = _onStart
              ..onUpdate = _onUpdate
              ..onEnd = _onEnd,
          ),
        },
        child: LayoutBuilder(
          builder: (context, box) => AnimatedBuilder(
            animation: widget.focus,
            builder: (context, page) {
              _room = box.biggest;
              _inset = scanInset(widget.fitWidth) * (1 - widget.focus.value);
              _base = scanSize(_scan, _inset.deflateSize(_room), fitWidth: widget.fitWidth);
              if (_toLine) {
                // A little below the top, so that the line before it shows too.
                _at = Offset(0, _room.height * .2 - widget.line! * _base.height);
                _toLine = false;
              }
              final at = _kept(_at);
              return Stack(
                children: [
                  Positioned(
                    left: at.dx,
                    top: at.dy,
                    width: _base.width * _zoom,
                    height: _base.height * _zoom,
                    child: page!,
                  ),
                ],
              );
            },
            child: page,
          ),
        ),
      ),
    );
  }
}

/// Takes a drag only when the page can follow it, and two fingers always; everything else
/// is left to the book, which turns the page.
///
/// Left to itself a [ScaleGestureRecognizer] also takes any drag of one finger that has gone far
/// enough: a quick flick, or a thumb that begins downwards, was held by a page that could not
/// move, and the book did not turn. So its own limit is out of reach, and [slop] is used here.
class _PageGestures extends ScaleGestureRecognizer {
  _PageGestures() {
    gestureSettings = const DeviceGestureSettings(touchSlop: double.infinity);
  }

  late double slop;
  late bool Function(Offset move) canMove;
  late VoidCallback onTouch;
  final _down = <int, Offset>{};

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    onTouch(); // a touch stops a page that is gliding
    _down[event.pointer] = event.position;
    if (_down.length == 2) resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent && _down.length == 1) {
      if (_down[event.pointer] case final from?) {
        final move = event.position - from;
        if (move.distance >= slop && canMove(move)) {
          resolve(GestureDisposition.accepted);
        }
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _down.remove(event.pointer);
    }
    super.handleEvent(event);
  }

  @override
  void rejectGesture(int pointer) {
    _down.remove(pointer);
    super.rejectGesture(pointer);
  }
}

/// The page itself. It is always drawn at the full screen width and only scaled to the
/// room it gets, so entering or leaving focus mode never redraws (or blanks) it.
class _Paper extends StatefulWidget {
  const _Paper({
    required this.document,
    required this.number,
    required this.focus,
    required this.border,
    required this.marks,
    required this.sharp,
  });

  final PdfDocument document;
  final int number;
  final Animation<double> focus;
  final Color border;
  final CustomPainter? marks;
  final ValueNotifier<(ui.Image, Rect)?> sharp;

  @override
  State<_Paper> createState() => _PaperState();
}

class _PaperState extends State<_Paper> {
  /// What the slider showed of this page, until it is drawn properly.
  late final ui.Image? _first = ScanPictures.of(widget.document).copyOf(widget.number);

  @override
  void initState() {
    super.initState();
    _first; // now, while the slider still has it
  }

  @override
  void dispose() {
    _first?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scan = widget.document.pages[widget.number - 1];
    final width = MediaQuery.sizeOf(context).width;
    final height = width * scan.height / scan.width;
    return AnimatedBuilder(
      animation: widget.focus,
      builder: (context, child) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(color: widget.border.withValues(alpha: widget.border.a * (1 - widget.focus.value))),
        ),
        child: child,
      ),
      // The marks are painted over the coloured page, so they keep their own colours in
      // the sepia and night themes.
      child: CustomPaint(
        foregroundPainter: widget.marks,
        child: ScanColors(
          child: FittedBox(
            fit: BoxFit.fill,
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PdfPageView(
                    document: widget.document,
                    pageNumber: widget.number,
                    // Blank paper (or the slider's picture) first, then the scan fades in on it.
                    decorationBuilder: (context, size, page, image) => ColoredBox(
                      color: Colors.white,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (_first != null && image == null) CustomPaint(painter: _Picture(_first)),
                          AnimatedOpacity(
                            opacity: image == null ? 0 : 1,
                            duration: Duration(milliseconds: _first == null ? 160 : 0),
                            child: image ?? const SizedBox.expand(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  ValueListenableBuilder(
                    valueListenable: widget.sharp,
                    builder: (context, sharp, _) =>
                        sharp == null ? const SizedBox.shrink() : CustomPaint(painter: _Picture(sharp.$1, sharp.$2)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An image over [part] (a share) of the page.
class _Picture extends CustomPainter {
  const _Picture(this.image, [this.part = const Rect.fromLTRB(0, 0, 1, 1)]);

  final ui.Image? image;
  final Rect part;

  @override
  void paint(Canvas canvas, Size size) {
    final image = this.image;
    if (image == null) return;
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTRB(part.left * size.width, part.top * size.height, part.right * size.width, part.bottom * size.height),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_Picture old) => old.image != image || old.part != part;
}
