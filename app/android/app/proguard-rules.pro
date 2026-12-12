# R8 keep rules for the release build.

# audio_service (used by just_audio_background). Without this, R8 breaks the media
# session: audio plays, but there is no notification or lock-screen controls and the
# service never goes to the foreground, so Android may stop playback in the background.
-keep class com.ryanheise.audioservice.** { *; }
