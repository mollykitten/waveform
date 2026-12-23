import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show AudioPlayer, ProcessingState;
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/models/track.dart';

import '../support/stub_liked_tracks.dart';

class _Api extends MockSoundcloudApi {
  /// Tracks whose address is asked for but not given yet.
  final resolving = <String, Completer<void>>{};

  @override
  Future<String?> resolveStreamUrl(String transcodingUrl) async {
    await resolving[transcodingUrl]?.future;
    return transcodingUrl;
  }
}

class _Player implements AudioPlayer {
  _Player(this.loading);

  final Map<String, Completer<void>> loading;
  final positions = StreamController<Duration>.broadcast();
  final seeks = <Duration>[];
  String? url;
  bool isPlaying = false;

  @override
  Stream<Duration> get positionStream => positions.stream;
  @override
  Stream<Duration> get bufferedPositionStream => const Stream.empty();
  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  Stream<ProcessingState> get processingStateStream => const Stream.empty();

  Future<Duration?> _setUrl(String next) async {
    await loading[next]?.future;
    url = next;
    return const Duration(seconds: 100);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    switch (invocation.memberName) {
      case #setUrl:
        return _setUrl(invocation.positionalArguments.first as String);
      case #play:
        isPlaying = true;
        return Completer<void>().future;
      case #pause || #stop:
        isPlaying = false;
        return Future<void>.value();
      case #seek:
        seeks.add(invocation.positionalArguments.first as Duration);
        return Future<void>.value();
      case #setVolume || #dispose:
        return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

Track _track(String id) => Track(
  id: id,
  title: id,
  artist: 'artist',
  durationMs: 100000,
  likes: 0,
  reposts: 0,
  plays: 0,
  waveform: const [],
  streamCandidates: [id],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Api api;
  late Map<String, Completer<void>> loading;
  late List<_Player> players;
  late ProviderContainer container;
  late PlayerController controller;

  setUp(() {
    api = _Api();
    loading = {};
    players = [];
    final engine = JustAudioEngine(
      TalkerFlutter.init(),
      createPlayer: () {
        final player = _Player(loading);
        players.add(player);
        return player;
      },
    );
    container = ProviderContainer(
      overrides: [
        audioEngineProvider.overrideWithValue(engine),
        likedTracksProvider.overrideWith(StubLikedTracks.new),
        soundcloudApiProvider.overrideWithValue(api),
      ],
    );
    controller = container.read(playerControllerProvider.notifier);
    addTearDown(() {
      container.dispose();
      engine.dispose();
    });
  });

  PlayerState state() => container.read(playerControllerProvider);
  Future<void> longerThanTheMute() =>
      Future<void>.delayed(const Duration(milliseconds: 750));
  const at = Duration(seconds: 40);

  test('a source that loads for long still plays', () async {
    controller.play(_track('old'));
    await pumpEventQueue();
    expect(players.first.isPlaying, isTrue);

    loading['new'] = Completer();
    controller.play(_track('new'));
    await longerThanTheMute();
    loading['new']!.complete();
    await pumpEventQueue();
    expect(players.first.url, 'new');
    expect(players.first.isPlaying, isTrue);
    expect(state().isPlaying, isTrue);
  });

  test('the old track falls silent while the address is awaited', () async {
    controller.play(_track('old'));
    await pumpEventQueue();
    api.resolving['new'] = Completer();
    controller.play(_track('new'));
    await longerThanTheMute();
    expect(players.first.isPlaying, isFalse);
    api.resolving['new']!.complete();
    await pumpEventQueue();
    expect(players.first.isPlaying, isTrue);
  });

  test('a start position is reached once the source is there', () async {
    controller.play(_track('old'));
    await pumpEventQueue();
    loading['new'] = Completer();
    controller.play(_track('new'), start: at);
    await pumpEventQueue();
    expect(state().position, at);
    expect(players.first.seeks, isNot(contains(at)));

    // The old source still counts.
    players.first.positions.add(const Duration(seconds: 7));
    await pumpEventQueue();
    expect(state().position, at);

    loading['new']!.complete();
    await pumpEventQueue();
    expect(players.first.seeks.last, at);
    players.first.positions.add(at + const Duration(seconds: 1));
    await pumpEventQueue();
    expect(state().position, at + const Duration(seconds: 1));
  });

  test('a start past the end is held at the end', () {
    controller.play(_track('new'), start: const Duration(seconds: 500));
    expect(state().position, const Duration(seconds: 100));
  });

  test('a seek while loading waits for the source too', () async {
    loading['new'] = Completer();
    controller.play(_track('new'), start: at);
    await pumpEventQueue();
    controller.seekFraction(0.6);
    controller.seekBy(const Duration(seconds: 5));
    await pumpEventQueue();
    expect(players.first.seeks, isEmpty);
    loading['new']!.complete();
    await pumpEventQueue();
    expect(players.first.seeks.last, const Duration(seconds: 65));
  });

  test('the position asked of one track is not taken to the next', () async {
    loading['new'] = Completer();
    controller.play(_track('new'), start: at);
    await pumpEventQueue();
    controller.play(_track('other'));
    loading['new']!.complete();
    await pumpEventQueue();
    expect(state().position, Duration.zero);
    expect(players.first.seeks, isNot(contains(at)));
  });
}
