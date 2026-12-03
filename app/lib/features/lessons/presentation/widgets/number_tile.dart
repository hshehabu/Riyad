import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';

enum NumberTileState { upcoming, current, completed }

/// 36px square lesson-number tile (design system "journey tile" states).
class NumberTile extends StatelessWidget {
  const NumberTile({super.key, required this.number, required this.state, this.icon});

  final int number;

  /// Shown instead of the number (e.g. for the opening chapters, which have none).
  final IconData? icon;
  final NumberTileState state;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final (fill, border, fg, width) = switch (state) {
      // A soft tint, not a solid block: a list of done lessons should stay calm.
      NumberTileState.completed => (p.secondaryNeutral, p.secondaryBorder, p.primary, 1.0),
      NumberTileState.current => (p.controlSurface, p.primaryDark, p.primaryDark, 1.8),
      NumberTileState.upcoming => (p.canvas, p.border, p.muted, 1.0),
    };
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppPalette.radius),
        border: Border.all(color: border, width: width),
      ),
      child: state == NumberTileState.completed || icon != null
          ? Icon(state == NumberTileState.completed ? Icons.check_rounded : icon, size: 18, color: fg)
          : Text(
              '$number',
              style: TextStyle(
                fontSize: number > 99 ? 13 : 14,
                fontWeight: state == NumberTileState.current ? FontWeight.w700 : FontWeight.w500,
                color: fg,
              ),
            ),
    );
  }
}
