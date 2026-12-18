import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/soft_back_button.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../downloads/presentation/downloads_providers.dart';
import '../../../reminder/presentation/reminder_providers.dart';
import '../../domain/entities/app_settings.dart';
import '../settings_providers.dart';

/// Few words, more pictures: the study helpers first, languages named in their own
/// script, themes shown as small previews of their real colours, and the space
/// downloads take. A page, not a sheet: it has grown, and the switches need room.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));

  // The page redraws in the new language at once.
  void _pickLanguage(BuildContext context, SettingsController ctrl, String? code) => ctrl.setLanguage(code);

  /// On: ask the phone first (Android 13+), and say so when notifications are blocked.
  Future<void> _setReminder(BuildContext context, WidgetRef ref, bool on) async {
    final ctrl = ref.read(settingsProvider.notifier);
    final notifications = ref.read(reminderNotificationsProvider);
    if (on && notifications != null && !await notifications.allow()) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).notificationsOff)));
      }
      return;
    }
    ctrl.setReminder(on: on);
  }

  /// A wheel, as in the Khatmah app: easier than the clock face, and the same everywhere.
  Future<void> _pickTime(BuildContext context, WidgetRef ref, int minutes) async {
    final t = AppLocalizations.of(context);
    final m = MaterialLocalizations.of(context);
    final p = AppPalette.of(context);
    var picked = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    final now = DateTime.now();
    final save = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t.dailyReminder,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.title),
              ),
              const SizedBox(height: 12),
              Container(
                height: 200,
                decoration: BoxDecoration(
                  color: p.controlSurface,
                  borderRadius: BorderRadius.circular(AppPalette.sheetRadius),
                ),
                child: CupertinoTheme(
                  data: CupertinoThemeData(
                    brightness: Theme.of(context).brightness,
                    textTheme: CupertinoTextThemeData(dateTimePickerTextStyle: TextStyle(fontSize: 22, color: p.title)),
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
                    initialDateTime: DateTime(now.year, now.month, now.day, picked.hour, picked.minute),
                    onDateTimeChanged: (d) => picked = TimeOfDay(hour: d.hour, minute: d.minute),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(sheet),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      child: Text(m.cancelButtonLabel),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(sheet, true),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      child: Text(m.saveButtonLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (save == true) ref.read(settingsProvider.notifier).setReminder(minutes: picked.hour * 60 + picked.minute);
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

    final time = TimeOfDay(hour: settings.reminderMinutes ~/ 60, minute: settings.reminderMinutes % 60);

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 60,
        leading: const Center(child: SoftBackButton()),
        title: Text(t.settings),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                _Label(icon: Icons.school_outlined, text: t.studySection),
                _SwitchCard(
                  icon: Icons.stairs_outlined,
                  title: t.stepByStep,
                  body: t.stepByStepHelp,
                  value: settings.stepByStep,
                  onChanged: ctrl.setStepByStep,
                ),
                const SizedBox(height: 10),
                _SwitchCard(
                  icon: Icons.notifications_none_rounded,
                  title: t.dailyReminder,
                  body: t.reminderHelp,
                  value: settings.reminderOn,
                  onChanged: (on) => _setReminder(context, ref, on),
                  // The time shows only when it matters; one tap changes it.
                  extra: settings.reminderOn
                      ? Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: ActionChip(
                            avatar: Icon(Icons.schedule_rounded, size: 18, color: p.primary),
                            label: Text(MaterialLocalizations.of(context).formatTimeOfDay(time)),
                            onPressed: () => _pickTime(context, ref, settings.reminderMinutes),
                          ),
                        )
                      : null,
                ),
                gap,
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
      ),
    );
  }
}

/// A setting that is on or off, said in a few words under its name.
class _SwitchCard extends StatelessWidget {
  const _SwitchCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.value,
    required this.onChanged,
    this.extra,
  });

  final IconData icon;
  final String title, body;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: value ? p.secondaryNeutral : p.controlSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppPalette.sheetRadius),
        side: BorderSide(color: value ? p.secondaryBorder : p.border),
      ),
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(AppPalette.sheetRadius),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, size: 22, color: value ? p.primary : p.muted),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: p.title),
                        ),
                        const SizedBox(height: 2),
                        Text(body, style: TextStyle(fontSize: 13, color: p.muted, height: 1.35)),
                      ],
                    ),
                  ),
                  Switch(value: value, onChanged: onChanged),
                ],
              ),
              if (extra != null) Padding(padding: const EdgeInsetsDirectional.only(start: 34, top: 6), child: extra),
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
