import '../../../lessons/domain/entities/lesson.dart';
import '../entities/playback.dart';

/// Plays the downloaded file when there is one, otherwise streams from the host.
class BuildAudioTrack {
  const BuildAudioTrack({required this.remoteUris});

  /// Every address of a lesson, in the order to try them.
  final List<Uri> Function(String file) remoteUris;

  AudioTrack call(Lesson lesson, {String? localPath}) => AudioTrack(
    id: '${lesson.number}',
    uris: localPath != null ? [Uri.file(localPath)] : remoteUris(lesson.audioFile),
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
