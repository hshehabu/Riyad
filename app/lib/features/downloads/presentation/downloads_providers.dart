import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../lessons/domain/entities/lesson.dart';
import '../../lessons/presentation/providers/lessons_providers.dart';
import '../../../core/config/audio_hosts.dart';
import '../../../core/storage/preferences_provider.dart';
import '../data/downloads_repository_impl.dart';
import '../data/storage_places.dart';
import '../domain/entities/download_status.dart';
import '../domain/repositories/downloads_repository.dart';

/// The places to keep downloads, and the one chosen (null: the phone itself).
final storagePlacesProvider = FutureProvider<List<StoragePlace>>((ref) => const StoragePlaces()());
final storageChoiceProvider = NotifierProvider<StorageChoice, String?>(StorageChoice.new);

class StorageChoice extends Notifier<String?> {
  static const _key = 'downloads.place.v1';

  @override
  String? build() => ref.watch(preferencesProvider).getString(_key);

  /// For new downloads; those already here stay where they are and go on working.
  void choose(StoragePlace place) {
    state = place.path;
    ref.read(preferencesProvider).setString(_key, place.path).ignore();
  }
}

final downloadsRepositoryProvider = Provider<DownloadsRepository>(
  (ref) => DownloadsRepositoryImpl(
    urisFor: ref.watch(audioHostsProvider).urisFor,
    homes: () => const StoragePlaces().homes(ref.read(storageChoiceProvider)),
    lessons: () => ref.read(lessonsProvider.future),
  ),
);

/// lesson id -> status; lessons missing from the map are not downloaded.
final downloadsProvider = AsyncNotifierProvider<DownloadsController, Map<int, DownloadStatus>>(DownloadsController.new);

class DownloadsController extends AsyncNotifier<Map<int, DownloadStatus>> {
  final _running = <int, DownloadTask>{};
  final _finished = <int, Future<void>>{};
  final _discarded = <DownloadTask>{};

  /// The lessons whose download the student stopped (the cross on the ring). It stays stopped however often
  /// they are paused and played: only the download button brings the rest. Until then the player gets a small
  /// piece whenever it has little left (see [feed]).
  final _stopped = <int>{};

  /// Deleted, or paused with a whole book: not saved again by itself, only when play is pressed anew.
  final _declined = <int>{};

  /// Deleted lessons of which the player may still load a little, when one was deleted while it played.
  /// That is not shown, or the deletion would look half done, and goes once another lesson plays.
  final _deleted = <int>{};

  DownloadsRepository get _repo => ref.read(downloadsRepositoryProvider);

  @override
  Future<Map<int, DownloadStatus>> build() async {
    final changes = ref.watch(downloadsRepositoryProvider).changes.listen(_onChange);
    ref.onDispose(changes.cancel);
    final files = await ref.watch(downloadsRepositoryProvider).downloaded();
    final partials = await _repo.partials();
    return {
      if (partials.isNotEmpty)
        for (final l in await ref.read(lessonsProvider.future))
          if (partials[l.id] case final bytes?) l.id: NotDownloaded((bytes / l.sizeBytes).clamp(0, 1).toDouble()),
      for (final e in files.entries) e.key: Downloaded(e.value),
    };
  }

  Map<int, DownloadStatus> get _map => state.value ?? const {};

  void _set(int lesson, DownloadStatus status) => state = AsyncData({..._map, lesson: status});

  /// The player also keeps the little it reads ahead, with no download running: the ring
  /// must show that too, and a lesson completed that way is a downloaded one.
  void _onChange(({int lesson, double progress, String? path}) c) {
    if (state.value == null || _running.containsKey(c.lesson)) return;
    if (c.path == null && _deleted.contains(c.lesson)) return;
    if (c.path != null) _stopped.remove(c.lesson);
    _set(c.lesson, c.path == null ? NotDownloaded(c.progress) : Downloaded(c.path!));
  }

  DownloadStatus statusOf(int lesson) => _map[lesson] ?? const NotDownloaded();

  /// Local path when the lesson is fully downloaded.
  String? localPath(int lesson) => switch (_map[lesson]) {
    Downloaded(:final path) => path,
    _ => null,
  };

  /// Completes when the lesson is downloaded, paused or cancelled; throws on network
  /// errors so the UI can tell the student. Joins a download that is already running.
  Future<void> download(Lesson lesson) {
    final n = lesson.id;
    _declined.remove(n);
    _stopped.remove(n);
    if (localPath(n) != null) return Future.value();
    if (_running.containsKey(n)) return _finished[n]!;
    return _finished[n] = _download(lesson);
  }

  /// [lesson] plays: it is saved whole, as in Telegram, so hearing it again costs no data.
  /// Once started the download goes on to the end, whether the audio is paused, moved or
  /// closed, or another lesson plays; only the cross on its ring stops it. Quiet: without a
  /// connection it keeps what it got and goes on with the next call. [started]: play was
  /// pressed now.
  void saveWhileListening(Lesson lesson, {bool started = false}) {
    if (_deleted.any((id) => id != lesson.id)) _clearDeleted(lesson).ignore();
    if (started) _declined.remove(lesson.id);
    final saves = localPath(lesson.id) == null && !_declined.contains(lesson.id) && !_stopped.contains(lesson.id);
    _repo.playing(saves ? lesson : null);
    if (!saves || _running.containsKey(lesson.id)) return;
    (_finished[lesson.id] = _download(lesson, quiet: true)).ignore();
  }

  /// The player has little left to play of [lesson]. It matters only when its download was stopped.
  void feed(Lesson lesson) => _repo.feed(lesson);

  /// The audio was paused or closed. The player reads no further ahead; a download goes on.
  void listeningPaused() => _repo.playing(null);

  Future<void> _download(Lesson lesson, {bool quiet = false}) async {
    final n = lesson.id;
    _deleted.remove(n);
    if (!quiet) _set(n, Downloading(_progress(n))); // quiet: the ring appears with the first bytes
    late final DownloadTask task;
    // Only the task still registered may change the status: progress that arrives
    // after a cancel must not bring the progress ring back.
    bool current() => identical(_running[n], task);
    task = _repo.download(lesson, onProgress: (p) => current() ? _set(n, Downloading(p)) : null);
    _running[n] = task;
    try {
      final path = await task.done;
      if (_discarded.contains(task)) {
        await _repo.delete(path); // finished just as it was cancelled
      } else {
        _set(n, Downloaded(path));
      }
    } on DownloadCancelled {
      // pause() or cancel() already set the status
    } catch (_) {
      if (!current()) return;
      _set(n, NotDownloaded(_progress(n)));
      rethrow;
    } finally {
      if (current()) _running.remove(n);
      _discarded.remove(task);
    }
  }

  double _progress(int lesson) => switch (_map[lesson]) {
    Downloading(:final progress) => progress,
    NotDownloaded(:final partial) => partial,
    _ => 0,
  };

  /// The cross on the ring: it stops, and stays so until [download] continues from here.
  void stop(int lesson) {
    _stopped.add(lesson);
    _stop(lesson);
  }

  /// Stop for now; the next download continues from here.
  void pause(int lesson) {
    _declined.add(lesson);
    _stop(lesson);
  }

  void _stop(int lesson) {
    final task = _running.remove(lesson);
    if (task == null) return;
    task.cancel(keepPartial: true);
    _set(lesson, NotDownloaded(_progress(lesson)));
  }

  /// Stop and discard a download at once, even one that is stuck waiting for the network.
  void cancel(Lesson lesson) {
    final n = lesson.id;
    if (localPath(n) != null) return;
    _declined.add(n);
    final task = _running.remove(n);
    if (task != null) {
      _discarded.add(task);
      task.cancel();
    } else {
      _repo.discardPartial(lesson).ignore();
    }
    if (_map.containsKey(n)) _set(n, const NotDownloaded());
  }

  Future<void> delete(int lesson) async {
    final path = localPath(lesson);
    _declined.add(lesson); // deleted while it plays: not at once again
    _deleted.add(lesson);
    if (path != null) await _repo.delete(path);
    _set(lesson, const NotDownloaded());
  }

  Future<void> _clearDeleted(Lesson playing) async {
    for (final l in await ref.read(lessonsProvider.future)) {
      if (l.id != playing.id && _deleted.contains(l.id)) await _repo.discardPartial(l);
    }
    final left = await _repo.partials(); // the player may not have let go of it yet: then the next time
    _deleted.removeWhere((id) => id != playing.id && !left.containsKey(id));
  }

  int get totalBytes => _repo.sizeOf(_map.values.whereType<Downloaded>().map((d) => d.path));
}
