import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app.dart' show routeObserver;
import '../../../bookmarks/bookmarks.dart';
import '../../../bookmarks/bookmarks_page.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/list_end.dart';
import '../../../../core/widgets/sheikh_logo.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../player/presentation/player_providers.dart';
import '../../../player/presentation/widgets/mini_player.dart';
import '../../../progress/presentation/progress_providers.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import '../../../updates/update_card.dart';
import '../providers/lessons_providers.dart';
import '../widgets/continue_card.dart';
import '../widgets/kitab_tile.dart';
import '../widgets/lesson_tile.dart';
import '../widgets/mode_switch.dart';

/// Header and search bar stay fixed; only the lessons scroll. The search field and the
/// list filter share one source of truth ([lessonQueryProvider] <-> [_search]), so the
/// box can never look empty while the list is still filtered.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> with RouteAware {
  late final _search = TextEditingController(text: ref.read(lessonQueryProvider));
  final _searchFocus = FocusNode();
  final _scroll = ScrollController(), _card = GlobalKey();

  /// The card of the lesson is scrolled away.
  bool _away = false;

  void _look() {
    if (!mounted || !_scroll.hasClients) return;
    final card = _card.currentContext?.findRenderObject();
    // Not built any more: far away.
    final away = card is! RenderBox || !card.attached
        ? _scroll.offset > 0
        : _scroll.offset > RenderAbstractViewport.of(card).getOffsetToReveal(card, 0).offset + card.size.height * .9;
    if (away != _away) setState(() => _away = away);
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_look);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) routeObserver.subscribe(this, route);
  }

  // A route restores focus to its last focused field when it is uncovered, which
  // popped the keyboard up on Back from a lesson. The field refuses focus while
  // covered and accepts it again once the restore has passed.
  // (TextField resets its node's canRequestFocus on every build, hence its own flag.)
  bool _covered = false;

  @override
  void didPushNext() {
    _searchFocus.unfocus();
    setState(() => _covered = true);
  }

  @override
  void didPopNext() {
    // After the pop transition (~300 ms), when the route's focus restore has happened.
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _covered = false);
    });
  }

  void _onQuery(String value) {
    ref.read(lessonQueryProvider.notifier).set(value);
    // New results start at the top; otherwise a list scrolled far down shows nothing.
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _clear() {
    _search.clear();
    _onQuery('');
    FocusScope.of(context).unfocus();
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final lessons = ref.watch(filteredLessonsProvider);
    final query = ref.watch(lessonQueryProvider);
    final lastNumber = ref.watch(progressProvider.select((s) => s.lastLesson));
    final last = lastNumber == null ? null : ref.watch(lessonByNumberProvider(lastNumber));
    final completed = ref.watch(progressProvider.select((s) => s.completed.length));
    final total = ref.watch(lessonsProvider).value?.length ?? 0;
    final searching = query.trim().isNotEmpty;
    final loaded = ref.watch(playerProvider.select((s) => s.lesson != null));

    // Back from a search empties it first; only then it leaves the app.
    return PopScope(
      canPop: !searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _clear();
      },
      child: Scaffold(
        // Only once the card of the lesson is out of sight, so it is never shown twice.
        bottomNavigationBar: loaded && (_away || searching || last == null) ? const MiniPlayer() : null,
        body: SafeArea(
          bottom: false,
          child: ModeSwipe(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 8, 8),
                  child: Row(
                    children: [
                      const SheikhLogo(size: 52),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // The book title stays Arabic in every language.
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
                      if (ref.watch(bookmarksProvider.select((b) => b.isNotEmpty)))
                        IconButton(
                          tooltip: t.bookmarks,
                          icon: const Icon(Icons.bookmarks_outlined),
                          onPressed: () => BookmarksPage.open(context),
                        ),
                      IconButton(
                        tooltip: t.settings,
                        icon: const Icon(Icons.tune_rounded),
                        onPressed: () => SettingsPage.open(context),
                      ),
                    ],
                  ),
                ),
                const Padding(padding: EdgeInsets.fromLTRB(20, 4, 20, 8), child: ModeSwitch()),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: ValueListenableBuilder(
                    valueListenable: _search,
                    builder: (context, value, _) => TextField(
                      controller: _search,
                      focusNode: _searchFocus,
                      canRequestFocus: !_covered,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.search,
                      onChanged: _onQuery,
                      onTapOutside: (_) => FocusScope.of(context).unfocus(),
                      // A soft pill, as in most apps today: no hard frame until it is in use.
                      decoration: InputDecoration(
                        hintText: t.searchHint,
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: value.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                                icon: const Icon(Icons.close_rounded),
                                onPressed: _clear,
                              ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  // Also when the list became shorter, or the phone was turned.
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: (_) {
                      WidgetsBinding.instance.addPostFrameCallback((_) => _look());
                      return false;
                    },
                    child: CustomScrollView(
                      controller: _scroll,
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        if (!searching)
                          const SliverPadding(
                            padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
                            sliver: SliverToBoxAdapter(child: UpdateCard()),
                          ),
                        if (last != null && !searching)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                            sliver: SliverToBoxAdapter(
                              child: ContinueCard(key: _card, lesson: last),
                            ),
                          ),
                        SliverPadding(
                          padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 4),
                          sliver: SliverToBoxAdapter(
                            child: Row(
                              children: [
                                Text(
                                  t.lessons,
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: p.muted),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    total == 0
                                        ? ''
                                        : searching
                                        ? t.resultsCount(lessons.value?.length ?? 0)
                                        : t.completedCount(completed, total),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.end,
                                    style: TextStyle(fontSize: 12, color: p.muted),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (!searching)
                          ...ref
                              .watch(kitabLessonsProvider)
                              .when(
                                loading: () => [
                                  const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
                                ],
                                error: (e, _) => [SliverFillRemaining(child: Center(child: Text('$e')))],
                                data: (books) => [
                                  SliverList.separated(
                                    itemCount: books.length,
                                    itemBuilder: (_, i) => KitabTile(book: books[i]),
                                    separatorBuilder: (_, _) => const Divider(indent: 72),
                                  ),
                                ],
                              )
                        else
                          ...lessons.when(
                            loading: () => [
                              const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
                            ],
                            error: (e, _) => [SliverFillRemaining(child: Center(child: Text('$e')))],
                            data: (list) => [
                              if (list.isEmpty)
                                SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: Center(
                                    child: Text(t.noResults, style: TextStyle(color: p.muted)),
                                  ),
                                )
                              else
                                SliverList.separated(
                                  itemCount: list.length,
                                  itemBuilder: (_, i) => LessonTile(lesson: list[i]),
                                  separatorBuilder: (_, _) => const Divider(indent: 72),
                                ),
                            ],
                          ),
                        const SliverToBoxAdapter(child: ListEnd()),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
