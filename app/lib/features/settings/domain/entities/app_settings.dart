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
    this.stepByStep = false,
    this.reminderOn = false,
    this.reminderMinutes = defaultReminder,
    this.listView = LessonListView.kutub,
  });

  final ThemePreference theme;

  /// 'am' | 'ar' | 'en'; null follows the phone's language.
  final String? languageCode;

  /// Playback speed, kept across lessons and launches.
  final double speed;

  final LessonRepeat repeat;

  /// Each lesson opens after the one before is finished (see StepByStep).
  final bool stepByStep;

  /// The daily reminder, and its time in minutes after midnight.
  final bool reminderOn;
  final int reminderMinutes;

  /// 8 in the evening, after the day's work and prayers.
  static const defaultReminder = 20 * 60;

  final LessonListView listView;

  static const supportedLanguages = ['am', 'ar', 'en'];

  AppSettings copyWith({
    ThemePreference? theme,
    String? Function()? languageCode,
    double? speed,
    LessonRepeat? repeat,
    bool? stepByStep,
    bool? reminderOn,
    int? reminderMinutes,
    LessonListView? listView,
  }) => AppSettings(
    theme: theme ?? this.theme,
    languageCode: languageCode != null ? languageCode() : this.languageCode,
    speed: speed ?? this.speed,
    repeat: repeat ?? this.repeat,
    stepByStep: stepByStep ?? this.stepByStep,
    reminderOn: reminderOn ?? this.reminderOn,
    reminderMinutes: reminderMinutes ?? this.reminderMinutes,
    listView: listView ?? this.listView,
  );
}
