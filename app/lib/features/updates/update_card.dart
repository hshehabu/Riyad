import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_palette.dart';
import '../../l10n/gen/app_localizations.dart';
import 'updates.dart';

/// On top of the home page, one row: a new version is there. Nothing when there is none.
class UpdateCard extends ConsumerWidget {
  const UpdateCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(updatesProvider);
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: update.stage == UpdateStage.none
          ? const SizedBox(width: double.infinity)
          : Padding(padding: const EdgeInsets.only(bottom: 8), child: _Card(update)),
    );
  }
}

class _Card extends ConsumerWidget {
  const _Card(this.update);

  final UpdateState update;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final offered = update.stage == UpdateStage.offered;
    final updates = ref.read(updatesProvider.notifier);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.controlSurface,
        borderRadius: BorderRadius.circular(AppPalette.radius),
        border: Border.all(color: p.border),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 0, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    updateTitle(t, update.stage) ?? t.updateOffered,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: p.title),
                  ),
                  if (update.daysLeft case final days? when offered)
                    Text(t.updateDaysLeft(days), style: TextStyle(fontSize: 12.5, color: p.destructive)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (update.stage == UpdateStage.downloading)
              const SizedBox(
                height: 48,
                child: Center(
                  widthFactor: 1,
                  child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              )
            else
              FilledButton(
                onPressed: updates.update,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8)),
                child: Text(offered ? t.updateNow : t.updateRestart),
              ),
            if (offered)
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: Icon(Icons.close_rounded, size: 20, color: p.muted),
                onPressed: updates.later,
              )
            else
              const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }
}

/// Once the user has said yes.
String? updateTitle(AppLocalizations t, UpdateStage stage) => switch (stage) {
  UpdateStage.downloading => t.updateDownloading,
  UpdateStage.ready => t.updateReady,
  _ => null,
};
