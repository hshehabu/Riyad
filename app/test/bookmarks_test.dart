import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riyad/core/storage/preferences_provider.dart';
import 'package:riyad/features/bookmarks/bookmarks.dart';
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
}
