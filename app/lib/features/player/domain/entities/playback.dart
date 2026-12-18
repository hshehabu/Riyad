import 'package:flutter/foundation.dart';

import '../../../lessons/domain/entities/lesson.dart';

enum PlaybackPhase { idle, loading, ready, completed }

@immutable
class PlaybackState {
  const PlaybackState({this.playing = false, this.phase = PlaybackPhase.idle});

  final bool playing;
  final PlaybackPhase phase;

  bool get busy => phase == PlaybackPhase.loading;
}

/// What the player holds right now.
@immutable
class NowPlaying {
  const NowPlaying({this.lesson, this.failed = false, this.starts = false});

  final Lesson? lesson;

  /// Could not load: offline and not downloaded, host unreachable, ...
  final bool failed;

  /// It starts by itself once it is loaded. A tap on the button or a pause from the
  /// headphones meanwhile changes that.
  final bool starts;
}

/// Everything the audio engine needs to load a lesson (and show it on the lock screen).
@immutable
class AudioTrack {
  const AudioTrack({
    required this.id,
    required this.uri,
    required this.title,
    this.subtitle,
    this.picture,
    required this.duration,
  });

  final String id;

  /// The downloaded file, or the address inside the phone that saves while it plays.
  final Uri uri;
  final String title;
  final String? subtitle;

  /// Asset shown behind the notification.
  final String? picture;
  final Duration duration;
}

class AudioLoadFailed implements Exception {
  const AudioLoadFailed(this.cause);
  final Object cause;
}
