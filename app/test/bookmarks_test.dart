import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/app/theme/app_theme.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/features/bookmarks/bookmarks.dart';
import 'package:riyad/features/bookmarks/bookmarks_page.dart';
import 'package:riyad/features/lessons/domain/entities/lesson.dart';
import 'package:riyad/features/lessons/presentation/providers/lessons_providers.dart';
import 'package:riyad/l10n/gen/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Prefs implements SharedPreferencesWithCache {
  final lists = <String, List<String>>{};

  @override
  List<String>? getStringList(String key) => lists[key];

  @override
  Future<void> setStringList(String key, List<String> value) async => lists[key] = value;

  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

void main() {
  test('bookmarks: newest first, the same minute once, kept after a restart, removed and put back', () {
    final prefs = _Prefs();
    ProviderContainer app() {
      final c = ProviderContainer(overrides: [preferencesProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      return c;
    }

    final c = app();
    final marks = c.read(bookmarksProvider.notifier);
    const a = Bookmark(lesson: 12, at: Duration(minutes: 3), page: 40);
    const b = Bookmark(lesson: 30, at: Duration(minutes: 10), page: 77);
    marks.add(a);
    marks.add(b);
    marks.add(const Bookmark(lesson: 12, at: Duration(minutes: 3, seconds: 2), page: 41)); // the same moment
    expect(c.read(bookmarksProvider), [const Bookmark(lesson: 12, at: Duration(minutes: 3, seconds: 2), page: 41), b]);

    final again = app();
    expect(again.read(bookmarksProvider), hasLength(2));
    again.read(bookmarksProvider.notifier).remove(b);
    expect(app().read(bookmarksProvider), [const Bookmark(lesson: 12, at: Duration(minutes: 3, seconds: 2), page: 41)]);

    again.read(bookmarksProvider.notifier).restore(b, 1); // undo
    expect(app().read(bookmarksProvider).last, b);
  });

  testWidgets('a deleted bookmark can be put back, and the message goes away by itself', (tester) async {
    final prefs = _Prefs()..lists['bookmarks.v1'] = ['{"l":1,"s":180,"p":40}'];
    const lesson = Lesson(
      number: 1,
      audioFile: '1.mp4',
      duration: Duration(minutes: 40),
      sizeBytes: 1,
      startPage: 40,
      startPageVerified: true,
      babs: [1],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          lessonsProvider.overrideWith((ref) async => [lesson]),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const BookmarksPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bin = find.byIcon(Icons.delete_outline_rounded);
    await tester.tap(bin);
    await tester.pumpAndSettle();
    expect(bin, findsNothing);
    await tester.tap(find.byType(SnackBarAction));
    await tester.pumpAndSettle();
    expect(bin, findsOneWidget);

    await tester.tap(bin);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });
}
