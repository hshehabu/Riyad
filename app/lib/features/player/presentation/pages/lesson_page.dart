import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/soft_back_button.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../downloads/presentation/widgets/download_button.dart';
import '../../../lessons/presentation/providers/lessons_providers.dart';
import '../player_providers.dart';
import '../widgets/kitab_view.dart';
import '../widgets/player_panel.dart';

/// The kitab, opened at the lesson's start page, with the player underneath.
/// Follows the player: skipping to another lesson re-opens the kitab at its page.
///
/// Tapping the kitab toggles focus mode (no app bar, controls or system bars);
/// in landscape the controls shrink to one row and the page fits the width.
class LessonPage extends ConsumerStatefulWidget {
  const LessonPage({super.key, required this.lessonNumber});

  final int lessonNumber;

  static Future<void> open(BuildContext context, int lessonNumber) {
    // Otherwise the route restores focus to the search field on the way back,
    // popping the keyboard up on the home page.
    FocusManager.instance.primaryFocus?.unfocus();
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LessonPage(lessonNumber: lessonNumber)));
  }

  @override
  ConsumerState<LessonPage> createState() => _LessonPageState();
}

class _LessonPageState extends ConsumerState<LessonPage> {
  bool _focus = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final all = await ref.read(lessonsProvider.future);
      final lesson = all.where((l) => l.number == widget.lessonNumber).firstOrNull;
      if (lesson != null && mounted) await ref.read(playerProvider.notifier).open(lesson);
    });
  }

  void _toggleFocus() {
    setState(() => _focus = !_focus);
    SystemChrome.setEnabledSystemUIMode(_focus ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }

  @override
  void dispose() {
    if (_focus) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = AppPalette.of(context);
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    final playing = ref.watch(playerProvider.select((s) => s.lesson));
    final lesson = playing ?? ref.watch(lessonByNumberProvider(widget.lessonNumber));
    final subtitle = lesson == null
        ? ''
        : lesson.isIntroduction
        ? t.introduction
        : '${t.babN(lesson.babs.first)} · ${lesson.babName ?? ''}';

    final appBar = AppBar(
      titleSpacing: 4,
      leadingWidth: 60,
      leading: const Center(child: SoftBackButton()),
      toolbarHeight: landscape ? 44 : kToolbarHeight,
      title: lesson == null
          ? null
          : landscape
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
            ),
      actions: [
        if (lesson != null) DownloadButton(lesson: lesson),
        const SizedBox(width: 4),
      ],
    );

    return PopScope(
      // Back leaves focus mode first.
      canPop: !_focus,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _focus) _toggleFocus();
      },
      child: Scaffold(
        appBar: _focus ? null : appBar,
        body: lesson == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: SafeArea(
                      bottom: false,
                      top: _focus,
                      child: KitabView(
                        startPage: lesson.startPage,
                        onTap: _toggleFocus,
                        fitWidth: landscape,
                        focus: _focus,
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    child: _focus ? const SizedBox(width: double.infinity) : PlayerPanel(compact: landscape),
                  ),
                ],
              ),
      ),
    );
  }
}
