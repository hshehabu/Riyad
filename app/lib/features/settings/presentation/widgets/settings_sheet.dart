import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/pull_down_to_close.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../downloads/presentation/downloads_providers.dart';
import '../../domain/entities/app_settings.dart';
import '../settings_providers.dart';

Future<void> showSettingsSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true, // never under the status bar
  // Landscape: leave the top of the screen visible, so it reads as a sheet.
  constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height * 0.88),
  builder: (_) => const _SettingsSheet(),
);

/// Few words, more pictures: languages named in their own script, themes shown
/// as small previews of their real colours, and the space downloads take.
class _SettingsSheet extends ConsumerWidget {
  const _SettingsSheet();

  // The whole app redraws in the new language; close so the student sees it at once.
  void _pickLanguage(BuildContext context, SettingsController ctrl, String? code) {
    ctrl.setLanguage(code);
    Navigator.pop(context);
  }

  static const _languageNames = {'am': 'አማርኛ', 'ar': 'العربية', 'en': 'English'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final settings = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    ref.watch(downloadsProvider); // refresh the storage figure when downloads change
    final bytes = ref.read(downloadsProvider.notifier).totalBytes;
    // Landscape: languages and themes each fit on one row, so most of it shows without scrolling.
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    final gap = SizedBox(height: wide ? 16 : 24);

    return SafeArea(
      child: PullDownToClose(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t.settings,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.title),
              ),
              SizedBox(height: wide ? 14 : 20),
              _Label(icon: Icons.translate_rounded, text: t.language),
              GridView.count(
                crossAxisCount: wide ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: wide ? 3.0 : 3.6,
                children: [
                  _Choice(
                    label: t.systemLanguage,
                    icon: Icons.smartphone_rounded,
                    selected: settings.languageCode == null,
                    onTap: () => _pickLanguage(context, ctrl, null),
                  ),
                  for (final code in AppSettings.supportedLanguages)
                    _Choice(
                      label: _languageNames[code]!,
                      selected: settings.languageCode == code,
                      onTap: () => _pickLanguage(context, ctrl, code),
                    ),
                ],
              ),
              gap,
              _Label(icon: Icons.palette_outlined, text: t.appearance),
              Row(
                children: [
                  for (final (i, (pref, label)) in [
                    (ThemePreference.system, t.themeSystem),
                    (ThemePreference.light, t.themeLight),
                    (ThemePreference.sepia, t.themeSepia),
                    (ThemePreference.dark, t.themeDark),
                  ].indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _ThemeSwatch(
                        preference: pref,
                        label: label,
                        selected: settings.theme == pref,
                        aspectRatio: wide ? 2.0 : 0.85,
                        onTap: () => ctrl.setTheme(pref),
                      ),
                    ),
                  ],
                ],
              ),
              gap,
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: p.controlSurface,
                  borderRadius: BorderRadius.circular(AppPalette.sheetRadius),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.download_done_rounded, size: 20, color: p.primary),
                    const SizedBox(width: 10),
                    Text(t.downloads, style: TextStyle(fontSize: 14, color: p.body)),
                    const Spacer(),
                    Text(
                      t.megabytes(formatMegabytes(bytes)),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: p.title),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: p.muted),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: p.muted),
          ),
        ],
      ),
    );
  }
}

/// A large, plain option; the chosen one is outlined in green with a check.
class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.selected, required this.onTap, this.icon});

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: selected ? p.secondaryNeutral : p.canvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppPalette.sheetRadius),
        side: BorderSide(color: selected ? p.primary : p.border, width: selected ? 1.5 : 1),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppPalette.sheetRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              if (icon != null) ...[Icon(icon, size: 18, color: p.muted), const SizedBox(width: 8)],
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: selected ? p.title : p.body),
                ),
              ),
              if (selected) Icon(Icons.check_circle_rounded, size: 18, color: p.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tiny page in the theme's own colours, so no one needs to know what a name means.
/// "Auto" is half light, half dark.
class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch({
    required this.preference,
    required this.label,
    required this.selected,
    required this.onTap,
    this.aspectRatio = 0.85,
  });

  final ThemePreference preference;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final preview = switch (preference) {
      ThemePreference.system => Row(
        children: const [
          Expanded(child: _MiniPage(palette: AppPalette.light)),
          Expanded(child: _MiniPage(palette: AppPalette.dark)),
        ],
      ),
      ThemePreference.light => const _MiniPage(palette: AppPalette.light),
      ThemePreference.sepia => const _MiniPage(palette: AppPalette.sepia),
      ThemePreference.dark => const _MiniPage(palette: AppPalette.dark),
    };
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: aspectRatio,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: selected ? p.primary : p.border, width: selected ? 2 : 1),
              ),
              padding: EdgeInsets.all(selected ? 2 : 3),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Stack(
                  children: [
                    Positioned.fill(child: preview),
                    if (selected)
                      PositionedDirectional(
                        top: 4,
                        end: 4,
                        child: Container(
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: Icon(Icons.check_circle_rounded, size: 18, color: AppPalette.light.primary),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
              color: selected ? p.title : p.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Background, two lines of "text" and a green button, in one palette.
class _MiniPage extends StatelessWidget {
  const _MiniPage({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    Widget line(double widthFactor) => FractionallySizedBox(
      widthFactor: widthFactor,
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        height: 4,
        decoration: BoxDecoration(color: palette.muted.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(2)),
      ),
    );
    return ColoredBox(
      color: palette.canvas,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 6,
              width: 22,
              decoration: BoxDecoration(color: palette.title, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 7),
            line(0.9),
            const SizedBox(height: 5),
            line(0.7),
            const Spacer(),
            Container(
              height: 10,
              width: 18,
              decoration: BoxDecoration(color: palette.primary, borderRadius: BorderRadius.circular(3)),
            ),
          ],
        ),
      ),
    );
  }
}
