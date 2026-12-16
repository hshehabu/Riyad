import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/storage/preferences_provider.dart';
import '../../../../core/widgets/soft_back_button.dart';
import '../widgets/kitab_scaffold.dart';
import '../widgets/kitab_view.dart';
import '../widgets/page_slider.dart';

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
                  : PagePreview(document: document, target: _target, height: landscape ? 150 : 210),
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
          onGo: (page) => _view.currentState?.goTo(page),
        ),
      ),
    );
  }
}
