import '../entities/listening_progress.dart';

abstract interface class ProgressRepository {
  ListeningProgress load();

  Future<void> save(ListeningProgress progress);
}
