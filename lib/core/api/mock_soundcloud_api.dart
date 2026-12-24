import '../../shared/mock/mock_data.dart';
import '../../shared/models/artist.dart';
import '../../shared/models/feed_post.dart';
import '../../shared/models/track.dart';
import 'soundcloud_api.dart';

/// One page of [plays]; the link to the next one is just its position.
PlaysPage mockPlaysPage(
  List<TimedPlay> plays, {
  int limit = 50,
  String? nextHref,
}) {
  final from = int.parse(nextHref ?? '0');
  final to = from + limit;
  return (
    plays: plays.skip(from).take(limit).toList(),
    nextHref: to < plays.length ? '$to' : null,
  );
}

/// Реализация на моках (текущий этап). Лёгкая задержка имитирует сеть,
/// чтобы UI сразу проектировался под async/loading-состояния.
class MockSoundcloudApi implements SoundcloudApi {
  const MockSoundcloudApi();

  Future<T> _delayed<T>(T value) =>
      Future.delayed(const Duration(milliseconds: 120), () => value);

  @override
  Future<HomeData> home() => _delayed((
    stream: Mock.stream,
    shelves: const [
      (title: 'More of what you like', items: Mock.moreYouLike),
      (title: 'Recently played', items: Mock.recentlyPlayed),
      (title: 'Mixed for you', items: Mock.mixedForYou),
      (title: 'Albums for you', items: Mock.albums),
      (title: 'Discover with stations', items: Mock.stations),
      (title: 'Liked by', items: Mock.likedBy),
      (title: 'Made for you', items: Mock.madeForYou),
      (title: 'New crew, suggested for you', items: Mock.newCrew),
    ],
    // The mock account is signed out on the rail, so the chart is filled.
    trending: Mock.tracks,
  ));

  @override
  Future<LibraryData> library() => _delayed((
    recentlyPlayed: Mock.recentlyPlayed,
    likes: Mock.likes,
    playlists: Mock.playlists,
    likedPlaylists: Mock.madeForYou,
    albums: Mock.albums,
    following: Mock.newCrew,
    history: Mock.listeningHistory,
  ));

  @override
  Future<List<FeedPost>> feed() => _delayed(Mock.feed);

  @override
  Future<List<Track>> relatedTracks(String id) => _delayed(Mock.related(id));

  @override
  Future<TrackDetail> trackDetail(String id) {
    final t = Mock.trackById(id);
    return _delayed((
      track: t,
      comments: Mock.commentsFor(t),
      related: Mock.related(id),
      inPlaylists: Mock.playlists,
    ));
  }

  @override
  Future<ArtistProfile> artistProfile(String handle) {
    final h = handle.hashCode.abs();
    return _delayed((
      artist: Artist(
        id: handle,
        handle: handle,
        followers: 1200 + h % 80000,
        trackCount: 12 + h % 120,
        verified: true,
      ),
      tracks: Mock.tracks,
      albums: Mock.albums,
      playlists: Mock.playlists,
      popular: Mock.tracks.take(5).toList(),
      similar: Mock.artistsToFollow,
      links: const [(title: 'website', url: 'https://example.com')],
    ));
  }

  @override
  Future<Artist> artistByHandle(String handle) async =>
      (await artistProfile(handle)).artist;

  @override
  Future<List<Track>> artistTracks(String artistId) async =>
      (await artistProfile(artistId)).popular;

  @override
  Future<RailData> rail() => _delayed((
    me: null,
    likes: Mock.tracks.take(6).toList(),
    history: Mock.listeningHistory,
  ));

  @override
  Future<SearchResults> search(String query) {
    final q = query.toLowerCase();
    bool match(String s) => s.toLowerCase().contains(q);
    return _delayed((
      tracks: Mock.tracks
          .where((t) => match(t.title) || match(t.artist))
          .toList(),
      artists: Mock.artistsToFollow.where((a) => match(a.name)).toList(),
      playlists: Mock.playlists.where((p) => match(p.title)).toList(),
      albums: Mock.albums.where((p) => match(p.title)).toList(),
    ));
  }

  @override
  Future<PlaylistDetail> playlist(String id) {
    final p = Mock.playlists.firstWhere(
      (c) => c.id == id,
      orElse: () => Mock.playlists.first,
    );
    return _delayed((playlist: p, tracks: Mock.tracks));
  }

  /// Мок-плейлист уже полный.
  @override
  Future<List<Track>> allPlaylistTracks(String id) async => Mock.tracks;

  /// Мок-треки не проигрываемы — реального аудио нет.
  @override
  Future<String?> resolveStreamUrl(String transcodingUrl) async => null;

  @override
  Future<String?> resolveUrl(String url) async => null;

  @override
  Future<List<double>?> fetchWaveform(String url) async => null;

  /// В мок-режиме любой непустой токен «валиден» (paste-fallback в тестах).
  @override
  Future<bool> verifyToken(String token) async => token.isNotEmpty;

  @override
  Future<LikeOutcome> setLiked(String trackId, bool liked) async =>
      LikeOutcome.ok;

  @override
  Future<List<Track>> streamTracks({int limit = 40}) async =>
      Mock.listeningHistory.take(limit).toList();

  @override
  Future<List<String>> trackLikers(String trackId, {int limit = 50}) async =>
      const [];

  @override
  Future<List<({String trackId, DateTime? likedAt})>> userTrackLikes(
    String userId, {
    int limit = 200,
  }) async => const [];

  @override
  Future<List<Track>> tracksByIds(List<String> ids) async => [
    for (final track in Mock.listeningHistory)
      if (ids.contains(track.id)) track,
  ];

  @override
  Future<List<Track>> historyPage({int limit = 50}) async =>
      Mock.listeningHistory.take(limit).toList();

  @override
  Future<List<Track>> allTracksByIds(List<String> ids) => tracksByIds(ids);

  /// What [library] lists, so that a test overriding it gets the same here.
  @override
  Future<PlaysPage> recentPlaysPage({int limit = 50, String? nextHref}) async =>
      mockPlaysPage(
        [
          for (final track in (await library()).history)
            (track: track, playedAt: null),
        ],
        limit: limit,
        nextHref: nextHref,
      );

  /// Для карты «когда слушаю» мок повторяет те же треки по правдоподобному
  /// расписанию. Даты фиксированы, чтобы скриншоты и тесты не зависели от «сейчас».
  @override
  Future<PlaysPage> historyPageWithTime({
    int limit = 50,
    String? nextHref,
  }) async {
    final tracks = Mock.listeningHistory;
    final times = _mockPlayTimes();
    return mockPlaysPage(
      [
        for (final (i, time) in times.indexed)
          (track: tracks[i % tracks.length], playedAt: time),
      ],
      limit: limit,
      nextHref: nextHref,
    );
  }

  /// Неделя с понедельника 2026-12-14: утро и вечер в будни, ночь в выходные.
  static List<DateTime> _mockPlayTimes() {
    const sessions = <(int, int, int)>[
      (0, 9, 3),
      (0, 19, 4),
      (0, 21, 6),
      (1, 8, 2),
      (1, 21, 9),
      (1, 22, 7),
      (2, 13, 2),
      (2, 20, 5),
      (3, 9, 4),
      (3, 21, 8),
      (3, 23, 3),
      (4, 18, 4),
      (4, 22, 10),
      (4, 23, 12),
      (5, 0, 8),
      (5, 1, 5),
      (5, 14, 3),
      (5, 16, 4),
      (5, 23, 7),
      (6, 1, 3),
      (6, 12, 2),
      (6, 17, 6),
      (6, 20, 3),
    ];
    return [
      for (final (day, hour, plays) in sessions)
        for (var minute = 0; minute < plays; minute++)
          DateTime(2026, 12, 14 + day, hour, minute * 4),
    ];
  }

  @override
  Future<({List<Track> tracks, String? nextHref})> likesPage({
    String? nextHref,
    int limit = 50,
  }) async {
    // Имитируем курсор как simple "p:<n>" — на странице 0/1 отдаём mock.
    final page = nextHref == null ? 0 : int.tryParse(nextHref) ?? 0;
    final tracks = Mock.listeningHistory
        .skip(page * limit)
        .take(limit)
        .toList();
    final next = tracks.length < limit ? null : '${page + 1}';
    return (tracks: tracks, nextHref: next);
  }

  @override
  Future<Set<String>> repostedTrackIds() async => const {};

  @override
  Future<LikeOutcome> setReposted(String trackId, bool reposted) async =>
      LikeOutcome.ok;

  @override
  Future<({List<String> ids, String? nextHref})> followingsPage({
    String? nextHref,
    int limit = 200,
  }) async => (ids: <String>[], nextHref: null);

  @override
  Future<LikeOutcome> setFollowing(String userId, bool following) async =>
      LikeOutcome.ok;

  @override
  Future<({List<Track> tracks, String? nextHref})> userRepostsPage(
    String userId, {
    String? nextHref,
    int limit = 20,
  }) async => (tracks: <Track>[], nextHref: null);
}
