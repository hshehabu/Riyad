import '../../../lessons/domain/entities/lesson.dart';
import '../entities/playback.dart';

/// What the player and the lock screen need to play a lesson from [uri].
class BuildAudioTrack {
  const BuildAudioTrack();

  AudioTrack call(Lesson lesson, Uri uri) =>
      AudioTrack(id: '${lesson.id}', uri: uri, title: 'رياض الصالحين · ${lesson.number}', duration: lesson.duration);
}

/// Clamps a seek target into the lesson.
class SeekTarget {
  const SeekTarget();

  Duration call(Duration from, Duration delta, Duration total) {
    final to = from + delta;
    if (to < Duration.zero) return Duration.zero;
    if (total > Duration.zero && to > total) return total;
    return to;
  }
}
