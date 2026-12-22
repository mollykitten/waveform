import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/core/audio/media_controls.dart';
import 'package:waveform_app/core/audio/waveform_audio_handler.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/models/track.dart';

Track _track(String id, {String? cover}) => Track(
  id: id,
  title: 'T$id',
  artist: 'A',
  durationMs: 100000,
  likes: 0,
  reposts: 0,
  plays: 0,
  waveform: const <double>[],
  coverUrl: cover,
);

/// Records the commands the OS controls send to the player.
class _FakePlayer extends PlayerController {
  _FakePlayer(this.initial);

  final PlayerState initial;
  final calls = <String>[];

  @override
  PlayerState build() => initial;

  @override
  void toggle() => calls.add('toggle');

  @override
  void next({Object? reason}) => calls.add('next');

  @override
  void previous() => calls.add('previous');

  @override
  void seekFraction(double fraction) => calls.add('seek $fraction');
}

(WaveformAudioHandler, _FakePlayer) _wired(PlayerState state) {
  final player = _FakePlayer(state);
  final container = ProviderContainer(
    overrides: [playerControllerProvider.overrideWith(() => player)],
  );
  addTearDown(container.dispose);
  final handler = WaveformAudioHandler()..container = container;
  return (handler, player);
}

void main() {
  group('state mapping', () {
    test('publishes track, cover, duration and position', () {
      final handler = WaveformAudioHandler();

      handler.sync(
        PlayerState(
          track: _track('1', cover: 'https://example.com/a.jpg'),
          isPlaying: true,
          position: const Duration(seconds: 7),
        ),
      );

      final item = handler.mediaItem.value!;
      expect(item.title, 'T1');
      expect(item.artist, 'A');
      expect(item.duration, const Duration(seconds: 100));
      expect(item.artUri, Uri.parse('https://example.com/a.jpg'));
      final state = handler.playbackState.value;
      expect(state.playing, isTrue);
      expect(state.updatePosition, const Duration(seconds: 7));
    });

    test('a track without a cover has no art uri', () {
      final handler = WaveformAudioHandler();

      handler.sync(PlayerState(track: _track('1', cover: '')));

      expect(handler.mediaItem.value!.artUri, isNull);
    });

    test('position ticks do not re-send an unchanged item', () async {
      final handler = WaveformAudioHandler(dedupeMediaItem: true);
      final ids = <String>[];
      handler.mediaItem.listen((i) {
        if (i != null) ids.add(i.id);
      });

      for (var s = 0; s < 3; s++) {
        handler.sync(
          PlayerState(
            track: _track('1'),
            position: Duration(seconds: s),
          ),
        );
      }
      handler.sync(PlayerState(track: _track('2')));
      await pumpEventQueue();

      expect(ids, ['1', '2']);
    });
  });

  group('commands', () {
    test('play and pause only toggle when the state differs', () async {
      final (paused, player) = _wired(PlayerState(track: _track('1')));

      await paused.pause();
      await paused.play();

      expect(player.calls, ['toggle']);
    });

    test('next, previous and seek reach the player', () async {
      final (handler, player) = _wired(PlayerState(track: _track('1')));

      await handler.skipToNext();
      await handler.skipToPrevious();
      await handler.seek(const Duration(seconds: 25));

      expect(player.calls, ['next', 'previous', 'seek 0.25']);
    });
  });

  group('initMediaControls', () {
    test('returns a usable handler when the backend fails', () async {
      final talker = Talker(settings: TalkerSettings(useConsoleLogs: false));

      final handler = await initMediaControls(
        talker,
        connect: (_) async => throw StateError('no session bus'),
      );

      handler.sync(PlayerState(track: _track('1')));
      expect(handler.mediaItem.value!.id, '1');
      expect(talker.history, isNotEmpty);
    });

    test('does not wait forever for a hung backend', () async {
      final talker = Talker(settings: TalkerSettings(useConsoleLogs: false));

      await initMediaControls(
        talker,
        connect: (_) => Completer<void>().future,
        timeout: const Duration(milliseconds: 10),
      );

      expect(talker.history, isNotEmpty);
    });
  });
}
