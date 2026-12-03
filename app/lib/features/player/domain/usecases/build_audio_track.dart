import '../../../lessons/domain/entities/lesson.dart';
import '../entities/playback.dart';

/// Plays the downloaded file when there is one, otherwise streams from the host.
class BuildAudioTrack {
  const BuildAudioTrack({required this.remoteUri});

  final Uri Function(String file) remoteUri;

  AudioTrack call(Lesson lesson, {String? localPath}) => AudioTrack(
    id: '${lesson.number}',
    uri: localPath != null ? Uri.file(localPath) : remoteUri(lesson.audioFile),
    title: 'رياض الصالحين · ${lesson.number}',
    duration: lesson.duration,
  );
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
