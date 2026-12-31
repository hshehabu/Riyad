import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/soft_back_button.dart';
import '../../l10n/gen/app_localizations.dart';
import '../lessons/domain/entities/lesson.dart';
import '../lessons/presentation/providers/lessons_providers.dart';
import '../player/presentation/pages/lesson_page.dart';
import '../player/presentation/player_providers.dart';
import '../progress/presentation/progress_providers.dart';
import 'bookmarks.dart';

/// One tap keeps this minute of [lesson] and the page in view.
class BookmarkButton extends ConsumerWidget {
  const BookmarkButton({super.key, required this.lesson, required this.page});

  final Lesson lesson;
  final int Function() page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return IconButton(
      tooltip: t.addBookmark,
      icon: const Icon(Icons.bookmark_add_outlined),
      onPressed: () {
        final loaded = ref.read(playerProvider).lesson == lesson;
        final at = loaded
            ? ref.read(audioPlayerRepositoryProvider).position
            : ref.read(progressProvider).positionOf(lesson.id);
        ref.read(bookmarksProvider.notifier).add(Bookmark(lesson: lesson.id, at: at, page: page()));
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(t.bookmarkSaved)));
      },
    );
  }
}

/// The bookmarks, newest first. A tap opens the lesson at its minute and page.
class BookmarksPage extends ConsumerWidget {
  const BookmarksPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BookmarksPage()));

  static Future<void> _go(BuildContext context, WidgetRef ref, Lesson lesson, Bookmark b) async {
    final player = ref.read(playerProvider.notifier);
    if (ref.read(playerProvider).lesson == lesson) {
      await player.seekTo(b.at);
    } else {
      ref.read(progressProvider.notifier).record(lesson.id, b.at, lesson.duration);
    }
    if (context.mounted) await LessonPage.open(context, lesson.number, kitab: true, page: b.page);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final list = ref.watch(bookmarksProvider);
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 60,
        leading: const Center(child: SoftBackButton()),
        title: Text(t.bookmarks),
      ),
      body: list.isEmpty
          ? Center(
              child: Text(t.noBookmarks, style: TextStyle(color: p.muted)),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(indent: 72),
              itemBuilder: (context, i) {
                final b = list[i];
                final lesson = ref.watch(lessonByNumberProvider(b.lesson));
                if (lesson == null) return const SizedBox.shrink();
                final bab = lesson.isIntroduction ? t.introduction : lesson.babName ?? t.babN(lesson.babs.first);
                return ListTile(
                  contentPadding: const EdgeInsetsDirectional.fromSTEB(20, 4, 8, 4),
                  leading: Icon(Icons.bookmark_rounded, color: p.primary),
                  title: Text(
                    '${t.lessonN(lesson.number)} · ${formatDuration(b.at)}',
                    style: TextStyle(fontWeight: FontWeight.w500, color: p.title),
                  ),
                  subtitle: Text(
                    '${t.pageN(b.page)} · $bab',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: UiFonts.classical, color: p.muted),
                  ),
                  trailing: IconButton(
                    tooltip: t.deleteBookmark,
                    color: p.muted,
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () {
                      final bookmarks = ref.read(bookmarksProvider.notifier)..remove(b);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(t.bookmarkDeleted),
                            persist: false,
                            action: SnackBarAction(label: t.undo, onPressed: () => bookmarks.restore(b, i)),
                          ),
                        );
                    },
                  ),
                  onTap: () => _go(context, ref, lesson, b),
                );
              },
            ),
    );
  }
}
