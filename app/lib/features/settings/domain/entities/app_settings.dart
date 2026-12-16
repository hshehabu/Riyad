import 'package:flutter/foundation.dart';

enum ThemePreference { system, light, dark, sepia }

/// When a lesson ends: stop, go on to the next one (and around again), or play it again.
enum LessonRepeat { off, all, one }

/// Home list: the lessons under their books (default), or one long list.
enum LessonListView { kutub, all }

@immutable
class AppSettings {
  const AppSettings({
    this.theme = ThemePreference.system,
    this.languageCode,
    this.speed = 1.0,
    this.repeat = LessonRepeat.off,
    this.listView = LessonListView.kutub,
  });

  final ThemePreference theme;

  /// 'am' | 'ar' | 'en'; null follows the phone's language.
  final String? languageCode;

  /// Playback speed, kept across lessons and launches.
  final double speed;

  final LessonRepeat repeat;

  final LessonListView listView;

  static const supportedLanguages = ['am', 'ar', 'en'];

  AppSettings copyWith({
    ThemePreference? theme,
    String? Function()? languageCode,
    double? speed,
    LessonRepeat? repeat,
    LessonListView? listView,
  }) => AppSettings(
    theme: theme ?? this.theme,
    languageCode: languageCode != null ? languageCode() : this.languageCode,
    speed: speed ?? this.speed,
    repeat: repeat ?? this.repeat,
    listView: listView ?? this.listView,
  );
}
