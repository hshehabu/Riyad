import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/utils/format.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../lessons/domain/entities/lesson.dart';
import '../../domain/entities/download_status.dart';
import '../bulk_downloads_provider.dart';
import '../downloads_providers.dart';

/// An arrow in a circle, as in Telegram. The circle is empty before anything is here, shows
/// how far it is while unfinished; once the lesson is on the phone only light dots are left. While
/// bytes arrive the arrow is a cross: a tap stops, and the arrow then goes on from there
/// (nothing is fetched twice). The dots open a small menu to delete.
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
        ? Icon(Icons.more_vert_rounded, size: _size, color: p.muted)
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
              Icon(
                active ? Icons.close_rounded : Icons.arrow_downward_rounded,
                size: 13,
                color: active ? p.primary : p.muted,
              ),
            ],
          );
    final size = t.megabytes(formatMegabytes(lesson.sizeBytes));
    final tooltip = switch (status) {
      Downloading() => t.stopDownload,
      Downloaded() => t.downloaded,
      NotDownloaded(:final partial) => '${partial > 0 ? t.resumeDownload : t.download} · $size',
    };

    Future<void> onTap() async {
      switch (status) {
        case Downloading():
          ref.read(bulkDownloadsProvider.notifier).pause([lesson]); // when it is part of a whole book
          ctrl.stop(lesson.number);
        case Downloaded():
          if (await _menu(context, t) != true || !context.mounted) return;
          if (await _confirmed(context, t)) await ctrl.delete(lesson.number);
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

  /// Under the button. Says first that the lesson is here and how big it is; true when "delete" is chosen.
  Future<bool?> _menu(BuildContext context, AppLocalizations t) {
    final p = AppPalette.of(context);
    final button = context.findRenderObject()! as RenderBox;
    final screen = Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    return showMenu<bool>(
      context: context,
      position: RelativeRect.fromRect(
        button.localToGlobal(Offset(0, button.size.height + 4), ancestor: screen) & button.size,
        Offset.zero & screen.size,
      ),
      items: [
        PopupMenuItem(
          enabled: false,
          height: 40,
          child: Text(
            '${t.downloaded} · ${t.megabytes(formatMegabytes(lesson.sizeBytes))}',
            style: TextStyle(fontSize: 13, color: p.muted),
          ),
        ),
        PopupMenuItem(
          value: true,
          child: Row(
            spacing: 10,
            children: [
              Icon(Icons.delete_outline_rounded, size: 22, color: p.destructive),
              Flexible(
                child: Text(t.deleteDownload, style: TextStyle(fontSize: 15, color: p.destructive)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<bool> _confirmed(BuildContext context, AppLocalizations t) async {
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
          // Plain, in the warning colour: deleting is never the button that invites the tap.
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: AppPalette.of(c).destructive),
            child: Text(t.deleteDownload),
          ),
        ],
      ),
    );
    return ok ?? false;
  }
}
