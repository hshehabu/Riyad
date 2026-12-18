import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/app_settings.dart';
import '../domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  const SettingsRepositoryImpl(this._prefs);

  final SharedPreferencesWithCache _prefs;
  static const _kTheme = 'settings.theme.v1';
  static const _kLanguage = 'settings.language.v1';
  static const _kSpeed = 'settings.speed.v1';
  static const _kRepeat = 'settings.repeat.v1';
  static const _kStepByStep = 'settings.stepByStep.v1';
  static const _kReminderOn = 'settings.reminderOn.v1';
  static const _kReminderAt = 'settings.reminderAt.v1';
  static const _kReminderDays = 'settings.reminderDays.v1';
  static const _kListView = 'settings.listView.v1';

  @override
  AppSettings load() {
    final language = _prefs.getString(_kLanguage);
    final days = {
      ...?_prefs.getStringList(_kReminderDays)?.map(int.tryParse).nonNulls,
    }.intersection(AppSettings.everyDay);
    return AppSettings(
      theme: ThemePreference.values.asNameMap()[_prefs.getString(_kTheme)] ?? ThemePreference.system,
      languageCode: AppSettings.supportedLanguages.contains(language) ? language : null,
      speed: _prefs.getDouble(_kSpeed) ?? 1.0,
      repeat: LessonRepeat.values.asNameMap()[_prefs.getString(_kRepeat)] ?? LessonRepeat.off,
      stepByStep: _prefs.getBool(_kStepByStep) ?? false,
      reminderOn: _prefs.getBool(_kReminderOn) ?? false,
      reminderMinutes: _prefs.getInt(_kReminderAt) ?? AppSettings.defaultReminder,
      reminderDays: days.isEmpty ? AppSettings.everyDay : days,
      listView: LessonListView.values.asNameMap()[_prefs.getString(_kListView)] ?? LessonListView.kutub,
    );
  }

  @override
  Future<void> save(AppSettings s) async {
    await _prefs.setString(_kTheme, s.theme.name);
    s.languageCode == null ? await _prefs.remove(_kLanguage) : await _prefs.setString(_kLanguage, s.languageCode!);
    await _prefs.setDouble(_kSpeed, s.speed);
    await _prefs.setString(_kRepeat, s.repeat.name);
    await _prefs.setBool(_kStepByStep, s.stepByStep);
    await _prefs.setBool(_kReminderOn, s.reminderOn);
    await _prefs.setInt(_kReminderAt, s.reminderMinutes);
    await _prefs.setStringList(_kReminderDays, [for (final d in s.reminderDays) '$d']);
    await _prefs.setString(_kListView, s.listView.name);
  }
}
