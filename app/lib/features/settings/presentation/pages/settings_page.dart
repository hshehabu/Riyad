import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/soft_back_button.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../downloads/data/storage_places.dart';
import '../../../downloads/presentation/downloads_providers.dart';
import '../../../reminder/presentation/reminder_providers.dart';
import '../../domain/entities/app_settings.dart';
import '../settings_providers.dart';

/// Five rows in two quiet groups: a name, and on the right what it is set to. Whatever
/// needs choosing opens in a sheet, so the page itself stays short.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key, this.showSteps = false});

  /// Opened from a locked lesson: step by step lights up for a moment, to be found at once.
  final bool showSteps;

  static Future<void> open(BuildContext context, {bool showSteps = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SettingsPage(showSteps: showSteps)));

  static const _languageNames = {'am': 'አማርኛ', 'ar': 'العربية', 'en': 'English'};

  /// On: ask the phone first (Android 13+), and say so when notifications are blocked.
  Future<void> _setReminder(BuildContext context, WidgetRef ref, bool on) async {
    final notifications = ref.read(reminderNotificationsProvider);
    if (on && notifications != null && !await notifications.allow()) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).notificationsOff)));
      }
      return;
    }
    ref.read(settingsProvider.notifier).setReminder(on: on);
  }

  static Future<T?> _sheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), child: child),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    ref.watch(downloadsProvider); // refresh the storage figure when downloads change
    final bytes = ref.read(downloadsProvider.notifier).totalBytes;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: settings.reminderMinutes ~/ 60, minute: settings.reminderMinutes % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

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
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _Group(
                  children: [
                    _Glow(
                      on: showSteps,
                      child: _Row(
                        icon: Icons.stairs_outlined,
                        title: t.stepByStep,
                        subtitle: t.stepByStepHelp,
                        onTap: () => ctrl.setStepByStep(!settings.stepByStep),
                        trailing: Switch(value: settings.stepByStep, onChanged: ctrl.setStepByStep),
                      ),
                    ),
                    _Row(
                      icon: Icons.notifications_none_rounded,
                      title: t.dailyReminder,
                      subtitle: settings.reminderOn ? '$time · ${_days(context, settings.reminderDays)}' : null,
                      onTap: () => settings.reminderOn
                          ? _sheet<void>(context, const _ReminderSheet())
                          : _setReminder(context, ref, true),
                      trailing: Switch(value: settings.reminderOn, onChanged: (on) => _setReminder(context, ref, on)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _Group(
                  children: [
                    _Row(
                      icon: Icons.translate_rounded,
                      title: t.language,
                      value: _languageNames[settings.languageCode] ?? t.systemLanguage,
                      onTap: () => _sheet<void>(context, const _LanguageSheet()),
                    ),
                    _Row(
                      icon: Icons.palette_outlined,
                      title: t.appearance,
                      trailing: _Themes(selected: settings.theme, onPick: ctrl.setTheme),
                    ),
                    _Row(
                      icon: Icons.arrow_circle_down_outlined,
                      title: t.downloads,
                      value: t.megabytes(formatMegabytes(bytes)),
                      onTap: () => _sheet<void>(context, const _DownloadsSheet()),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// "Every day", or the short names of the days.
  static String _days(BuildContext context, Set<int> days) {
    if (days.length == 7) return AppLocalizations.of(context).everyDay;
    final name = DateFormat.E(Localizations.localeOf(context).languageCode);
    return [for (final d in days.toList()..sort()) name.format(_weekday(d))].join(' · ');
  }

  /// Some date on that day of the week (1 January 2024 was a Monday).
  static DateTime _weekday(int day) => DateTime(2024, 1, day);
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: AppPalette.of(context).title),
    ),
  );
}

/// The time on a wheel, as in the Khatmah app, and the days from Monday to Sunday.
class _ReminderSheet extends ConsumerStatefulWidget {
  const _ReminderSheet();

  @override
  ConsumerState<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends ConsumerState<_ReminderSheet> {
  late int _minutes = ref.read(settingsProvider).reminderMinutes;
  late final Set<int> _days = {...ref.read(settingsProvider).reminderDays};

  /// One day always stays: without any, the switch is the way to turn it off.
  void _toggle(int day) => setState(() {
    if (!_days.remove(day) || _days.isEmpty) _days.add(day);
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final m = MaterialLocalizations.of(context);
    final p = AppPalette.of(context);
    final now = DateTime.now();
    final full = DateFormat.EEEE(Localizations.localeOf(context).languageCode);
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(t.dailyReminder),
        SizedBox(
          height: landscape ? 120 : 180,
          child: CupertinoTheme(
            data: CupertinoThemeData(
              brightness: Theme.of(context).brightness,
              textTheme: CupertinoTextThemeData(dateTimePickerTextStyle: TextStyle(fontSize: 22, color: p.title)),
            ),
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.time,
              use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
              initialDateTime: DateTime(now.year, now.month, now.day, _minutes ~/ 60, _minutes % 60),
              onDateTimeChanged: (d) => _minutes = d.hour * 60 + d.minute,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var day = 1; day <= 7; day++)
              _Day(
                letter: m.narrowWeekdays[day % 7], // that list begins with Sunday
                name: full.format(SettingsPage._weekday(day)),
                selected: _days.contains(day),
                onTap: () => _toggle(day),
              ),
          ],
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () {
            ref.read(settingsProvider.notifier).setReminder(minutes: _minutes, days: _days);
            Navigator.pop(context);
          },
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: Text(m.saveButtonLabel),
        ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.letter, required this.name, required this.selected, required this.onTap});

  final String letter, name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? p.primary : p.controlSurface,
        shape: CircleBorder(side: BorderSide(color: selected ? p.primary : p.border)),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: 36,
            child: Center(
              child: Text(
                letter,
                textScaler: TextScaler.noScaling,
                style: TextStyle(fontSize: 14, color: selected ? p.onPrimary : p.muted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageSheet extends ConsumerWidget {
  const _LanguageSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final selected = ref.watch(settingsProvider.select((s) => s.languageCode));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SheetTitle(t.language),
        for (final code in [null, ...AppSettings.supportedLanguages])
          _Option(
            label: SettingsPage._languageNames[code] ?? t.systemLanguage,
            selected: selected == code,
            onTap: () {
              ref.read(settingsProvider.notifier).setLanguage(code);
              Navigator.pop(context);
            },
          ),
      ],
    );
  }
}

/// Where the lessons are kept, as the file manager shows it, and a choice when the phone
/// has a memory card.
class _DownloadsSheet extends ConsumerWidget {
  const _DownloadsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final places = ref.watch(storagePlacesProvider).value ?? const <StoragePlace>[];
    final choice = ref.watch(storageChoiceProvider);
    final at = places.where((s) => s.path == choice).firstOrNull ?? places.firstOrNull;
    String free(StoragePlace s) => t.freeSpace((s.freeBytes / (1 << 30)).toStringAsFixed(1));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(t.downloads),
        if (places.length > 1) ...[
          for (final place in places)
            _Option(
              icon: place.isCard ? Icons.sd_card_outlined : Icons.smartphone_rounded,
              label: place.isCard ? t.memoryCard : t.phoneStorage,
              detail: free(place),
              selected: place == at,
              onTap: () => ref.read(storageChoiceProvider.notifier).choose(place),
            ),
          const SizedBox(height: 10),
        ],
        if (at != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.controlSurface,
              borderRadius: BorderRadius.circular(AppPalette.sheetRadius),
            ),
            child: Row(
              children: [
                Icon(Icons.folder_outlined, size: 22, color: p.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ContentConfig.folder, style: TextStyle(fontSize: 15, color: p.title)),
                      const SizedBox(height: 2),
                      // A path reads from left to right in every language.
                      Text(
                        at.path.substring(at.path.indexOf('Android/').clamp(0, at.path.length)).replaceAll('/', ' › '),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(fontSize: 12, color: p.muted, height: 1.4),
                      ),
                    ],
                  ),
                ),
                if (places.length == 1) ...[
                  const SizedBox(width: 8),
                  Text(free(at), style: TextStyle(fontSize: 12, color: p.muted)),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.label, required this.selected, required this.onTap, this.icon, this.detail});

  final String label;
  final String? detail;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppPalette.radius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: SizedBox(
          height: 50,
          child: Row(
            children: [
              if (icon != null) ...[Icon(icon, size: 20, color: p.muted), const SizedBox(width: 12)],
              Expanded(
                child: Text(label, style: TextStyle(fontSize: 15, color: selected ? p.primary : p.title)),
              ),
              if (detail != null) Text(detail!, style: TextStyle(fontSize: 12, color: p.muted)),
              SizedBox(width: 34, child: selected ? Icon(Icons.check_rounded, size: 20, color: p.primary) : null),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rows that belong together on one soft card.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: p.controlSurface,
      borderRadius: BorderRadius.circular(AppPalette.sheetRadius + 4),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, row) in children.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: 50, color: p.border),
            row,
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, this.subtitle, this.value, this.trailing, this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle, value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 8),
          child: Row(
            children: [
              Icon(icon, size: 20, color: p.muted),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 15, color: p.title)),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(subtitle!, style: TextStyle(fontSize: 12.5, color: p.muted)),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (value != null) ...[
                Text(value!, style: TextStyle(fontSize: 14, color: p.muted)),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 20, color: p.muted),
              ],
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// The themes as small circles in their own colours; "auto" is half light, half dark.
class _Themes extends StatelessWidget {
  const _Themes({required this.selected, required this.onPick});

  final ThemePreference selected;
  final ValueChanged<ThemePreference> onPick;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (theme, name, colours) in [
          (ThemePreference.system, t.themeSystem, [AppPalette.light.canvas, AppPalette.dark.canvas]),
          (ThemePreference.light, t.themeLight, [AppPalette.light.canvas]),
          (ThemePreference.sepia, t.themeSepia, [AppPalette.sepia.secondaryNeutral]),
          (ThemePreference.dark, t.themeDark, [AppPalette.dark.canvas]),
        ])
          Semantics(
            button: true,
            selected: theme == selected,
            label: name,
            child: Tooltip(
              message: name,
              excludeFromSemantics: true,
              child: InkResponse(
                onTap: () => onPick(theme),
                radius: 20,
                child: SizedBox(
                  width: 38,
                  height: 44,
                  child: Center(
                    child: Container(
                      width: 30,
                      height: 30,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: theme == selected ? p.primary : Colors.transparent, width: 2),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: p.secondaryBorder),
                          gradient: LinearGradient(
                            colors: [colours.first, colours.first, colours.last, colours.last],
                            stops: const [0, 0.5, 0.5, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Lights up its row twice, softly, then leaves it alone.
class _Glow extends StatelessWidget {
  const _Glow({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!on) return child;
    final light = AppPalette.of(context).secondaryBorder;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 2),
      duration: const Duration(milliseconds: 2200),
      builder: (context, t, child) => ColoredBox(
        color: light.withValues(alpha: 0.8 * (1 - (2 * (t % 1) - 1).abs())),
        child: child,
      ),
      child: child,
    );
  }
}
