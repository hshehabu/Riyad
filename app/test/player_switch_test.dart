import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:riyad/features/player/data/just_audio_player_repository.dart';
import 'package:riyad/features/player/domain/entities/playback.dart';

/// An audio engine for which some hosts do not work.
class _Engine extends JustAudioPlatform {
  final broken = <String>{};
  final loads = <(String, Duration?)>[];
  late _EnginePlayer player;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async => player = _EnginePlayer(request.id, this);

  @override
  Future<DisposePlayerResponse> disposePlayer(DisposePlayerRequest request) async => DisposePlayerResponse();

  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(DisposeAllPlayersRequest request) async =>
      DisposeAllPlayersResponse();
}

class _EnginePlayer extends AudioPlayerPlatform {
  _EnginePlayer(super.id, this.engine);

  final _Engine engine;
  final events = StreamController<PlaybackEventMessage>.broadcast();
  bool playing = false;

  void send(ProcessingStateMessage state, Duration at, {int? error}) => events.add(
    PlaybackEventMessage(
      processingState: state,
      updateTime: DateTime.now(),
      updatePosition: at,
      bufferedPosition: at,
      duration: const Duration(minutes: 40),
      icyMetadata: null,
      currentIndex: 0,
      androidAudioSessionId: null,
      errorCode: error,
      errorMessage: error == null ? null : 'Source error',
    ),
  );

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => events.stream;

  @override
  Stream<PlayerDataMessage> get playerDataMessageStream => const Stream.empty();

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    final source = (request.audioSourceMessage as ConcatenatingAudioSourceMessage).children.single;
    final host = Uri.parse((source as ProgressiveAudioSourceMessage).uri).host;
    final at = request.initialPosition ?? Duration.zero;
    engine.loads.add((host, request.initialPosition));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (engine.broken.contains(host)) {
      send(ProcessingStateMessage.idle, Duration.zero, error: 0);
      throw PlatformException(code: '0', message: 'Source error');
    }
    send(ProcessingStateMessage.ready, at);
    return LoadResponse(duration: const Duration(minutes: 40));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    playing = true;
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async {
    playing = false;
    return PauseResponse();
  }

  @override
  Future<SeekResponse> seek(SeekRequest request) async {
    send(ProcessingStateMessage.ready, request.position ?? Duration.zero);
    return SeekResponse();
  }

  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async => DisposeResponse();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async => SetVolumeResponse();
  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async => SetSpeedResponse();
  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async => SetPitchResponse();
  @override
  Future<SetSkipSilenceResponse> setSkipSilence(SetSkipSilenceRequest request) async => SetSkipSilenceResponse();
  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async => SetLoopModeResponse();
  @override
  Future<SetShuffleModeResponse> setShuffleMode(SetShuffleModeRequest request) async => SetShuffleModeResponse();
  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(SetShuffleOrderRequest request) async => SetShuffleOrderResponse();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 250));

  final track = AudioTrack(
    id: '1',
    uri: Uri.parse('http://phone/1.mp4'),
    title: 'dars',
    duration: const Duration(minutes: 40),
  );

  late _Engine engine;
  late JustAudioPlayerRepository audio;
  setUp(() {
    JustAudioPlatform.instance = engine = _Engine();
    audio = JustAudioPlayerRepository();
  });
  tearDown(() => audio.dispose());

  test('a lesson that cannot be opened is reported once', () async {
    engine.broken.add('phone');
    await expectLater(audio.load(track), throwsA(isA<AudioLoadFailed>()));
    await settle();
    expect(engine.loads, hasLength(1));
  });

  test('after a lost connection, play goes on at the same place', () async {
    await audio.load(track);
    unawaited(audio.play());
    await settle();
    await audio.seek(const Duration(minutes: 20));
    await settle();
    final cutOffs = <int>[];
    audio.cutOffStream.listen((at) => cutOffs.add(at.inMinutes));
    engine.broken.add('phone');
    engine.player.send(ProcessingStateMessage.idle, Duration.zero, error: 0);
    await settle();
    expect(engine.loads, hasLength(1)); // it waits for the student
    expect(audio.playing, isFalse); // and does not look as if it plays
    expect(cutOffs, [20]);
    expect(audio.position.inMinutes, 20);

    unawaited(audio.play()); // still no connection
    await settle();
    expect(audio.playing, isFalse);

    engine.broken.clear();
    unawaited(audio.play());
    await settle();
    expect(engine.loads.last.$2!.inMinutes, 20);
    expect(audio.playing, isTrue);
  });
}
