import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_palette.dart';
import '../../features/settings/domain/entities/app_settings.dart';

/// Light, dark and sepia themes in the Dusty Green design system (as in Tafaseer):
/// flat surfaces, 1px borders instead of shadows, 4.8px corners, Tajawal
/// (+ Noto Sans Ethiopic for Amharic).
abstract final class AppTheme {
  /// [arabic]: the interface is in Arabic.
  static ThemeData light({bool arabic = false}) => build(AppPalette.light, arabic: arabic);

  static ThemeData dark({bool arabic = false}) => build(AppPalette.dark, arabic: arabic);

  static ThemeData sepia({bool arabic = false}) => build(AppPalette.sepia, arabic: arabic);

  static ThemeData build(AppPalette p, {bool arabic = false}) {
    final family = arabic ? UiFonts.arabic : UiFonts.latin;
    final fallback = arabic ? UiFonts.fallback : UiFonts.latinFallback;
    TextStyle ui({double? size, FontWeight? weight, Color? color}) =>
        TextStyle(fontFamily: family, fontFamilyFallback: fallback, fontSize: size, fontWeight: weight, color: color);
    final colors = ColorScheme(
      brightness: p.brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      primaryContainer: p.secondaryNeutral,
      onPrimaryContainer: p.primaryDark,
      secondary: p.primary,
      onSecondary: p.onPrimary,
      secondaryContainer: p.secondaryNeutral,
      onSecondaryContainer: p.primaryDark,
      tertiary: p.primary,
      onTertiary: p.onPrimary,
      error: p.destructive,
      onError: p.onPrimary,
      surface: p.canvas,
      onSurface: p.body,
      onSurfaceVariant: p.muted,
      surfaceContainerLowest: p.canvas,
      surfaceContainerLow: p.canvas,
      surfaceContainer: p.controlSurface,
      surfaceContainerHigh: p.controlSurface,
      surfaceContainerHighest: p.secondaryNeutral,
      outline: p.border,
      outlineVariant: p.border,
      inverseSurface: p.toast,
      onInverseSurface: p.onToast,
      shadow: Colors.transparent,
    );
    const radius = BorderRadius.all(Radius.circular(AppPalette.radius));
    final border = BorderSide(color: p.border);
    final base = ThemeData(useMaterial3: true, colorScheme: colors, fontFamily: family, fontFamilyFallback: fallback);
    final text = base.textTheme.apply(
      bodyColor: p.body,
      displayColor: p.title,
      fontFamily: family,
      fontFamilyFallback: fallback,
    );

    return base.copyWith(
      extensions: [p],
      scaffoldBackgroundColor: p.canvas,
      textTheme: text.copyWith(
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: p.title),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w500, color: p.title),
        titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w500, color: p.muted),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      dividerTheme: DividerThemeData(color: p.secondaryNeutral, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: p.canvas,
        foregroundColor: p.title,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: p.secondaryNeutral)),
        titleTextStyle: ui(size: 20, weight: FontWeight.w700, color: p.title),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: p.canvas,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: radius, side: border),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.muted,
        titleTextStyle: ui(size: 16, weight: FontWeight.w500, color: p.title),
        subtitleTextStyle: ui(size: 13, color: p.muted),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.controlSurface,
        selectedColor: p.secondaryNeutral,
        side: border,
        shape: const RoundedRectangleBorder(borderRadius: radius),
        labelStyle: ui(size: 13, weight: FontWeight.w500, color: p.body),
        secondaryLabelStyle: ui(size: 13, weight: FontWeight.w700, color: p.primary),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        showCheckmark: false,
        elevation: 0,
        pressElevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          shape: const RoundedRectangleBorder(borderRadius: radius),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: p.controlSurface,
          foregroundColor: p.muted,
          side: BorderSide(color: p.secondaryBorder),
          shape: const RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          shape: const RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(shape: const RoundedRectangleBorder(borderRadius: radius)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: p.canvas,
          foregroundColor: p.body,
          selectedBackgroundColor: p.secondaryNeutral,
          selectedForegroundColor: p.primaryDark,
          side: border,
          shape: const RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 3,
        activeTrackColor: p.primary,
        inactiveTrackColor: p.secondaryNeutral,
        thumbColor: p.primary,
        overlayColor: p.primary.withValues(alpha: 0.12),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.canvas,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: radius, side: border),
        textStyle: ui(size: 14, color: p.body),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.canvas,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: radius, side: border),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.canvas,
        modalBackgroundColor: p.canvas,
        elevation: 0,
        modalElevation: 0,
        dragHandleColor: p.secondaryBorder,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppPalette.sheetRadius)),
          side: border,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.toast,
        contentTextStyle: ui(color: p.onToast),
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(6))),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.controlSurface,
        isDense: true,
        border: OutlineInputBorder(borderRadius: radius, borderSide: border),
        enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: border),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary, linearTrackColor: p.secondaryNeutral),
      iconTheme: IconThemeData(color: p.title),
    );
  }

  /// (light theme, dark theme, mode) for MaterialApp.
  static (ThemeData, ThemeData, ThemeMode) forPreference(ThemePreference preference, {bool arabic = false}) =>
      switch (preference) {
        ThemePreference.system => (light(arabic: arabic), dark(arabic: arabic), ThemeMode.system),
        ThemePreference.light => (light(arabic: arabic), dark(arabic: arabic), ThemeMode.light),
        ThemePreference.dark => (light(arabic: arabic), dark(arabic: arabic), ThemeMode.dark),
        ThemePreference.sepia => (sepia(arabic: arabic), dark(arabic: arabic), ThemeMode.light),
      };
}
