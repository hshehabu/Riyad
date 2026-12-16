import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app.dart' show routeObserver;
import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/list_end.dart';
import '../../../../core/widgets/sheikh_logo.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../player/presentation/player_providers.dart';
import '../../../player/presentation/widgets/mini_player.dart';
import '../../../progress/presentation/progress_providers.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../../settings/presentation/widgets/settings_sheet.dart';
import '../providers/lessons_providers.dart';
import '../widgets/continue_card.dart';
import '../widgets/kitab_tile.dart';
import '../widgets/lesson_tile.dart';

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
  final _scroll = ScrollController();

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
    final view = ref.watch(settingsProvider.select((s) => s.listView));
    final loaded = ref.watch(playerProvider.select((s) => s.lesson != null));

    return Scaffold(
      bottomNavigationBar: loaded ? const MiniPlayer() : null,
      body: SafeArea(
        bottom: false,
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
                  IconButton(
                    tooltip: t.settings,
                    icon: const Icon(Icons.tune_rounded),
                    onPressed: () => showSettingsSheet(context),
                  ),
                ],
              ),
            ),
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
              child: CustomScrollView(
                controller: _scroll,
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  // The mini player already shows a loaded lesson; this is for a fresh launch.
                  if (last != null && !searching && !loaded)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                      sliver: SliverToBoxAdapter(child: ContinueCard(lesson: last)),
                    ),
                  SliverPadding(
                    padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 4),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        children: [
                          if (searching)
                            Text(
                              t.lessons,
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: p.muted),
                            )
                          else
                            _ViewSwitch(
                              value: view,
                              onChanged: (v) {
                                ref.read(settingsProvider.notifier).setListView(v);
                                if (_scroll.hasClients) _scroll.jumpTo(0);
                              },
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
                  if (!searching && view == LessonListView.kutub)
                    ...ref
                        .watch(kitabLessonsProvider)
                        .when(
                          loading: () => [const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))],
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
                      loading: () => [const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))],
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
          ],
        ),
      ),
    );
  }
}

/// Books | All lessons: a compact two-option switch in the list header.
class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.value, required this.onChanged});

  final LessonListView value;
  final ValueChanged<LessonListView> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SegmentedButton<LessonListView>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        visualDensity: VisualDensity(horizontal: -2, vertical: -3),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
      ),
      segments: [
        ButtonSegment(value: LessonListView.kutub, label: Text(t.viewKutub)),
        ButtonSegment(value: LessonListView.all, label: Text(t.viewAll)),
      ],
      selected: {value},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}
