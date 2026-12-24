import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:waveform_app/core/recommendations/listening_event.dart';
import 'package:waveform_app/core/recommendations/listening_providers.dart';
import 'package:waveform_app/core/recommendations/listening_store.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/reposted_tracks.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/recommendations/wave_controller.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/models/feed_post.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import '../../shared/widgets/support.dart' show PlayerSpy;
import '../../support/stub_liked_tracks.dart';

String handleOf(String name) =>
    'handle-${name.toLowerCase().replaceAll(' ', '-')}';

Track song(
  String title,
  String artist, {
  String? id,
  int seconds = 227,
  int likes = 2914,
  String genre = 'ambient',
  bool goPlus = false,
}) => Track(
  id: id ?? title.toLowerCase().replaceAll(RegExp(r'\W+', unicode: true), '-'),
  title: title,
  artist: artist,
  artistPermalink: handleOf(artist),
  durationMs: seconds * 1000,
  likes: likes,
  reposts: 203,
  plays: 129000,
  genre: genre,
  goPlus: goPlus,
  waveform: Track.generateWaveform(title.hashCode),
  permalinkUrl: 'https://soundcloud.com/a/b',
);

/// The music of the mockups.
final songs = [
  song('Ледоход', 'Соня Верт', id: 's0', seconds: 252),
  song('Soft Machines, Hard Floors', 'Palmares Kid', id: 's1', seconds: 398),
  song('Halogen', 'Ines Okafor', id: 's2'),
  song('Третий этаж (demo)', 'муха', id: 's3', seconds: 161),
  song('Rinse Set, 14 March', 'Halla b2b Orr', id: 's4', seconds: 3500),
  song(
    '(FREE DL) DJ SLON x MC Ветка - ночной автобус [VIP mix]',
    'slon.wav',
    id: 's5',
    seconds: 311,
  ),
  song('Не звони', 'тёплый ток', id: 's6', seconds: 196),
  song('Overpass', 'Low Relief', id: 's7', seconds: 425),
  song('Проспект', 'Дом 19', id: 's8', seconds: 229),
  song('Kite', 'Jun Arai', id: 's9', seconds: 178, goPlus: true),
  song('Dub for a Broken Lift', 'Basement Tariq', id: 's10', seconds: 349),
  song('Sixteen Windows', 'Marta Quill', id: 's11', seconds: 284),
];

Collection card(Track track) => Collection(
  id: track.id,
  title: track.title,
  subtitle: track.artist,
  kind: CollectionKind.playlist,
  target: CollectionTarget.track,
);

FeedPost entry(
  Track track, {
  String? by,
  String when = '2 hours ago',
  int comments = 48,
}) => FeedPost(
  id: '${track.id}-${by ?? 'own'}',
  actor: by ?? track.artist,
  actorPermalink: handleOf(by ?? track.artist),
  action: by == null ? FeedAction.posted : FeedAction.reposted,
  timeAgo: when,
  track: track,
  tag: 'music',
  comments: comments,
);

final posts = [
  entry(songs[0]),
  entry(songs[1], by: 'Jun Arai', when: '4 hours ago', comments: 19),
  entry(songs[5], when: '9 hours ago', comments: 7),
  entry(songs[3], when: 'yesterday'),
  entry(songs[8], by: 'Соня Верт', when: '2 days ago'),
  entry(songs[9], when: '2 days ago'),
  entry(songs[11], when: '3 days ago'),
];

List<Collection> _shelf(String prefix, List<String> titles) => [
  for (final (i, title) in titles.indexed)
    Collection(
      id: '$prefix$i',
      title: title,
      subtitle: 'SoundCloud',
      kind: CollectionKind.playlist,
    ),
];

const _names = [
  'Соня Верт',
  'Marta Quill',
  'Jun Arai',
  'Дом 19',
  'Low Relief',
  'Ines Okafor',
  'Лида Ор',
  'Halla b2b Orr',
];

class HomeApi extends MockSoundcloudApi {
  HomeApi({
    this.failing = false,
    this.empty = false,
    this.gate,
    this.outcome = LikeOutcome.ok,
    this.entries,
  });

  bool failing;
  bool failingPlays = false;
  final bool empty;
  Completer<void>? gate;
  LikeOutcome outcome;
  final List<FeedPost>? entries;
  final asked = <String>[];

  Future<T> _answer<T>(String what, T value) async {
    asked.add(what);
    if (gate case final gate?) await gate.future;
    if (failing) throw StateError('offline');
    return value;
  }

  @override
  Future<HomeData> home() => _answer('home', (
    stream: empty ? <Track>[] : [...songs.take(8), songs.first],
    shelves: empty
        ? <Shelf>[]
        : [
            (
              title: 'More of what you like',
              items: _shelf('m', [
                'Ночные поезда',
                'For the long drive',
                'Drums only',
                'Неделя без слов',
                'Concrete hours',
                'Late buses',
                'Слишком длинное название подборки для одной строки',
                'Winter shift',
                'Last shelf item',
              ]),
            ),
            (title: 'Empty shelf', items: <Collection>[]),
          ],
    trending: empty ? <Track>[] : songs,
  ));

  @override
  Future<LibraryData> library() => _answer('library', (
    recentlyPlayed: empty
        ? <Collection>[]
        : [
            for (final i in [0, 1, 0, 2, 3, 1, 4, 5, 6, 7]) card(songs[i]),
          ],
    likes: <Collection>[],
    playlists: <Collection>[],
    likedPlaylists: <Collection>[],
    albums: <Collection>[],
    following: empty
        ? <Collection>[]
        : [
            for (final name in _names)
              Collection(
                id: name,
                title: name,
                subtitle: 'following',
                kind: CollectionKind.station,
                target: CollectionTarget.artist,
                handle: 'handle-$name',
              ),
          ],
    history: _played,
  ));

  List<Track> get _played =>
      empty ? <Track>[] : [songs[0], songs[1], songs[0], ...songs];

  @override
  Future<PlaysPage> recentPlaysPage({int limit = 50, String? nextHref}) async {
    await gate?.future;
    if (failing || failingPlays) throw StateError('offline');
    return mockPlaysPage(
      [for (final track in _played) (track: track, playedAt: null)],
      limit: limit,
      nextHref: nextHref,
    );
  }

  @override
  Future<List<FeedPost>> feed() =>
      _answer('feed', empty ? <FeedPost>[] : entries ?? posts);

  @override
  Future<LikeOutcome> setLiked(String trackId, bool like) async {
    asked.add('like $trackId $like');
    return outcome;
  }

  @override
  Future<LikeOutcome> setReposted(String trackId, bool repost) async {
    asked.add('repost $trackId $repost');
    return outcome;
  }
}

class _NoStore extends ListeningStore {
  @override
  Future<List<ListeningEvent>> read(String identity) async => const [];
}

class _NoReposts extends RepostedTracksController {
  @override
  Set<String> build() => const {};
}

/// A wave that owns [owned] and only counts how often it was started.
class WaveSpy extends WaveController {
  WaveSpy({this.owned});

  final String? owned;
  int starts = 0;
  Completer<void>? gate;

  @override
  WaveState build() => WaveState(active: owned != null);

  @override
  bool ownsTrack(String trackId) => trackId == owned;

  @override
  Future<void> start() async {
    starts++;
    await gate?.future;
  }
}

class HomeStage {
  HomeStage(this.container, this.player, this.api, this.router);

  final ProviderContainer container;
  final PlayerSpy player;
  final HomeApi api;
  final GoRouter router;

  /// The page on top, with its query.
  String get place {
    final match = router.routerDelegate.currentConfiguration.last;
    final query = router.routerDelegate.currentConfiguration.uri.query;
    return query.isEmpty ? match.matchedLocation : '/library?$query';
  }
}

/// Pumps [page] with the routes it leads to and lets it load.
Future<HomeStage> pumpHome(
  WidgetTester tester,
  Widget page, {
  HomeApi? api,
  bool signedIn = true,
  Size size = const Size(1184, 1800),
  PlayerState player = const PlayerState(),
  double textScale = 1,
  WaveSpy? wave,
  HomeApi? signedOutApi,
}) async {
  WaveInput.keyboard = false;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final spy = PlayerSpy(player);
  final source = api ?? HomeApi();
  final container = ProviderContainer(
    overrides: [
      // Like the real one, it is another api for another account.
      soundcloudApiProvider.overrideWith((ref) {
        final signedIn = ref.watch(
          authControllerProvider.select((auth) => auth.isAuthenticated),
        );
        return signedIn ? source : signedOutApi ?? source;
      }),
      playerControllerProvider.overrideWith(() => spy),
      likedTracksProvider.overrideWith(StubLikedTracks.new),
      listeningStoreProvider.overrideWithValue(_NoStore()),
      listeningPartitionProvider.overrideWith((ref) async => '1'),
      repostedTracksProvider.overrideWith(_NoReposts.new),
      if (wave != null) waveControllerProvider.overrideWith(() => wave),
    ],
  );
  addTearDown(container.dispose);
  if (signedIn) {
    container.read(authControllerProvider.notifier).signIn('2-test-token');
  }
  Widget place(String name) => Scaffold(body: Text('$name page'));
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: page),
      ),
      for (final name in ['feed', 'library', 'recommendations'])
        GoRoute(path: '/$name', builder: (_, _) => place(name)),
      for (final name in ['track', 'artist', 'playlist'])
        GoRoute(path: '/$name/:id', builder: (_, _) => place(name)),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        routerConfig: router,
      ),
    ),
  );
  await settle(tester);
  return HomeStage(container, spy, source, router);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}
