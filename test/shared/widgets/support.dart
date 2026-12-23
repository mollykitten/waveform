import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import '../../support/stub_liked_tracks.dart';

Track sample(
  String id, {
  String? title,
  String artist = 'Ines Okafor',
  int minutes = 3,
  String? waveformUrl,
  bool goPlus = false,
}) => Track(
  id: id,
  title: title ?? 'Track $id',
  artist: artist,
  durationMs: minutes * 60000 + 27000,
  likes: 5,
  reposts: 1,
  plays: 129000,
  waveform: Track.generateWaveform(id.hashCode),
  waveformUrl: waveformUrl,
  goPlus: goPlus,
  permalinkUrl: 'https://soundcloud.com/a/$id',
);

/// A player that only remembers what it was asked.
class PlayerSpy extends PlayerController {
  PlayerSpy([this.initial = const PlayerState()]);

  final PlayerState initial;
  final calls = <String>[];
  List<Track>? queue;

  @override
  PlayerState build() => initial;

  @override
  void play(
    Track track, {
    List<Track>? queue,
    Duration start = Duration.zero,
  }) {
    calls.add('play ${track.id}');
    this.queue = queue;
    state = state.copyWith(
      track: track,
      isPlaying: true,
      position: Duration.zero,
    );
  }

  @override
  void toggle() {
    calls.add('toggle');
    state = state.copyWith(isPlaying: !state.isPlaying);
  }

  @override
  void playNext(Track track) => calls.add('next ${track.id}');

  @override
  void seekFraction(double fraction) =>
      calls.add('seek ${fraction.toStringAsFixed(2)}');

  void tick(Duration position) => state = state.copyWith(position: position);
}

class ApiStub extends MockSoundcloudApi {
  final asked = <String>[];
  List<Track> set = [sample('s1'), sample('s2')];

  /// Answers instead of [set], for a load that takes its time.
  Future<List<Track>>? pending;

  @override
  Future<List<Track>> allPlaylistTracks(String id) async {
    asked.add('playlist $id');
    return await pending ?? set;
  }

  @override
  Future<List<Track>> tracksByIds(List<String> ids) async {
    asked.add('tracks ${ids.join(',')}');
    return [for (final id in ids) sample(id)];
  }
}

class Stage {
  Stage(this.player, this.api, this.router);
  final PlayerSpy player;
  final ApiStub api;
  final GoRouter router;

  String get place =>
      router.routerDelegate.currentConfiguration.last.matchedLocation;
}

/// Pumps [child] on a page with the routes that rows and tiles lead to.
Future<Stage> pumpStage(
  WidgetTester tester,
  Widget child, {
  PlayerState player = const PlayerState(),
  Set<String> liked = const {},
  Size size = const Size(1200, 800),
  bool reduced = false,
  Brightness brightness = Brightness.dark,
  Widget Function(String id)? trackPage,
}) async {
  WaveInput.keyboard = false;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final spy = PlayerSpy(player);
  final api = ApiStub();
  Widget page(String text) => Scaffold(body: Text(text));
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: child),
      ),
      GoRoute(
        path: '/track/:id',
        builder: (_, state) =>
            trackPage?.call(state.pathParameters['id']!) ?? page('track page'),
      ),
      GoRoute(path: '/artist/:id', builder: (_, _) => page('artist page')),
      GoRoute(path: '/playlist/:id', builder: (_, _) => page('playlist page')),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        playerControllerProvider.overrideWith(() => spy),
        likedTracksProvider.overrideWith(() => StubLikedTracks(liked)),
        soundcloudApiProvider.overrideWithValue(api),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: app!,
        ),
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  return Stage(spy, api, router);
}
