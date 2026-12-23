import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import '../shared/widgets/support.dart' as support;
import 'stub_liked_tracks.dart';

/// Remembers what the page asked of the player.
class PagePlayer extends support.PlayerSpy {
  PagePlayer([super.initial]);

  bool shuffled = false;
  final added = <Track>[];

  @override
  void setShuffle(bool on) => shuffled = on;

  @override
  void addToQueue(Track track) => added.add(track);

  @override
  List<Track> get queueSnapshot => [...?queue, ...added];

  @override
  List<Track> get upcomingTracks => added;
}

class _Auth extends AuthController {
  _Auth(this.signedIn);
  final bool signedIn;

  @override
  SoundcloudAuth build() =>
      SoundcloudAuth(clientId: 'cid', userToken: signedIn ? 'tok' : null);
}

class PageStage {
  PageStage(this.player, this.router);
  final PagePlayer player;
  final GoRouter router;

  String get address =>
      router.routerDelegate.currentConfiguration.last.matchedLocation;
  String get uri => router.routeInformationProvider.value.uri.toString();
}

/// Pumps the page [build] gives for [location] among stand-ins of the others.
Future<PageStage> pumpPage(
  WidgetTester tester, {
  required String location,
  required String path,
  required Widget Function(GoRouterState state) build,
  required SoundcloudApi api,
  Size size = const Size(1440, 900),
  bool signedIn = true,
  List<Override> overrides = const [],
  bool settle = true,
}) async {
  WaveInput.keyboard = false;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final player = PagePlayer();
  Widget stub(String name) => Scaffold(body: Text('$name page'));
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: path,
        builder: (_, state) => Scaffold(body: build(state)),
      ),
      for (final (route, name) in [
        ('/', 'home'),
        ('/track/:id', 'track'),
        ('/artist/:id', 'artist'),
        ('/playlist/:id', 'playlist'),
      ])
        if (route != path) GoRoute(path: route, builder: (_, _) => stub(name)),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        soundcloudApiProvider.overrideWithValue(api),
        authControllerProvider.overrideWith(() => _Auth(signedIn)),
        likedTracksProvider.overrideWith(() => StubLikedTracks()),
        playerControllerProvider.overrideWith(() => player),
        ...overrides,
      ],
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  if (settle) await settlePage(tester);
  return PageStage(player, router);
}

/// Lets loads and fades end without waiting for spinners.
Future<void> settlePage(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
