import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/presentation/settings_providers.dart';

/// Audio | Kitab: how the lessons of the list open.
class ModeSwitch extends ConsumerWidget {
  const ModeSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return SegmentedButton<StudyMode>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        visualDensity: VisualDensity(horizontal: -2, vertical: -3),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
      ),
      segments: [
        ButtonSegment(
          value: StudyMode.audio,
          icon: const Icon(Icons.headphones_rounded, size: 16),
          label: Text(t.modeAudio),
        ),
        ButtonSegment(
          value: StudyMode.kitab,
          icon: const Icon(Icons.auto_stories_outlined, size: 16),
          label: Text(t.modeKitab),
        ),
      ],
      selected: {ref.watch(settingsProvider.select((s) => s.mode))},
      onSelectionChanged: (s) => ref.read(settingsProvider.notifier).setMode(s.first),
    );
  }
}
