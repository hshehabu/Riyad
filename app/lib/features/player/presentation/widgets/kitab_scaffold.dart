import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_palette.dart';
import 'scan_colors.dart';

/// A kitab between a top bar and controls at the bottom. Tapping the kitab toggles focus
/// mode (no bars, controls or system bars); in landscape the bars are lower.
class KitabScaffold extends StatefulWidget {
  const KitabScaffold({super.key, required this.appBar, required this.kitab, required this.controls});

  final Widget Function(bool landscape, double toolbarHeight) appBar;
  final Widget Function(bool landscape, Animation<double> focus, VoidCallback toggleFocus) kitab;
  final Widget Function(bool landscape) controls;

  @override
  State<KitabScaffold> createState() => _KitabScaffoldState();
}

class _KitabScaffoldState extends State<KitabScaffold> with SingleTickerProviderStateMixin {
  bool _focus = false;

  /// 0 = normal, 1 = focus mode. The bars fold away with it and the page grows.
  late final _focusAnimation = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
  late final _focusAmount = CurvedAnimation(parent: _focusAnimation, curve: Curves.easeInOut);

  /// Room of the system bars, remembered while focus mode hides them: otherwise it
  /// drops to zero at once and the page jumps.
  EdgeInsets _systemBars = EdgeInsets.zero;
  Orientation? _orientation;

  void _toggleFocus() {
    setState(() => _focus = !_focus);
    _focus ? _focusAnimation.forward() : _focusAnimation.reverse();
    SystemChrome.setEnabledSystemUIMode(_focus ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }

  @override
  void dispose() {
    if (_focus) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _focusAmount.dispose();
    _focusAnimation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final media = MediaQuery.of(context);
    final landscape = media.orientation == Orientation.landscape;
    final now = media.viewPadding;
    if (_orientation != media.orientation) {
      _orientation = media.orientation;
      _systemBars = now;
    } else {
      final kept = _systemBars;
      _systemBars = EdgeInsets.fromLTRB(
        math.max(kept.left, now.left),
        math.max(kept.top, now.top),
        math.max(kept.right, now.right),
        math.max(kept.bottom, now.bottom),
      );
    }
    final bars = _systemBars;
    final toolbarHeight = landscape ? 44.0 : kToolbarHeight;

    return PopScope(
      // Back leaves focus mode first.
      canPop: !_focus,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _focus) _toggleFocus();
      },
      child: MediaQuery(
        data: media.copyWith(padding: bars, viewPadding: bars),
        child: Scaffold(
          body: Column(
            children: [
              _Folding(
                focus: _focusAmount,
                edge: Alignment.bottomCenter,
                child: SizedBox(height: toolbarHeight + bars.top, child: widget.appBar(landscape, toolbarHeight)),
              ),
              Expanded(
                child: AnimatedBuilder(
                  animation: _focusAmount,
                  // In focus mode the page stays clear of the camera cut-out.
                  builder: (context, child) => ColoredBox(
                    color: Color.lerp(p.kitabDesk, ScanColors.paper(p), _focusAmount.value)!,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(bars.left, bars.top * _focusAmount.value, bars.right, 0),
                      child: child,
                    ),
                  ),
                  child: widget.kitab(landscape, _focusAmount, _toggleFocus),
                ),
              ),
              _Folding(focus: _focusAmount, edge: Alignment.topCenter, child: widget.controls(landscape)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A bar that slides off its screen edge as focus mode opens. It stays in the tree, so
/// it comes back complete instead of being rebuilt.
class _Folding extends StatelessWidget {
  const _Folding({required this.focus, required this.edge, required this.child});

  final Animation<double> focus;

  /// The side of the bar that stays visible longest (the one next to the kitab).
  final Alignment edge;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: focus,
    builder: (context, child) => ClipRect(
      child: Align(
        alignment: edge,
        heightFactor: 1 - focus.value,
        child: ExcludeSemantics(excluding: focus.value == 1, child: child),
      ),
    ),
    child: child,
  );
}
