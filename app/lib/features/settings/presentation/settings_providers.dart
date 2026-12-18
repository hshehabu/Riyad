import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/preferences_provider.dart';
import '../data/settings_repository_impl.dart';
import '../domain/entities/app_settings.dart';
import '../domain/repositories/settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepositoryImpl(ref.watch(preferencesProvider)),
);

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(settingsRepositoryProvider).load();

  void setTheme(ThemePreference theme) => _update(state.copyWith(theme: theme));

  void setLanguage(String? code) => _update(state.copyWith(languageCode: () => code));

  void setSpeed(double speed) => _update(state.copyWith(speed: speed));

  /// Off, all, one, and off again.
  void nextRepeat() =>
      _update(state.copyWith(repeat: LessonRepeat.values[(state.repeat.index + 1) % LessonRepeat.values.length]));

  void setListView(LessonListView view) => _update(state.copyWith(listView: view));

  void setStepByStep(bool on) => _update(state.copyWith(stepByStep: on));

  void setReminder({bool? on, int? minutes, Set<int>? days}) =>
      _update(state.copyWith(reminderOn: on, reminderMinutes: minutes, reminderDays: days));

  void _update(AppSettings next) {
    state = next;
    ref.read(settingsRepositoryProvider).save(next).ignore();
  }
}
