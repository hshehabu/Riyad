import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/storage/preferences_provider.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/widgets/soft_back_button.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../lessons/presentation/providers/lessons_providers.dart';
import '../widgets/kitab_scaffold.dart';
import '../widgets/kitab_view.dart';
import '../widgets/page_slider.dart';
import 'lesson_page.dart';
import '../../../study/presentation/study_providers.dart';

/// The full kitab, for reading without the player. Audio that is playing goes on.
/// The page is remembered for the next time.
class KitabReaderPage extends ConsumerStatefulWidget {
  const KitabReaderPage({super.key, required this.page});

  final int page;

  static const _key = 'reader.page.v1';

  /// Opens at [page]; with [until] (the start of the next book), where the reader left
  /// off when that was between the two.
  static Future<void> open(BuildContext context, {required int page, int? until}) {
    var start = page;
    if (until != null) {
      final left = ProviderScope.containerOf(context).read(preferencesProvider).getInt(_key);
      if (left != null && left > page && left < until) start = left;
    }
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => KitabReaderPage(page: start)));
  }

  @override
  ConsumerState<KitabReaderPage> createState() => _KitabReaderPageState();
}

class _KitabReaderPageState extends ConsumerState<KitabReaderPage> {
  final _view = GlobalKey<KitabViewState>();
  late final _page = ValueNotifier(widget.page);

  /// The page under the thumb while the slider is dragged.
  final _target = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _page.dispose();
    _target.dispose();
    super.dispose();
  }

  void _onPage(int page) {
    _page.value = page;
    ref.read(preferencesProvider).setInt(KitabReaderPage._key, page).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final scans = kitabDocument;
    return KitabScaffold(
      appBar: (landscape, toolbarHeight) => AppBar(
        titleSpacing: 4,
        leadingWidth: 60,
        leading: const Center(child: SoftBackButton()),
        toolbarHeight: toolbarHeight,
        title: Text(
          'رياض الصالحين',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontFamily: UiFonts.classical, fontSize: 20, fontWeight: FontWeight.w700),
        ),
        actions: [
          _LessonButton(page: _page),
          const SizedBox(width: 4),
        ],
      ),
      kitab: (landscape, focus, toggleFocus) => Stack(
        children: [
          KitabView(
            key: _view,
            startPage: widget.page,
            showPageLabel: false,
            onPageChanged: _onPage,
            onTap: toggleFocus,
            fitWidth: landscape,
            focus: focus,
          ),
          Positioned.fill(
            child: PdfDocumentViewBuilder(
              documentRef: scans,
              builder: (context, document) => document == null
                  ? const SizedBox.shrink()
                  : PageScrub(document: document, target: _target, fitWidth: landscape),
            ),
          ),
        ],
      ),
      controls: (landscape) => PdfDocumentViewBuilder(
        documentRef: scans,
        builder: (context, document) => PageSlider(
          page: _page,
          target: _target,
          count: document?.pages.length ?? widget.page,
          onGo: (page) => _view.currentState?.goTo(page, jump: true),
        ),
      ),
    );
  }
}

/// The lesson that explains the page in view: tap to listen to it.
class _LessonButton extends ConsumerWidget {
  const _LessonButton({required this.page});

  final ValueNotifier<int> page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessons = ref.watch(lessonsProvider).value ?? const [];
    final lessonFor = ref.watch(lessonForPageProvider);
    return ValueListenableBuilder(
      valueListenable: page,
      builder: (context, page, _) {
        final lesson = lessonFor(lessons, page);
        if (lesson == null) return const SizedBox.shrink();
        return Tooltip(
          message: AppLocalizations.of(context).lessonExplains,
          child: TextButton.icon(
            onPressed: () => LessonPage.open(context, lesson.id, kitab: true),
            // Step by step: a lock until the lessons before it are done.
            icon: Icon(
              ref.watch(lockedByProvider(lesson.id)) == null ? Icons.headphones_rounded : Icons.lock_outline_rounded,
              size: 18,
            ),
            label: Text('${lesson.number}'),
            style: TextButton.styleFrom(
              foregroundColor: AppPalette.of(context).primary,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 40),
            ),
          ),
        );
      },
    );
  }
}
