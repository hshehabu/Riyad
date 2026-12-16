import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../lessons/presentation/widgets/kitab_cover.dart';

/// The kitab's cover as a button that opens the full kitab. A small open book in its
/// corner tells that it can be opened.
class FullKitabCover extends StatelessWidget {
  const FullKitabCover({super.key, required this.width, required this.onTap, this.radius = 8});

  final double width, radius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final label = AppLocalizations.of(context).fullKitab;
    final cover = KitabCover(width: width, radius: radius);
    final large = width > 60;
    final badge = large ? 28.0 : 17.0;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              cover,
              PositionedDirectional(
                end: large ? 6 : -5,
                bottom: large ? 6 : -3,
                child: Container(
                  width: badge,
                  height: badge,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.canvas,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.border),
                  ),
                  child: Icon(Icons.auto_stories_rounded, size: badge * .58, color: p.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
