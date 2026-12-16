import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/preferences_provider.dart';
import '../../lessons/domain/entities/lesson.dart';
import '../domain/entities/bulk_downloads.dart';
import 'downloads_providers.dart';

final bulkDownloadsProvider = NotifierProvider<BulkDownloadsController, BulkDownloads>(BulkDownloadsController.new);

/// Downloads whole books and babs quietly: one lesson at a time, so listening stays
/// smooth. A lost connection pauses it, and after the app was closed it waits as
/// paused; it never starts by itself, so it cannot use mobile data unasked.
class BulkDownloadsController extends Notifier<BulkDownloads> {
  static const _key = 'downloads.bulk.v1';
  final _lessons = <int, Lesson>{};
  bool _working = false;

  @override
  BulkDownloads build() {
    final saved = ref.read(preferencesProvider).getStringList(_key) ?? const [];
    return BulkDownloads(paused: saved.map(int.tryParse).nonNulls.toSet());
  }

  void _update({required Set<int> active, required Set<int> paused}) {
    state = BulkDownloads(active: active, paused: paused);
    ref.read(preferencesProvider).setStringList(_key, [for (final n in active.union(paused)) '$n']).ignore();
  }

  /// Start, or continue after a pause.
  void start(List<Lesson> lessons) {
    final downloads = ref.read(downloadsProvider.notifier);
    final wanted = {
      for (final l in lessons)
        if (downloads.localPath(l.number) == null) l.number: l,
    };
    _lessons.addAll(wanted);
    final numbers = wanted.keys.toSet();
    _update(active: state.active.union(numbers), paused: state.paused.difference(numbers));
    _work();
  }

  /// Continue only what was paused among [lessons].
  void resume(List<Lesson> lessons) => start([
    for (final l in lessons)
      if (state.paused.contains(l.number)) l,
  ]);

  void pause(List<Lesson> lessons) {
    final numbers = {for (final l in lessons) l.number}.intersection(state.active);
    _update(active: state.active.difference(numbers), paused: state.paused.union(numbers));
    numbers.forEach(ref.read(downloadsProvider.notifier).pause);
  }

  /// Forget what is unfinished among [lessons]; downloaded lessons stay.
  void cancel(List<Lesson> lessons) {
    final numbers = {for (final l in lessons) l.number};
    final tracked = state.active.union(state.paused);
    _update(active: state.active.difference(numbers), paused: state.paused.difference(numbers));
    final downloads = ref.read(downloadsProvider.notifier);
    for (final l in lessons) {
      if (tracked.contains(l.number)) downloads.cancel(l);
    }
  }

  Future<void> _work() async {
    if (_working) return;
    _working = true;
    final downloads = ref.read(downloadsProvider.notifier);
    try {
      await ref.read(downloadsProvider.future);
      while (state.active.isNotEmpty) {
        final n = state.active.first;
        await downloads.download(_lessons[n]!);
        if (downloads.localPath(n) != null) {
          _update(active: state.active.difference({n}), paused: state.paused.difference({n}));
        }
      }
    } catch (_) {
      // No connection or no space: wait as paused, without a message.
      _update(active: const {}, paused: state.active.union(state.paused));
    } finally {
      _working = false;
    }
  }
}
