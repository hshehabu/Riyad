import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/listening_progress.dart';
import '../domain/repositories/progress_repository.dart';

/// Stored as plain strings so any preferences inspector can read them:
///   progress.positions.v1 = "12:345,13:60"   (lesson:seconds)
///   progress.completed.v1 = ["12","13"]
///   progress.last.v1      = 13
class ProgressRepositoryImpl implements ProgressRepository {
  const ProgressRepositoryImpl(this._prefs);

  final SharedPreferencesWithCache _prefs;
  static const _kPositions = 'progress.positions.v1';
  static const _kCompleted = 'progress.completed.v1';
  static const _kLast = 'progress.last.v1';

  @override
  ListeningProgress load() {
    final positions = <int, Duration>{};
    for (final pair in (_prefs.getString(_kPositions) ?? '').split(',')) {
      final kv = pair.split(':');
      final lesson = kv.length == 2 ? int.tryParse(kv[0]) : null;
      final seconds = kv.length == 2 ? int.tryParse(kv[1]) : null;
      if (lesson != null && seconds != null) positions[lesson] = Duration(seconds: seconds);
    }
    return ListeningProgress(
      positions: positions,
      completed: {...?_prefs.getStringList(_kCompleted)?.map(int.tryParse).whereType<int>()},
      lastLesson: _prefs.getInt(_kLast),
    );
  }

  @override
  Future<void> save(ListeningProgress p) async {
    await _prefs.setString(
      _kPositions,
      [for (final e in p.positions.entries) '${e.key}:${e.value.inSeconds}'].join(','),
    );
    await _prefs.setStringList(_kCompleted, [for (final n in p.completed) '$n']);
    if (p.lastLesson != null) await _prefs.setInt(_kLast, p.lastLesson!);
  }
}
