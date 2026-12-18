import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../lessons/domain/entities/lesson.dart';
import '../../domain/entities/download_status.dart';
import '../bulk_downloads_provider.dart';
import '../downloads_providers.dart';

/// Always the same arrow in a circle, so it never needs explaining. The circle is empty
/// before anything is here, shows how far it is while unfinished (in colour while bytes
/// arrive, grey while it waits), and is filled when the lesson is on the phone.
/// A tap starts, pauses or goes on; on a filled one it offers to delete.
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

    final (fraction, active) = switch (status) {
      Downloading(:final progress) => (progress.clamp(0.03, 1.0).toDouble(), true), // a start to be seen
      NotDownloaded(:final partial) => (partial > 0 ? partial.clamp(0.03, 1.0).toDouble() : 0.0, false),
      Downloaded() => (1.0, false),
    };
    final icon = status is Downloaded
        ? Container(
            width: _size - 2,
            height: _size - 2,
            decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle),
            child: Icon(Icons.arrow_downward_rounded, size: 13, color: p.onPrimary),
          )
        : Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.square(
                dimension: _size - 2,
                child: CircularProgressIndicator(
                  value: fraction,
                  strokeWidth: 1.8,
                  color: active ? p.primary : p.muted,
                  backgroundColor: fraction == 0 ? p.muted.withValues(alpha: 0.55) : p.border,
                ),
              ),
              Icon(Icons.arrow_downward_rounded, size: 13, color: active ? p.primary : p.muted),
            ],
          );
    final size = t.megabytes(formatMegabytes(lesson.sizeBytes));
    final tooltip = switch (status) {
      Downloading() => t.pauseDownload,
      Downloaded() => t.downloaded,
      NotDownloaded(:final partial) => '${partial > 0 ? t.resumeDownload : t.download} · $size',
    };

    Future<void> onTap() async {
      switch (status) {
        case Downloading():
          ref.read(bulkDownloadsProvider.notifier).pause([lesson]); // when it is part of a whole book
          ctrl.pause(lesson.number);
        case Downloaded():
          await _confirmDelete(context, t, () => ctrl.delete(lesson.number));
        case NotDownloaded():
          try {
            await ctrl.download(lesson);
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.downloadFailed)));
            }
          }
      }
    }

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
