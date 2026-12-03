import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_palette.dart';
import '../../features/settings/domain/entities/app_settings.dart';

/// Light, dark and sepia themes in the Dusty Green design system (as in Tafaseer):
/// flat surfaces, 1px borders instead of shadows, 4.8px corners, Tajawal
/// (+ Noto Sans Ethiopic for Amharic).
abstract final class AppTheme {
  static ThemeData light() => build(AppPalette.light);

  static ThemeData dark() => build(AppPalette.dark);

  static ThemeData sepia() => build(AppPalette.sepia);

  static TextStyle _ui({double? size, FontWeight? weight, Color? color}) => TextStyle(
    fontFamily: UiFonts.interface,
    fontFamilyFallback: UiFonts.fallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
  );

  static ThemeData build(AppPalette p) {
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
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      fontFamily: UiFonts.interface,
      fontFamilyFallback: UiFonts.fallback,
    );
    final text = base.textTheme.apply(
      bodyColor: p.body,
      displayColor: p.title,
      fontFamily: UiFonts.interface,
      fontFamilyFallback: UiFonts.fallback,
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
        titleTextStyle: _ui(size: 20, weight: FontWeight.w700, color: p.title),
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
        titleTextStyle: _ui(size: 16, weight: FontWeight.w500, color: p.title),
        subtitleTextStyle: _ui(size: 13, color: p.muted),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.controlSurface,
        selectedColor: p.secondaryNeutral,
        side: border,
        shape: const RoundedRectangleBorder(borderRadius: radius),
        labelStyle: _ui(size: 13, weight: FontWeight.w500, color: p.body),
        secondaryLabelStyle: _ui(size: 13, weight: FontWeight.w700, color: p.primary),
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
        textStyle: _ui(size: 14, color: p.body),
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
        contentTextStyle: _ui(color: p.onToast),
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
  static (ThemeData, ThemeData, ThemeMode) forPreference(ThemePreference preference) => switch (preference) {
    ThemePreference.system => (light(), dark(), ThemeMode.system),
    ThemePreference.light => (light(), dark(), ThemeMode.light),
    ThemePreference.dark => (light(), dark(), ThemeMode.dark),
    ThemePreference.sepia => (sepia(), dark(), ThemeMode.light),
  };
}
