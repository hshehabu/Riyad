import '../../../../core/config/app_config.dart';
import '../../../lessons/domain/entities/lesson.dart';
import '../entities/playback.dart';

/// What the player needs to play a lesson from [uri], and the lock screen to say so.
class BuildAudioTrack {
  const BuildAudioTrack();

  AudioTrack call(Lesson lesson, Uri uri, {required String title, required String teacher}) => AudioTrack(
    id: '${lesson.id}',
    uri: uri,
    title: title,
    subtitle: teacher,
    picture: ContentConfig.nowPlayingAsset,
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
