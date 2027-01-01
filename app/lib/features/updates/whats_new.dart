import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_palette.dart';
import '../../l10n/gen/app_localizations.dart';

/// What [version] brought, shown once to those who updated to it. Someone new to the app has nothing to compare.
class WhatsNew extends StatelessWidget {
  const WhatsNew({super.key});

  /// The version that brought what is listed. It stays behind when a version only repairs things: nobody sees the same
  /// list twice.
  static const version = '1.3.0';

  static const _key = 'news.seen.v1';

  /// Whether to show it. To be asked before anything of this start is kept: an app without any memory is a new one.
  static bool due(SharedPreferencesWithCache prefs) {
    if (prefs.getString(_key) == version) return false;
    if (prefs.keys.isNotEmpty) return true;
    _seen(prefs);
    return false;
  }

  static void _seen(SharedPreferencesWithCache prefs) => prefs.setString(_key, version).ignore();

  static Future<void> show(BuildContext context, SharedPreferencesWithCache prefs) {
    _seen(prefs);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => const WhatsNew(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t.whatsNew,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: p.title),
            ),
            const SizedBox(height: 16),
            for (final line in [t.newSaved, t.newStop, t.newUpdates])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // As high as the first line of the text, whatever size the phone shows it in.
                    SizedBox(
                      height: MediaQuery.textScalerOf(context).scale(15) * 1.45,
                      child: Icon(Icons.check_rounded, size: 17, color: p.primary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(line, style: TextStyle(fontSize: 15, color: p.body, height: 1.45)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.understood)),
          ],
        ),
      ),
    );
  }
}
