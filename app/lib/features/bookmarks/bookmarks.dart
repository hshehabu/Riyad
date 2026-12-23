import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/preferences_provider.dart';

/// A place to come back to: a minute of a lesson and the page that was open.
@immutable
class Bookmark {
  const Bookmark({required this.lesson, required this.at, required this.page});

  /// The lesson's id.
  final int lesson;
  final Duration at;

  /// The page of the kitab in view (1-based PDF page).
  final int page;

  Map<String, Object> toJson() => {'l': lesson, 's': at.inSeconds, 'p': page};

  static Bookmark? fromJson(String text) {
    try {
      final j = jsonDecode(text) as Map<String, dynamic>;
      return Bookmark(
        lesson: j['l'] as int,
        at: Duration(seconds: j['s'] as int),
        page: j['p'] as int,
      );
    } on Object {
      return null;
    }
  }

  @override
  bool operator ==(Object other) => other is Bookmark && other.lesson == lesson && other.at == at && other.page == page;

  @override
  int get hashCode => Object.hash(lesson, at, page);
}

/// The bookmarks, newest first, kept on the phone.
final bookmarksProvider = NotifierProvider<Bookmarks, List<Bookmark>>(Bookmarks.new);

class Bookmarks extends Notifier<List<Bookmark>> {
  static const _key = 'bookmarks.v1';

  @override
  List<Bookmark> build() => [
    for (final text in ref.watch(preferencesProvider).getStringList(_key) ?? const <String>[]) ?Bookmark.fromJson(text),
  ];

  /// The same minute of the same lesson is kept once, at the top.
  void add(Bookmark b) => _set([
    b,
    for (final old in state)
      if (old.lesson != b.lesson || (old.at - b.at).inSeconds.abs() > 5) old,
  ]);

  void remove(Bookmark b) => _set([
    for (final old in state)
      if (old != b) old,
  ]);

  /// Puts a deleted bookmark back where it was.
  void restore(Bookmark b, int at) => _set([...state]..insert(at.clamp(0, state.length), b));

  void _set(List<Bookmark> list) {
    state = list;
    ref.read(preferencesProvider).setStringList(_key, [for (final b in list) jsonEncode(b.toJson())]).ignore();
  }
}
