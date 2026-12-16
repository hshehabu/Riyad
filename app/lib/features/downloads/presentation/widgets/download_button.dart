import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../lessons/domain/entities/lesson.dart';
import '../../domain/entities/download_status.dart';
import '../bulk_downloads_provider.dart';
import '../downloads_providers.dart';

/// One 22px circle for every state, so the row never shifts:
/// outline arrow (download) -> progress ring with a stop square (tap to cancel)
/// -> filled circle (downloaded; tap to delete).
class DownloadButton extends ConsumerWidget {
  const DownloadButton({super.key, required this.lesson});

  final Lesson lesson;

  static const _size = 22.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final status = ref.watch(downloadsProvider.select((s) => s.value?[lesson.number])) ?? const NotDownloaded();
    final ctrl = ref.read(downloadsProvider.notifier);

    final (tooltip, icon, onTap) = switch (status) {
      Downloading(:final progress) => (
        MaterialLocalizations.of(context).cancelButtonLabel,
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.square(
              dimension: _size - 2,
              child: CircularProgressIndicator(
                value: progress == 0 ? null : progress,
                strokeWidth: 2,
                backgroundColor: p.border,
              ),
            ),
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(1.5)),
            ),
          ],
        ),
        () {
          ref.read(bulkDownloadsProvider.notifier).cancel([lesson]); // also leaves a book or bab download
          ctrl.cancel(lesson);
        },
      ),
      Downloaded() => (
        t.downloaded,
        Container(
          width: _size - 2,
          height: _size - 2,
          decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle),
          child: Icon(Icons.arrow_downward_rounded, size: 13, color: p.onPrimary),
        ),
        () => _confirmDelete(context, t, () => ctrl.delete(lesson.number)),
      ),
      NotDownloaded() => (
        '${t.download} · ${t.megabytes(formatMegabytes(lesson.sizeBytes))}',
        Icon(Icons.arrow_circle_down_outlined, size: _size, color: p.muted.withValues(alpha: 0.7)),
        () async {
          try {
            await ctrl.download(lesson);
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.downloadFailed)));
            }
          }
        },
      ),
    };

    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        child: SizedBox.square(dimension: 40, child: Center(child: icon)),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AppLocalizations t, Future<void> Function() delete) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.lessonN(lesson.number)),
        content: Text(t.deleteDownloadQuestion(formatMegabytes(lesson.sizeBytes))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
          ),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t.deleteDownload)),
        ],
      ),
    );
    if (ok == true) await delete();
  }
}
