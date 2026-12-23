import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/features/artist/artist_screen.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/track/track_screen.dart';
import 'package:waveform_app/shared/models/artist.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/models/comment.dart';
import 'package:waveform_app/shared/models/track.dart';

import 'fake_audio_engine.dart';

class FakeAuth extends AuthController {
  FakeAuth(this._auth);
  final SoundcloudAuth _auth;

  @override
  SoundcloudAuth build() => _auth;
}

/// An API whose track and artist pages the test decides about. Writes are only
/// written down.
class PageApi extends MockSoundcloudApi {
  Future<TrackDetail> Function(String id)? onTrack;
  Future<ArtistProfile> Function(String handle)? onArtist;
  LikeOutcome outcome = LikeOutcome.ok;
  List<Track> reposts = [];
  List<Track> station = [];
  final writes = <String>[];
  final stations = <String>[];

  @override
  Future<TrackDetail> trackDetail(String id) => onTrack!(id);

  /// How often the whole profile was asked for.
  int profiles = 0;

  @override
  Future<ArtistProfile> artistProfile(String handle) {
    profiles++;
    return onArtist!(handle);
  }

  @override
  Future<Artist> artistByHandle(String handle) async =>
      (await onArtist!(handle)).artist;

  @override
  Future<List<Track>> artistTracks(String artistId) async =>
      (await onArtist!(artistId)).popular;

  @override
  Future<({List<Track> tracks, String? nextHref})> userRepostsPage(
    String userId, {
    String? nextHref,
    int limit = 20,
  }) async => (tracks: reposts, nextHref: null);

  @override
  Future<String?> resolveStreamUrl(String transcodingUrl) async =>
      transcodingUrl;

  @override
  Future<List<Track>> allPlaylistTracks(String id) async {
    stations.add(id);
    return station;
  }

  @override
  Future<LikeOutcome> setLiked(String trackId, bool liked) async {
    writes.add('like $trackId $liked');
    return outcome;
  }

  @override
  Future<LikeOutcome> setReposted(String trackId, bool reposted) async {
    writes.add('repost $trackId $reposted');
    return outcome;
  }

  @override
  Future<LikeOutcome> setFollowing(String userId, bool following) async {
    writes.add('follow $userId $following');
    return outcome;
  }

  @override
  Future<({List<String> ids, String? nextHref})> followingsPage({
    String? nextHref,
    int limit = 200,
  }) async => (ids: <String>[], nextHref: null);
}

TrackDetail detailOf(
  Track track, {
  List<Comment> comments = const [],
  List<Track> related = const [],
  List<Collection> inPlaylists = const [],
}) => (
  track: track,
  comments: comments,
  related: related,
  inPlaylists: inPlaylists,
);

ArtistProfile profileOf(
  Artist artist, {
  List<Track> tracks = const [],
  List<Track> popular = const [],
  List<Collection> albums = const [],
  List<Collection> playlists = const [],
  List<Artist> similar = const [],
  List<ArtistLink> links = const [],
}) => (
  artist: artist,
  tracks: tracks,
  popular: popular,
  albums: albums,
  playlists: playlists,
  similar: similar,
  links: links,
);

class PageHarness {
  PageHarness(this.container, this.engine, this.router, this.copied);

  final ProviderContainer container;
  final FakeAudioEngine engine;
  final GoRouter router;
  final List<String> copied;

  PlayerState get player => container.read(playerControllerProvider);
  PlayerController get controls =>
      container.read(playerControllerProvider.notifier);
  String get path => router.state.uri.path;
}

/// Opens [route] with the real track and artist screens, without the shell.
Future<PageHarness> openPage(
  WidgetTester tester,
  PageApi api,
  String route, {
  Size size = const Size(1440, 1600),
  bool signedIn = true,
  String? userId,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  final engine = FakeAudioEngine();
  final container = ProviderContainer(
    overrides: [
      soundcloudApiProvider.overrideWithValue(api),
      audioEngineProvider.overrideWithValue(engine),
      talkerProvider.overrideWithValue(
        Talker(settings: TalkerSettings(useConsoleLogs: false)),
      ),
      authControllerProvider.overrideWith(
        () => FakeAuth(
          SoundcloudAuth(
            clientId: 'cid',
            userToken: signedIn ? 'tok' : null,
            userId: userId,
          ),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(engine.dispose);
  final router = GoRouter(
    initialLocation: route,
    routes: [
      GoRoute(
        path: '/track/:id',
        builder: (_, s) =>
            Scaffold(body: TrackScreen(trackId: s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/artist/:handle',
        builder: (_, s) =>
            Scaffold(body: ArtistScreen(handle: s.pathParameters['handle']!)),
      ),
      GoRoute(
        path: '/playlist/:id',
        builder: (_, s) => Text('playlist ${s.pathParameters['id']}'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await settle(tester);
  return PageHarness(container, engine, router, copied);
}

/// Lets answers arrive and motion end. Not `pumpAndSettle`: a spinner never
/// does.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Unmounts the page and lets the timers of toasts run out.
Future<void> closePage(WidgetTester tester) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  );
  await tester.pumpWidget(const SizedBox.shrink());
  // The clipboard watcher polls for as long as the container lives.
  container.dispose();
  await tester.pump(const Duration(seconds: 10));
}
