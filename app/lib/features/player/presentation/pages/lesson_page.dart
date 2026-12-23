import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/soft_back_button.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../downloads/presentation/widgets/download_button.dart';
import '../../../lessons/domain/entities/lesson.dart';
import '../../../lessons/presentation/providers/lessons_providers.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../player_providers.dart';
import '../../../bookmarks/bookmarks_page.dart';
import '../widgets/full_kitab_cover.dart';
import '../widgets/kitab_scaffold.dart';
import '../widgets/kitab_view.dart';
import '../widgets/player_panel.dart';
import 'audio_page.dart';
import 'kitab_reader_page.dart';
import '../../../study/presentation/study_providers.dart';
import '../../../settings/presentation/pages/settings_page.dart';

/// The kitab, opened at the lesson's start page, with the player underneath. Opening it
/// starts nothing and fetches nothing: the lesson begins with the play button (or the
/// download ring), and whatever was playing goes on until then. While its lesson plays
/// it follows the player to the next one. Only the lesson's own pages are shown; the
/// cover in the bar opens the full kitab.
class LessonPage extends ConsumerStatefulWidget {
  const LessonPage({super.key, required this.lessonNumber, this.page, this.play = false});

  final int lessonNumber;

  /// The page to open at instead of the lesson's first (a bookmark).
  final int? page;

  /// Opened by a play button: start at once.
  final bool play;

  /// Opens the lesson the way chosen on the home page, or with the [kitab] in any case.
  /// Without the kitab it waits for the play button, unless that was what was tapped ([play]).
  static Future<void> open(BuildContext context, int lessonNumber, {bool? kitab, bool play = false, int? page}) {
    // Step by step: a lesson that is not open yet offers the one the student is at, or the
    // settings, where step by step is turned off.
    final container = ProviderScope.containerOf(context, listen: false);
    final at = container.read(lockedByProvider(lessonNumber));
    if (at != null) {
      return showLockedSheet(
        context,
        lessonNumber: lessonNumber,
        at: at,
        goOn: () => context.mounted ? open(context, at.id, kitab: kitab, play: true) : null,
        settings: () => context.mounted ? SettingsPage.open(context, showSteps: true) : null,
      );
    }
    // Otherwise the route restores focus to the search field on the way back,
    // popping the keyboard up on the home page.
    FocusManager.instance.primaryFocus?.unfocus();
    final pages = kitab ?? container.read(settingsProvider).mode == StudyMode.kitab;
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => pages
            ? LessonPage(lessonNumber: lessonNumber, page: page, play: play)
            : AudioPage(lessonNumber: lessonNumber, play: play),
      ),
    );
  }

  @override
  ConsumerState<LessonPage> createState() => _LessonPageState();
}

class _LessonPageState extends ConsumerState<LessonPage> {
  /// The lesson shown: the one opened, or where its playing went on to.
  late int _number = widget.lessonNumber;

  /// The page in view, where the full kitab opens, and the lesson it belongs to.
  int? _page, _pageOf;

  @override
  void initState() {
    super.initState();
    if (!widget.play) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final all = await ref.read(lessonsProvider.future);
      final lesson = all.where((l) => l.number == widget.lessonNumber).firstOrNull;
      if (lesson != null && mounted) await ref.read(playerProvider.notifier).open(lesson);
    });
  }

  /// While this lesson plays, the next one plays on; otherwise only the page turns.
  void _go(Lesson lesson, Lesson to) {
    final playing = ref.read(playbackStateProvider).value?.playing ?? false;
    if (playing && ref.read(playerProvider).lesson == lesson) ref.read(playerProvider.notifier).open(to);
    setState(() => _number = to.number);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    // Also when the bar, the notification or the headphones go to another lesson.
    ref.listen(playerProvider.select((s) => s.lesson), (before, now) {
      if (now != null && before?.number == _number) setState(() => _number = now.number);
    });
    final lesson = ref.watch(lessonByNumberProvider(_number));
    final subtitle = lesson == null
        ? ''
        : lesson.isIntroduction
        ? t.introduction
        : '${t.babN(lesson.babs.first)} · ${lesson.babName ?? ''}';

    if (lesson == null) return const Scaffold(body: SizedBox());
    final openAt = lesson.number == widget.lessonNumber ? widget.page : null;
    if (lesson.number != _pageOf) {
      _pageOf = lesson.number;
      _page = null; // another lesson: its own start page
    }

    final all = ref.watch(lessonsProvider).value ?? const <Lesson>[];
    final next = ref.read(adjacentLessonProvider)(all, lesson, 1);
    final nextStart = switch ((next, next?.startLine)) {
      (final next?, final line?) when next.startPage == (lesson.lastPage ?? next.startPage) => (
        page: next.startPage,
        top: line.top,
      ),
      _ => null,
    };

    Widget title(bool landscape) => landscape
        // One line in landscape: every pixel of height goes to the kitab.
        ? Text.rich(
            TextSpan(
              text: '${t.lessonN(lesson.number)}  ',
              children: [
                TextSpan(
                  text: subtitle,
                  style: TextStyle(fontFamily: UiFonts.classical, fontSize: 14, color: p.muted),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.lessonN(lesson.number)),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: UiFonts.classical, fontSize: 14, color: p.muted),
              ),
            ],
          );

    return KitabScaffold(
      appBar: (landscape, toolbarHeight) => AppBar(
        titleSpacing: 4,
        leadingWidth: 60,
        leading: const Center(child: SoftBackButton()),
        toolbarHeight: toolbarHeight,
        title: Row(
          children: [
            FullKitabCover(
              width: landscape ? 25 : 32,
              radius: 4,
              onTap: () => KitabReaderPage.open(context, page: _page ?? openAt ?? lesson.startPage),
            ),
            const SizedBox(width: 12),
            Expanded(child: title(landscape)),
          ],
        ),
        actions: [
          BookmarkButton(lesson: lesson, page: () => _page ?? openAt ?? lesson.startPage),
          DownloadButton(lesson: lesson),
          const SizedBox(width: 4),
        ],
      ),
      kitab: (landscape, focus, toggleFocus) => KitabView(
        key: ValueKey(lesson.number),
        startPage: lesson.startPage,
        openAt: openAt,
        startLine: lesson.startLine,
        nextStart: nextStart,
        firstPage: lesson.firstPage ?? 1,
        lastPage: lesson.lastPage,
        onPageChanged: (page) => _page = page,
        onTap: toggleFocus,
        fitWidth: landscape,
        focus: focus,
      ),
      controls: (landscape) => AnimatedSize(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.topCenter,
        child: PlayerPanel(lesson: lesson, compact: landscape, onGo: (to) => _go(lesson, to)),
      ),
    );
  }
}
