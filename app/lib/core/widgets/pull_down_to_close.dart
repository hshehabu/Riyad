import 'package:flutter/material.dart';

/// Closes the sheet when a list inside is already at its top and the reader
/// keeps pulling down, the way a sheet is expected to go away. The sheet's own
/// drag only works on its handle: the lists take every other drag.
class PullDownToClose extends StatefulWidget {
  const PullDownToClose({super.key, required this.child});

  final Widget child;

  @override
  State<PullDownToClose> createState() => _PullDownToCloseState();
}

class _PullDownToCloseState extends State<PullDownToClose> {
  /// How far past the top the finger must pull before the sheet closes.
  static const _threshold = 56.0;
  double _pulled = 0;
  bool _closing = false;

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || _closing) return false;
    switch (n) {
      // Android (clamping): pulling at the top reports overscroll.
      case OverscrollNotification(:final overscroll, :final dragDetails) when dragDetails != null && overscroll < 0:
        _pulled -= overscroll;
      // iOS (bouncing): the list itself moves past the top.
      case ScrollUpdateNotification(:final dragDetails) when dragDetails != null && n.metrics.pixels < 0:
        _pulled = -n.metrics.pixels;
      case ScrollEndNotification():
        _pulled = 0;
      case ScrollStartNotification():
        _pulled = 0;
      default:
        break;
    }
    if (_pulled > _threshold) {
      _closing = true;
      Navigator.of(context).maybePop();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(onNotification: _onScroll, child: widget.child);
}
