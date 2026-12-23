import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/list_end.dart';
import '../../../../core/widgets/sheikh_logo.dart';
import '../../../../core/widgets/soft_back_button.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../downloads/presentation/widgets/bulk_download.dart';
import '../../../player/presentation/pages/kitab_reader_page.dart';
import '../../../player/presentation/player_providers.dart';
import '../../../player/presentation/widgets/full_kitab_cover.dart';
import '../../../player/presentation/widgets/mini_player.dart';
import '../../../progress/presentation/progress_providers.dart';
import '../../domain/entities/kitab.dart';
import '../providers/lessons_providers.dart';
import '../widgets/lesson_tile.dart';

/// One book, in the same language as the home page: a header with the title and
/// progress, then each bab as a labelled card of its lessons. The title moves into
/// the app bar once the header scrolls away. Opens at the lesson last listened to.
class KitabPage extends ConsumerStatefulWidget {
  const KitabPage({super.key, required this.kitab});

  final int kitab;

  static Future<void> open(BuildContext context, int kitab) {
    FocusManager.instance.primaryFocus?.unfocus();
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => KitabPage(kitab: kitab)));
  }

  @override
  ConsumerState<KitabPage> createState() => _KitabPageState();
}

class _KitabPageState extends ConsumerState<KitabPage> {
  final _scroll = ScrollController();
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final show = _scroll.offset > 8; // divider under the top bar once the list moves
      if (show != _scrolled) setState(() => _scrolled = show);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final book = ref.watch(kitabLessonsProvider).value?.where((k) => k.kitab.number == widget.kitab).firstOrNull;
    final groups = ref.watch(babLessonsProvider(widget.kitab));
    final last = ref.read(progressProvider).lastLesson;

    final t = AppLocalizations.of(context);
    // The home page's top, mirrored: the back button takes the settings button's
    // place on the start side; title and logo, at the same sizes, sit on the end side.
    final topBar = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 16, 20, 8),
      child: Row(
        children: [
          const SoftBackButton(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'رياض الصالحين',
                  style: TextStyle(
                    fontFamily: UiFonts.classical,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: p.title,
                    height: 1.3,
                  ),
                ),
                Text(t.teacher, style: TextStyle(fontSize: 13, color: p.muted)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          const SheikhLogo(size: 52),
        ],
      ),
    );

    return Scaffold(
      bottomNavigationBar: ref.watch(playerProvider.select((s) => s.lesson != null)) ? const MiniPlayer() : null,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            topBar,
            AnimatedOpacity(
              opacity: _scrolled ? 1 : 0,
              duration: const Duration(milliseconds: 150),
              child: Divider(height: 1, color: p.border),
            ),
            Expanded(
              child: book == null
                  ? const SizedBox.shrink()
                  : CustomScrollView(
                      controller: _scroll,
                      slivers: [
                        SliverToBoxAdapter(child: _Header(book: book)),
                        SliverList.builder(
                          itemCount: groups.length,
                          itemBuilder: (_, i) => _BabSection(group: groups[i], lastLesson: last),
                        ),
                        const SliverToBoxAdapter(child: ListEnd()),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The cover (opens the full kitab at this book), with the book's title, progress and download.
class _Header extends ConsumerWidget {
  const _Header({required this.book});

  final KitabLessons book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final numbers = book.lessons.map((l) => l.number).toSet();
    final done = ref.watch(progressProvider.select((s) => s.completed.where(numbers.contains).length));
    final total = book.lessons.length;

    final kutub = ref.watch(kutubProvider).value ?? const <Kitab>[];
    final next = kutub.where((k) => k.startPage > book.kitab.startPage).firstOrNull;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 20, 0),
      child: Row(
        children: [
          FullKitabCover(
            width: 100,
            onTap: () => KitabReaderPage.open(context, page: book.kitab.startPage, until: next?.startPage ?? 10000),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.kitab.title,
                  style: TextStyle(
                    fontFamily: UiFonts.classical,
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: p.title,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  done == 0 ? t.lessonsInKitab(total) : t.completedCount(done, total),
                  style: TextStyle(fontSize: 13, color: p.muted),
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: total == 0 ? 0 : done / total,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                  backgroundColor: p.border,
                ),
                const SizedBox(height: 4),
                BulkDownloadLine(lessons: book.lessons),
                // The cover opens the kitab too, but words find it at once.
                TextButton.icon(
                  onPressed: () =>
                      KitabReaderPage.open(context, page: book.kitab.startPage, until: next?.startPage ?? 10000),
                  icon: const Icon(Icons.auto_stories_outlined, size: 20),
                  label: Text(t.openFullKitab),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 8, 8),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Bab 12" badge and the bab's name, then its lessons in one bordered card. A bab whose
/// lessons are all heard has a green badge with a tick.
class _BabSection extends ConsumerWidget {
  const _BabSection({required this.group, required this.lastLesson});

  final BabLessons group;
  final int? lastLesson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final done = ref.watch(progressProvider.select((s) => group.lessons.every((l) => s.completed.contains(l.number))));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, end: 6, bottom: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: done ? AppPalette.light.primary : p.secondaryNeutral,
                    borderRadius: BorderRadius.circular(AppPalette.radius),
                    border: Border.all(color: done ? AppPalette.light.primary : p.secondaryBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (done) ...[
                        const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        group.bab == null ? t.introduction : t.babN(group.bab!),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: done ? Colors.white : p.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (group.bab != null)
                  Expanded(
                    child: Text(
                      group.babName ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: UiFonts.classical,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: p.title,
                        height: 1.4,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                // A single lesson already has its own button.
                if (group.lessons.length > 1) BulkDownloadIcon(lessons: group.lessons),
              ],
            ),
          ),
          Material(
            color: p.canvas,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppPalette.sheetRadius),
              side: BorderSide(color: p.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, lesson) in group.lessons.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: 64, color: p.border),
                  LessonTile(
                    lesson: lesson,
                    showBab: false,
                    padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 6, 10),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
