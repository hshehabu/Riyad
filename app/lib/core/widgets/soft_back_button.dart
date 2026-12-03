import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// A quiet back button: the arrow inside a soft circle. The arrow follows the
/// reading direction (points right in Arabic).
class SoftBackButton extends StatelessWidget {
  const SoftBackButton({super.key, this.onPressed});

  /// Defaults to popping the current page.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Tooltip(
      message: MaterialLocalizations.of(context).backButtonTooltip,
      child: Material(
        color: p.controlSurface,
        shape: CircleBorder(side: BorderSide(color: p.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed ?? () => Navigator.maybePop(context),
          child: SizedBox.square(dimension: 38, child: Icon(Icons.arrow_back_rounded, size: 20, color: p.title)),
        ),
      ),
    );
  }
}
