import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/recommendations/listening_event.dart';
import 'package:waveform_app/core/recommendations/listening_providers.dart';
import 'package:waveform_app/core/recommendations/listening_store.dart';
import 'package:waveform_app/features/library/library_screen.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/view_mode.dart';

import '../shared/widgets/support.dart' as support;
import '../support/stub_liked_tracks.dart';

Track like(int i, {String? title, String artist = 'Ines Okafor'}) => Track(
  id: 't$i',
  title: title ?? 'Track $i',
  artist: artist,
  durationMs: 180000,
  likes: 0,
  reposts: 0,
  plays: 129000,
  waveform: const [0.5],
  genre: i.isEven ? 'Techno' : 'Ambient',
  likedAt: DateTime.now().subtract(Duration(days: i)),
);

class PlayerSpy extends support.PlayerSpy {
  PlayerSpy([super.initial]);

  bool shuffled = false;

  @override
  void setShuffle(bool on) => shuffled = on;

  /// As when the user starts [track] from somewhere else.
  void pick(Track track) => state = state.copyWith(
    track: track,
    transitionCause: ListeningTransitionCause.directSelection,
    sessionVersion: state.sessionVersion + 1,
  );
}

/// Serves [likes] in pages, newest first, and counts what is asked.
class LibraryApi extends MockSoundcloudApi {
  LibraryApi(this.likes);

  List<Track> likes;
  int pages = 0;

  /// Pages from this number on fail.
  int? failFrom;
  Object error = StateError('offline');

  /// Holds every page back until completed.
  Completer<void>? gate;

  LibraryData? data;
  Object? libraryError;
  int libraryCalls = 0;
  final played = <String>[];

  @override
  Future<({List<Track> tracks, String? nextHref})> likesPage({
    String? nextHref,
    int limit = 50,
  }) async {
    pages++;
    await gate?.future;
    final start = nextHref == null ? 0 : int.parse(nextHref);
    final failed = failFrom;
    if (failed != null && start ~/ limit >= failed) throw error;
    final end = (start + limit).clamp(0, likes.length);
    return (
      tracks: likes.sublist(start, end),
      nextHref: end < likes.length ? '$end' : null,
    );
  }

  @override
  Future<LibraryData> library() async {
    libraryCalls++;
    await gate?.future;
    if (libraryError case final error?) throw Exception('$error');
    return data ?? await super.library();
  }

  @override
  Future<List<Track>> allPlaylistTracks(String id) async {
    played.add(id);
    return [like(1)];
  }
}

LibraryData libraryOf({
  List<Collection> playlists = const [],
  List<Collection> likedPlaylists = const [],
  List<Collection> albums = const [],
  List<Collection> following = const [],
  List<Track> history = const [],
}) => (
  recentlyPlayed: const [],
  likes: const [],
  playlists: playlists,
  likedPlaylists: likedPlaylists,
  albums: albums,
  following: following,
  history: history,
);

class StageAuth extends AuthController {
  StageAuth(this.signedIn);
  final bool signedIn;

  @override
  SoundcloudAuth build() =>
      SoundcloudAuth(clientId: 'cid', userToken: signedIn ? 'tok' : null);

  void signInAs(String? token) =>
      state = SoundcloudAuth(clientId: 'cid', userToken: token);
}

class SyncedLikes extends StubLikedTracks {
  int recent = 0;
  int full = 0;

  @override
  Future<void> syncRecent() async => recent++;

  @override
  Future<void> reload() async => full++;
}

class _View extends ViewModeController {
  _View(this.mode);
  final ViewMode mode;

  @override
  ViewMode build() => mode;
}

class _NoStore extends ListeningStore {
  @override
  Future<List<ListeningEvent>> read(String identity) async => const [];
}

class LibraryStage {
  LibraryStage(this.player, this.liked, this.router, this.auth);
  final StageAuth auth;
  final PlayerSpy player;
  final SyncedLikes liked;
  final GoRouter router;

  /// Null signs out; 'other' is served by the `otherApi` of the stage.
  void signInAs(String? account) => auth.signInAs(account);

  String get address =>
      router.routerDelegate.currentConfiguration.last.matchedLocation;
  String get uri => router.routeInformationProvider.value.uri.toString();
}

Future<LibraryStage> pumpLibrary(
  WidgetTester tester,
  LibraryApi api, {
  String tab = 'likes',
  Size size = const Size(1184, 900),
  ViewMode mode = ViewMode.list,
  bool signedIn = true,
  PlayerState player = const PlayerState(),
  Brightness brightness = Brightness.dark,
  LibraryApi? otherApi,
  bool retries = false,
}) async {
  WaveInput.keyboard = false;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final spy = PlayerSpy(player);
  final liked = SyncedLikes();
  final auth = StageAuth(signedIn);
  Widget page(String text) => Scaffold(body: Text(text));
  final router = GoRouter(
    initialLocation: '/library?tab=$tab',
    routes: [
      GoRoute(path: '/', builder: (_, _) => page('home page')),
      GoRoute(
        path: '/library',
        builder: (_, state) => Scaffold(
          body: LibraryScreen(initialTab: state.uri.queryParameters['tab']),
        ),
      ),
      GoRoute(path: '/track/:id', builder: (_, _) => page('track page')),
      GoRoute(path: '/artist/:id', builder: (_, _) => page('artist page')),
      GoRoute(path: '/playlist/:id', builder: (_, _) => page('playlist page')),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      // Riverpod's own retries, as in the app, only where a test asks.
      retry: retries ? null : (_, _) => null,
      overrides: [
        soundcloudApiProvider.overrideWith((ref) {
          final account = ref.watch(
            authControllerProvider.select((auth) => auth.accountKey),
          );
          return account == 'other' ? otherApi ?? api : api;
        }),
        authControllerProvider.overrideWith(() => auth),
        // No files and no lookup of the account under fake time.
        listeningStoreProvider.overrideWithValue(_NoStore()),
        listeningPartitionProvider.overrideWith((ref) async => '1'),
        likedTracksProvider.overrideWith(() => liked),
        playerControllerProvider.overrideWith(() => spy),
        viewModeProvider.overrideWith(() => _View(mode)),
      ],
      child: MaterialApp.router(
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        routerConfig: router,
      ),
    ),
  );
  if (api.gate == null) await settleLibrary(tester);
  return LibraryStage(spy, liked, router, auth);
}

/// Lets the pages in and the fades end, without waiting for spinners.
Future<void> settleLibrary(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

List<Track> _copies(
  Iterable<Track> tracks, {
  String? genre,
  bool dated = true,
}) => [
  for (final track in tracks)
    Track(
      id: track.id,
      title: track.title,
      artist: track.artist,
      durationMs: track.durationMs,
      likes: track.likes,
      reposts: track.reposts,
      plays: track.plays,
      waveform: track.waveform,
      genre: genre ?? track.genre,
      likedAt: dated ? track.likedAt : null,
    ),
];

List<Track> mockUndated(Iterable<Track> tracks) =>
    _copies(tracks, dated: false);

List<Track> withGenre(Track track, String genre) =>
    _copies([track], genre: genre);
