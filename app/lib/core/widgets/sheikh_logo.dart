import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../theme/app_palette.dart';

/// The Sheikh's emblem (white background), framed like other design-system tiles.
class SheikhLogo extends StatelessWidget {
  const SheikhLogo({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppPalette.radius),
        border: Border.all(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(ContentConfig.logoAsset, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
    );
  }
}
