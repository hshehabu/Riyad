import 'dart:io' show HttpDate;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/storage/preferences_provider.dart';
import '../player/presentation/player_providers.dart';
import 'app_store.dart';
import 'update_notice.dart';

enum UpdateStage { none, offered, downloading, ready }

@immutable
class UpdateState {
  const UpdateState({this.stage = UpdateStage.none, this.required = false, this.daysLeft});

  final UpdateStage stage;

  /// This version is no longer allowed: nothing else until it is updated.
  final bool required;

  /// Until the update is no longer a choice.
  final int? daysLeft;

  UpdateState at(UpdateStage stage) => UpdateState(stage: stage, required: required, daysLeft: daysLeft);

  /// The user has said yes: nothing may change it from outside.
  bool get begun => stage == UpdateStage.downloading || stage == UpdateStage.ready;
}

final appStoreProvider = Provider((ref) => const AppStore());

final updateDioProvider = Provider(
  (ref) => Dio(BaseOptions(connectTimeout: const Duration(seconds: 15), receiveTimeout: const Duration(seconds: 15))),
);

final updatesProvider = NotifierProvider<Updates, UpdateState>(Updates.new);

/// Is there a new version, and is it a choice? Google Play is asked, and a small file on the website, which also
/// reaches those who got the app another way.
///
/// Nobody is ever locked out without internet: only an answer that came just now can force an update, never a
/// remembered one. And nobody is sent to Play for a version that Play does not have for that phone yet.
class Updates extends Notifier<UpdateState> {
  static const _fileKey = 'updates.file.v1', _checkedKey = 'updates.checked.v1', _laterKey = 'updates.later.v1';
  static const _every = Duration(hours: 12);

  /// "Not now" is an answer for this long.
  static const _later = Duration(days: 3);

  SharedPreferencesWithCache get _prefs => ref.read(preferencesProvider);

  AppStore get _store => ref.read(appStoreProvider);

  DateTime? _done;
  bool _busy = false;
  PlayAnswer? _play;

  @override
  UpdateState build() => const UpdateState();

  /// At the start of the app, and when it is opened again after a while.
  Future<void> check() async {
    final now = DateTime.now();
    if (_busy || state.begun) return;
    if (_done != null && now.difference(_done!).abs() < _every) return;
    _busy = true;
    try {
      final app = await _store.installed();
      if (app == null) return;
      _play ??= await _store.ask(app);
      if (!ref.mounted) return;
      final remembered = UpdateNotice.parse(_prefs.getString(_fileKey) ?? '', UpdateConfig.key);
      _show(app, remembered, now);
      if (state.begun) return;

      final last = _prefs.getInt(_checkedKey) ?? 0;
      final recent = (now.millisecondsSinceEpoch - last).abs() < _every.inMilliseconds;
      // A version that has to go asks every time.
      if (recent && !(remembered?.retires(AppInfo.version) ?? false)) {
        _done = now;
        return;
      }
      final (text, time) = await _fetch();
      if (!ref.mounted || text == null) return;
      final notice = UpdateNotice.parse(text, UpdateConfig.key);
      if (notice == null) return;
      await _prefs.setString(_fileKey, text);
      await _prefs.setInt(_checkedKey, now.millisecondsSinceEpoch);
      if (!ref.mounted) return;
      _done = now;
      if (state.begun) return; // the user tapped the button meanwhile
      _show(app, notice, time ?? now, fresh: true);
    } finally {
      _busy = false;
      if (_done != null) _play = null; // asked again next time
    }
  }

  /// The file and the website's own time: the clock of a phone may be wrong.
  Future<(String?, DateTime?)> _fetch() async {
    try {
      final answer = await ref
          .read(updateDioProvider)
          .get<String>(UpdateConfig.file, options: Options(responseType: ResponseType.plain));
      DateTime? time;
      try {
        time = HttpDate.parse(answer.headers.value('date') ?? '');
      } on Exception {
        // Then the phone's.
      }
      return (answer.data, time);
    } on Exception {
      return (null, null); // next time
    }
  }

  void _show(InstalledApp app, UpdateNotice? notice, DateTime now, {bool fresh = false}) {
    final play = _play;
    if (play != null && play.downloaded) {
      state = const UpdateState(stage: UpdateStage.ready);
      return;
    }
    // From Play, only Play knows whether the new version has reached this phone.
    final there = (play?.newer ?? false) || !app.fromPlay;
    final news = notice != null && notice.isNewerThan(AppInfo.version) ? notice : null;
    if (!there || (news == null && !(play?.newer ?? false))) {
      state = const UpdateState();
      return;
    }
    final required = fresh && news != null && news.requires(AppInfo.version, now);
    // In the middle of a lesson nothing is closed: next time.
    if (required && !ref.read(audioPlayerRepositoryProvider).playing) {
      state = const UpdateState(stage: UpdateStage.offered, required: true);
      return;
    }
    final daysLeft = news?.daysLeft(AppInfo.version, now);
    final later = _prefs.getInt(_laterKey) ?? 0;
    final quiet = daysLeft == null && !required && DateTime.now().millisecondsSinceEpoch < later;
    state = quiet ? const UpdateState() : UpdateState(stage: UpdateStage.offered, daysLeft: daysLeft);
  }

  /// The button: inside the app where Google Play allows it on this phone, else on the app's page in the Play Store.
  Future<void> update() async {
    switch (state.stage) {
      case UpdateStage.offered:
        final app = await _store.installed();
        if (app == null || !ref.mounted) return;
        // Asked again: after a refusal Play wants to be.
        final play = await _store.ask(app);
        if (!ref.mounted) return;
        if (play == null || !play.inside) return _store.openPage();
        state = state.at(UpdateStage.downloading);
        final ready = await _store.download();
        if (ref.mounted) state = state.at(ready ? UpdateStage.ready : UpdateStage.offered);
      case UpdateStage.ready:
        if (!await _store.restart() && ref.mounted) state = state.at(UpdateStage.offered);
      case UpdateStage.none || UpdateStage.downloading:
        break;
    }
  }

  void later() {
    state = const UpdateState();
    _prefs.setInt(_laterKey, DateTime.now().add(_later).millisecondsSinceEpoch).ignore();
  }
}
