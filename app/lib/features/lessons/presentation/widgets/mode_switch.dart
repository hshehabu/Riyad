import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/presentation/settings_providers.dart';

/// With the kitab | Audio only: how every lesson opens. One quiet switch at the top of the
/// home page; the way that is on is softly tinted green. A tap, or a swipe across the home
/// page ([ModeSwipe]), changes it.
class ModeSwitch extends ConsumerWidget {
  const ModeSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final mode = ref.watch(settingsProvider.select((s) => s.mode));
    final settings = ref.read(settingsProvider.notifier);

    Widget half(StudyMode value, IconData icon, String label) {
      final on = mode == value;
      final content = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 19, color: on ? p.primary : p.muted),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: on ? p.primary : p.muted),
            ),
          ),
        ],
      );
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: on ? null : () => settings.setMode(value),
            child: Center(child: content),
          ),
        ),
      );
    }

    return Container(
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: p.border),
      ),
      child: Stack(
        children: [
          // The tinted half slides under the way that is on.
          AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: mode == StudyMode.kitab ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
            child: FractionallySizedBox(
              widthFactor: .5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.primary.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
          Row(
            children: [
              half(StudyMode.kitab, Icons.auto_stories_outlined, t.withKitab),
              half(StudyMode.audio, Icons.headphones_rounded, t.audioOnly),
            ],
          ),
        ],
      ),
    );
  }
}

/// A quick sideways swipe across [child] changes the way, as between tabs: to the left
/// brings the right-hand way, to the right the left-hand one (mirrored in Arabic).
class ModeSwipe extends ConsumerWidget {
  const ModeSwipe({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onHorizontalDragEnd: (details) {
      final v = details.primaryVelocity ?? 0;
      if (v.abs() < 300) return; // a slow drag is not a swipe
      final rtl = Directionality.of(context) == TextDirection.rtl;
      final toEnd = rtl ? v > 0 : v < 0; // "Audio only" is the second (end) half
      ref.read(settingsProvider.notifier).setMode(toEnd ? StudyMode.audio : StudyMode.kitab);
    },
    child: child,
  );
}
