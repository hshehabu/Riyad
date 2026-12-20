import 'package:flutter/foundation.dart';

enum ThemePreference { system, light, dark, sepia }

/// When a lesson ends while only listening: stop, go on to the next one (and around again), or play it again.
enum LessonRepeat { off, all, one }

/// How a lesson opens: with the pages of the kitab (default), or only to listen.
enum StudyMode { audio, kitab }

@immutable
class AppSettings {
  const AppSettings({
    this.theme = ThemePreference.system,
    this.languageCode = defaultLanguage,
    this.speed = 1.0,
    this.repeat = LessonRepeat.off,
    this.stepByStep = false,
    this.reminderOn = false,
    this.reminderMinutes = defaultReminder,
    this.reminderDays = everyDay,
    this.mode = StudyMode.kitab,
  });

  final ThemePreference theme;

  /// 'am' | 'ar' | 'en'. Amharic, the language of the dars, until another is chosen:
  /// most phones in Ethiopia are set to English, so the phone's language says little.
  final String languageCode;
  static const defaultLanguage = 'am';

  /// Playback speed, kept across lessons and launches.
  final double speed;

  final LessonRepeat repeat;

  /// Each lesson opens after the one before is finished (see StepByStep).
  final bool stepByStep;

  /// The reminder, its time in minutes after midnight, and its days (1 = Monday, as in DateTime).
  final bool reminderOn;
  final int reminderMinutes;
  final Set<int> reminderDays;

  /// 8 in the evening, after the day's work and prayers.
  static const defaultReminder = 20 * 60;
  static const everyDay = {1, 2, 3, 4, 5, 6, 7};

  final StudyMode mode;

  static const supportedLanguages = ['am', 'ar', 'en'];

  AppSettings copyWith({
    ThemePreference? theme,
    String? languageCode,
    double? speed,
    LessonRepeat? repeat,
    bool? stepByStep,
    bool? reminderOn,
    int? reminderMinutes,
    Set<int>? reminderDays,
    StudyMode? mode,
  }) => AppSettings(
    theme: theme ?? this.theme,
    languageCode: languageCode ?? this.languageCode,
    speed: speed ?? this.speed,
    repeat: repeat ?? this.repeat,
    stepByStep: stepByStep ?? this.stepByStep,
    reminderOn: reminderOn ?? this.reminderOn,
    reminderMinutes: reminderMinutes ?? this.reminderMinutes,
    reminderDays: reminderDays ?? this.reminderDays,
    mode: mode ?? this.mode,
  );
}
