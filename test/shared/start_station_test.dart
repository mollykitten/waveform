import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/recommendations/listening_event.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/start_station.dart';

import '../recommendations/support.dart' show realTrack;
import '../support/fake_audio_engine.dart';
import '../support/stub_liked_tracks.dart';

const _failed = "Couldn't start the station";

class _Api extends MockSoundcloudApi {
  final asked = <String>[];
  Completer<List<Track>> answer = Completer();

  @override
  Future<List<Track>> allPlaylistTracks(String id) {
    asked.add(id);
    return answer.future;
  }

  @override
  Future<String?> resolveStreamUrl(String transcodingUrl) async =>
      transcodingUrl;
}

class _Harness {
  _Harness(this.tester);

  final WidgetTester tester;
  final api = _Api();
  late final ProviderContainer container;
  final navigator = GlobalKey<NavigatorState>();
  late Future<void> Function([String? id]) start;

  Future<void> pump() async {
    container = ProviderContainer(
      overrides: [
        audioEngineProvider.overrideWithValue(FakeAudioEngine()),
        likedTracksProvider.overrideWith(StubLikedTracks.new),
        soundcloudApiProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: navigator,
          home: Consumer(
            builder: (context, ref, _) {
              start = ([id]) =>
                  startStation(context, ref, id ?? trackStationId('9'));
              return const Scaffold();
            },
          ),
        ),
      ),
    );
    player.play(realTrack('now'));
    await tester.pump();
  }

  PlayerController get player =>
      container.read(playerControllerProvider.notifier);
  int get version => container.read(playerControllerProvider).sessionVersion;
  String? get current => container.read(playerControllerProvider).track?.id;

  Future<void> answer(List<Track> tracks) async {
    api.answer.complete(tracks);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Lets toast timers finish so the test can end.
  Future<void> drain() => tester.pump(const Duration(seconds: 10));
}

void main() {
  final station = [realTrack('s1'), realTrack('s2'), realTrack('s3')];

  test('station ids', () {
    expect(
      trackStationId('12'),
      'soundcloud:system-playlists:track-stations:12',
    );
    expect(
      artistStationId('34'),
      'soundcloud:system-playlists:artist-stations:34',
    );
  });

  testWidgets('plays the first track with the station as queue', (t) async {
    final h = _Harness(t);
    await h.pump();

    unawaited(h.start());
    await h.answer(station);

    expect(h.api.asked, [trackStationId('9')]);
    expect(h.current, 's1');
    expect(h.player.upcomingTracks.map((e) => e.id), ['s2', 's3']);
    await h.drain();
  });

  testWidgets('an empty station keeps the track and says so', (t) async {
    final h = _Harness(t);
    await h.pump();

    unawaited(h.start());
    await h.answer(const []);

    expect(h.current, 'now');
    expect(find.text(_failed), findsOneWidget);
    await h.drain();
  });

  testWidgets('a failed request keeps the track and can be retried', (t) async {
    final h = _Harness(t);
    await h.pump();

    unawaited(h.start());
    h.api.answer.completeError(StateError('offline'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    expect(h.current, 'now');
    expect(find.text(_failed), findsOneWidget);

    h.api.answer = Completer();
    unawaited(h.start());
    await h.answer(station);
    expect(h.current, 's1');
    await h.drain();
  });

  testWidgets('a failure is reported after the caller is gone', (t) async {
    final h = _Harness(t);
    await h.pump();

    unawaited(h.start());
    h.navigator.currentState!.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await t.pumpAndSettle();
    await h.answer(const []);

    expect(find.text(_failed), findsOneWidget);
    await h.drain();
  });

  testWidgets('restarting the same track does not cancel', (t) async {
    final h = _Harness(t);
    await h.pump();
    h.player.seekBy(const Duration(seconds: 10));
    await t.pump();
    final before = h.version;

    unawaited(h.start());
    h.player.previous();
    await t.pump();
    expect(h.version, greaterThan(before));
    await h.answer(station);

    expect(h.current, 's1');
    await h.drain();
  });

  testWidgets('a second call while loading does nothing', (t) async {
    final h = _Harness(t);
    await h.pump();

    unawaited(h.start());
    unawaited(h.start());
    await h.answer(station);

    expect(h.api.asked, hasLength(1));
    await h.drain();
  });

  testWidgets('a track picked while loading is not replaced', (t) async {
    final h = _Harness(t);
    await h.pump();

    unawaited(h.start());
    h.player.play(realTrack('picked'));
    await h.answer(station);

    expect(h.current, 'picked');
    await h.drain();
  });

  testWidgets('a track that just ends while loading does not cancel', (
    t,
  ) async {
    final h = _Harness(t);
    await h.pump();
    h.player.addToQueue(realTrack('after'));

    unawaited(h.start());
    h.player.next(reason: ListeningTransitionCause.naturalCompletion);
    await t.pump();
    expect(h.current, 'after');
    await h.answer(station);

    expect(h.current, 's1');
    await h.drain();
  });

  testWidgets('another choice takes the place of one that loads', (t) async {
    final h = _Harness(t);
    await h.pump();
    final slow = h.api.answer;

    var firstDone = false;
    unawaited(h.start().then((_) => firstDone = true));
    h.api.answer = Completer();
    unawaited(h.start(trackStationId('10')));
    await t.pump();
    expect(firstDone, isTrue, reason: 'its spinner must stop');
    await h.answer(station);
    expect(h.current, 's1');

    slow.complete([realTrack('late')]);
    await t.pump();
    expect(h.current, 's1');
    await h.drain();
  });
}
