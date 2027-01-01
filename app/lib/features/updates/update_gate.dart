import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_palette.dart';
import '../../core/widgets/sheikh_logo.dart';
import '../../l10n/gen/app_localizations.dart';
import 'update_card.dart';
import 'updates.dart';

/// Around the whole app. When this version is no longer allowed, a page that only leads to the new one; else nothing.
class UpdateGate extends ConsumerWidget {
  const UpdateGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final required = ref.watch(updatesProvider.select((u) => u.required));
    return Stack(
      fit: StackFit.expand,
      children: [
        // Kept where it is, out of sight and out of reach.
        Offstage(
          offstage: required,
          child: TickerMode(enabled: !required, child: child),
        ),
        if (required) const _UpdatePage(),
      ],
    );
  }
}

class _UpdatePage extends ConsumerWidget {
  const _UpdatePage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final stage = ref.watch(updatesProvider.select((u) => u.stage));
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, room) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: room.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SheikhLogo(size: 88),
                        const SizedBox(height: 24),
                        Text(
                          updateTitle(t, stage) ?? t.updateRequired,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500, color: p.title, height: 1.4),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          t.updateKeeps,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, color: p.muted, height: 1.5),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: stage == UpdateStage.downloading
                              ? const LinearProgressIndicator(minHeight: 3)
                              : FilledButton(
                                  onPressed: ref.read(updatesProvider.notifier).update,
                                  child: Text(stage == UpdateStage.ready ? t.updateRestart : t.updateNow),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
