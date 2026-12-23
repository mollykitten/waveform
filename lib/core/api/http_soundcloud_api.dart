import 'package:dio/dio.dart';
import 'package:talker_flutter/talker_flutter.dart';

import '../../shared/models/artist.dart';
import '../../shared/models/collection.dart';
import '../../shared/models/comment.dart';
import '../../shared/models/feed_post.dart';
import '../../shared/models/track.dart';
import 'client_id_resolver.dart';
import 'dto/comment_dto.dart';
import 'dto/json.dart';
import 'dto/page_dto.dart';
import 'dto/playlist_dto.dart';
import 'dto/track_dto.dart';
import 'dto/user_dto.dart';
import 'mappers.dart';
import 'oauth_token.dart';
import 'session_refresher.dart';
import 'soundcloud_api.dart';
import 'soundcloud_auth.dart';
import 'token_verifier.dart';
import 'webview_executor.dart';

/// Живой клиент api-v2 (порт логики yt-dlp). Анонимно — по client_id;
/// персональные ручки (личный stream/likes) — с userToken (OAuth Bearer).
///
/// Курируемые секции (recentlyPlayed/likedBy/...) анонимно недоступны как
/// персонализированные — аппроксимируем чартами/поиском (TODO:auth).
class HttpSoundcloudApi implements SoundcloudApi {
  HttpSoundcloudApi(
    this._dio,
    this._ids, {
    this.auth,
    this.executor,
    SoundcloudAuth Function()? authReader,
    Future<Recovery> Function(String usedToken)? recover,
    void Function(String token, String userId)? onUserId,
    required Talker talker,
  }) : _authReader = authReader,
       _recover = recover,
       _onUserId = onUserId,
       _log = talker;

  final Dio _dio;
  final ClientIdResolver _ids;
  final SoundcloudAuth? auth;
  final WebviewApiExecutor? executor;
  final Talker _log;
  final SoundcloudAuth Function()? _authReader;
  final Future<Recovery> Function(String usedToken)? _recover;
  final void Function(String token, String userId)? _onUserId;

  /// The token rotates under a living instance, so it is read per request.
  SoundcloudAuth? get _session => _authReader?.call() ?? auth;
  String? get _token => _authed ? _session!.userToken : null;
  bool get _expired => _session?.sessionExpired == true;

  static const _base = 'https://api-v2.soundcloud.com';

  Options? _authOptions(String? token) => token == null
      ? null
      : Options(headers: {'Authorization': 'OAuth $token'});

  /// Anonymous and legacy requests use the scraped id, a JWT its own unless
  /// api-v2 has refused that one.
  Future<String> _clientId(String? token) => _ids.forToken(token);

  /// Whether [status] may be about the token or the client_id it was sent
  /// with: api-v2 can refuse a JWT's own client_id with a 400 as well.
  static bool _refusal(int? status, String? sentAs) =>
      status == 401 || (status == 400 && sentAs != null);

  /// Runs a personal request; after a refusal that renewed the token, or settled
  /// which client_id it takes, the request is repeated exactly once.
  Future<T> _withRecovery<T>(Future<T> Function(String? token) call) async {
    if (_expired) throw const SessionExpiredException();
    final token = _token;
    final sentAs = _ids.payloadFor(token);
    try {
      return await call(token);
    } on DioException catch (e) {
      final recover = _recover;
      if (!_refusal(e.response?.statusCode, sentAs) ||
          recover == null ||
          token == null) {
        rethrow;
      }
      await recover(token);
      final next = _token;
      if (_expired || (next == token && _ids.payloadFor(next) == sentAs)) {
        rethrow;
      }
      return call(next);
    }
  }

  /// GET с client_id; при 401 — рефреш client_id и одна повторная попытка.
  ///
  /// [authed] добавляет OAuth-заголовок — ТОЛЬКО для личных ручек (`/me*`,
  /// `/stream`). Анонимные эндпоинты (треки/поиск/подборки) никогда не несут
  /// токен: иначе невалидный токен ронял бы 400 вообще всё приложение.
  Future<dynamic> _get(
    String path, [
    Map<String, dynamic>? query,
    bool authed = false,
  ]) async {
    Future<Response<dynamic>> send(String? token) async {
      final cid = await _clientId(token);
      return _dio.get(
        '$_base$path',
        queryParameters: {'client_id': cid, ...?query},
        options: _authOptions(token),
      );
    }

    if (authed) return (await _withRecovery(send)).data;
    Future<Response<dynamic>> call() => send(null);

    try {
      return (await call()).data;
    } on DioException catch (e) {
      // 401 на личной ручке — это токен пользователя, а не протухший
      // client_id: ротация id тут не поможет, отдаём ошибку как есть.
      if (e.response?.statusCode == 401) {
        await _ids.refresh();
        return (await call()).data;
      }
      rethrow;
    }
  }

  /// PUT/DELETE на личную ручку (лайк/репост). Если есть webview-executor —
  /// гоним через него (обходит DataDome-403); иначе/при сбое — Dio-фолбэк.
  Future<LikeOutcome> writeOutcome(String method, String path) async {
    if (_expired) return LikeOutcome.expired;
    final token = _token;
    final sentAs = _ids.payloadFor(token);
    var status = await _writeStatus(method, path);
    final recover = _recover;
    if (_refusal(status, sentAs) && recover != null && token != null) {
      final recovery = await recover(token);
      if (_expired) return LikeOutcome.expired;
      if (_token != token || _ids.payloadFor(_token) != sentAs) {
        status = await _writeStatus(method, path);
      } else if (recovery == Recovery.unavailable) {
        return LikeOutcome.failed;
      }
    }
    return switch (status) {
      200 || 201 => LikeOutcome.ok,
      401 || 403 || 429 => LikeOutcome.blocked,
      _ => LikeOutcome.failed,
    };
  }

  /// HTTP status of one write; 0 when there was no answer.
  Future<int> _writeStatus(String method, String path) async {
    final ex = executor;
    if (ex != null) {
      try {
        return await ex.send(method: method, path: path);
      } catch (e, st) {
        _log.warning('executor write failed → dio fallback', e, st);
      }
    }
    try {
      final token = _token;
      final cid = await _clientId(token);
      await _dio.request(
        '$_base$path',
        queryParameters: {'client_id': cid},
        options: Options(method: method, headers: _authOptions(token)?.headers),
      );
      return 200;
    } on DioException catch (e, st) {
      _log.warning('$method $path failed', e, st);
      return e.response?.statusCode ?? 0;
    } catch (e, st) {
      _log.warning('$method $path failed', e, st);
      return 0;
    }
  }

  PageDto<T> _page<T>(dynamic data, T Function(Map<String, dynamic>) item) =>
      PageDto.parse(asMap(data), item);

  bool get _authed => _session?.isAuthenticated == true;

  /// Если залогинены — пробуем персональную ручку; при ошибке/анониме —
  /// анонимный фоллбек (чтобы UI не падал на закрытых эндпоинтах).
  Future<T> _tryAuthed<T>(
    Future<T> Function() authed,
    Future<T> Function() anon,
  ) async {
    if (_authed) {
      try {
        return await authed();
      } catch (e, st) {
        // Личная ручка не отдала данные — видно в логах вместе с Dio-ошибкой.
        _log.warning('authed call failed → fallback', e, st);
      }
    }
    return anon();
  }

  // Треки как обложечные карточки. target=track → тап ведёт на /track/{id}
  // (а не играет случайный трек из чужой очереди, как было).
  List<Collection> _cards(List<Track> tracks) => [
    for (final t in tracks)
      Collection(
        id: t.id,
        title: t.title,
        subtitle: t.artist,
        kind: CollectionKind.playlist,
        target: CollectionTarget.track,
        coverUrl: t.coverUrl,
      ),
  ];

  /// Личный стрим подписок (только треки) — требует userToken.
  @override
  Future<List<Track>> streamTracks({int limit = 40}) async {
    if (!_authed) throw StateError('the home stream needs a signed-in user');
    final data = await _get('/stream', {'limit': limit}, true);
    return _page(data, StreamItemDto.fromJson).collection
        .where((e) => e.isTrack && e.track != null)
        .map((e) => e.track!.toDomain())
        .toList();
  }

  // ── Запросы-кирпичики (реальные ручки api-v2) ───────────────────────────────
  // Реальные жанровые слаги SoundCloud (не произвольные слова).
  static const _genres = [
    'all-music',
    'electronic',
    'house',
    'hiphoprap',
    'ambient',
    'indie',
  ];

  /// The title as SoundCloud wrote it, only never starting with a small letter.
  static String _capitalized(String title) => title.isEmpty
      ? title
      : title.substring(0, 1).toUpperCase() + title.substring(1);

  /// Курированные полки домашней SoundCloud (реальные заголовки + плейлисты).
  Future<List<Shelf>> _mixedShelves() async {
    final data = await _get('/mixed-selections', {'limit': 12});
    final shelves = <Shelf>[];
    for (final sel in asMapList(asMap(data)['collection'])) {
      final items = asMapList(asMap(sel['items'])['collection'])
          .where((m) => m.containsKey('title'))
          .map((m) {
            final p = PlaylistDto.fromJson(m);
            return Collection(
              // У системных плейлистов (trending by genre) id — строковый urn.
              id: '${m['id'] ?? p.id}',
              title: p.title,
              subtitle: p.user.username.isEmpty
                  ? 'SoundCloud'
                  : p.user.username,
              kind: p.isAlbum ? CollectionKind.album : CollectionKind.playlist,
              coverUrl: hiResArtwork(p.artworkUrl),
              trackCount: p.trackCount,
            );
          })
          .toList();
      if (items.isNotEmpty) {
        shelves.add((
          title: _capitalized('${sel['title'] ?? 'selection'}'),
          items: items,
        ));
      }
    }
    return shelves;
  }

  Future<List<Collection>> _searchPlaylists(String genre) async {
    final data = await _get('/search/playlists', {'q': genre, 'limit': 12});
    return _page(data, PlaylistDto.fromJson).mapList((d) => d.toDomain());
  }

  // Личные коллекции в api-v2 — по /users/{id}/…, а НЕ /me/… (последние 404).
  // Исключения, которые реально работают как /me/…: /me и /me/play-history.
  Future<String?>? _meIdFuture;
  Future<String?> _meId() async {
    final future = _meIdFuture ??= _fetchMeId();
    final id = await future;
    // Неудача (сеть, 5xx, null) не кешируется на весь срок жизни экземпляра.
    if (id == null && identical(_meIdFuture, future)) _meIdFuture = null;
    return id;
  }

  Future<String?> _fetchMeId() async {
    try {
      final id = asMap(await _get('/me', null, true))['id'];
      if (id != null) _noteUserId('$id');
      return id == null ? null : '$id';
    } catch (e, st) {
      _log.warning('failed to resolve /me id', e, st);
      return null;
    }
  }

  Future<String> _requireMeId() async {
    final id = await _meId();
    if (id != null) return id;
    if (_expired) throw const SessionExpiredException();
    throw StateError('could not resolve the account id');
  }

  void _noteUserId(String userId) {
    final token = _token;
    if (token != null) _onUserId?.call(token, userId);
  }

  // /users/{id}/track_likes отдаёт обёртки `{created_at, track:{…}}`.
  Future<List<Track>> _meLikes([int limit = 50]) async {
    final id = await _requireMeId();
    return _page(
      await _get('/users/$id/track_likes', {'limit': limit}, true),
      _likedTrack,
    ).collection;
  }

  /// A likes item is `{created_at, track}`. Without the wrapper `created_at`
  /// is the upload date, so it is not read.
  Track _likedTrack(Map<String, dynamic> item) {
    final wrapped = item['track'];
    final track = TrackDto.fromJson(asMap(wrapped ?? item)).toDomain();
    if (wrapped == null) return track;
    return track.copyWith(
      likedAt: DateTime.tryParse(asStr(item['created_at'])),
    );
  }

  Future<List<Collection>> _mePlaylists() async {
    final id = await _requireMeId();
    return _page(
      await _get('/users/$id/playlists_without_albums', {'limit': 40}, true),
      (j) => PlaylistDto.fromJson(asMap(j['playlist'] ?? j)),
    ).mapList((d) => d.toDomain());
  }

  /// Saved playlists and albums of others, ten pages at most. A page that
  /// fails after the first keeps what was already loaded.
  Future<List<PlaylistDto>> _likedSets() async {
    final id = await _requireMeId();
    var data = await _get('/users/$id/playlist_likes', {'limit': 100}, true);
    final sets = <PlaylistDto>[];
    for (var page = 1; ; page++) {
      final body = asMap(data);
      for (final item in asMapList(body['collection'])) {
        final playlist = item['playlist'];
        if (playlist is Map) sets.add(PlaylistDto.fromJson(asMap(playlist)));
      }
      final next = body['next_href'];
      if (page == 10 || next is! String || next.isEmpty) break;
      try {
        data = await _getUrl(next, true);
      } catch (e, st) {
        _log.warning('playlist likes: page ${page + 1} failed', e, st);
        break;
      }
    }
    return sets;
  }

  Future<List<Collection>> _meAlbums() async {
    final id = await _requireMeId();
    return _userSets(int.parse(id), albums: true, limit: 100);
  }

  /// [first] then [then], each id once.
  List<Collection> _joined(List<Collection> first, List<Collection> then) {
    final seen = <String>{};
    return [
      for (final item in [...first, ...then])
        if (seen.add(item.id)) item,
    ];
  }

  Future<List<Track>> _playHistory([int limit = 12]) async => _page(
    await _get('/me/play-history/tracks', {'limit': limit}, true),
    (j) => TrackDto.fromJson(asMap(j['track'] ?? j)),
  ).mapList((d) => d.toDomain());

  @override
  Future<List<Track>> historyPage({int limit = 50, int offset = 0}) async {
    final plays = await historyPageWithTime(limit: limit, offset: offset);
    return [for (final play in plays) play.track];
  }

  @override
  Future<List<TimedPlay>> historyPageWithTime({
    int limit = 50,
    int offset = 0,
  }) async {
    return _tryAuthed(
      () => recentPlaysPage(limit: limit, offset: offset),
      () async {
        // Empty would read as "nothing was ever played".
        if (_expired) throw const SessionExpiredException();
        return const <TimedPlay>[];
      },
    );
  }

  @override
  Future<List<TimedPlay>> recentPlaysPage({
    int limit = 50,
    int offset = 0,
  }) async {
    if (_expired) throw const SessionExpiredException();
    if (!_authed) return const <TimedPlay>[];
    final data = await _get('/me/play-history/tracks', {
      'limit': limit,
      'offset': offset,
    }, true);
    return _page(
      data,
      (j) => (
        track: TrackDto.fromJson(asMap(j['track'] ?? j)),
        playedAt: asEpochMs(j['played_at']),
      ),
    ).mapList((p) => (track: p.track.toDomain(), playedAt: p.playedAt));
  }

  @override
  Future<({List<Track> tracks, String? nextHref})> likesPage({
    String? nextHref,
    int limit = 50,
  }) async {
    // A failure is thrown, not turned into an empty page: an empty page would
    // look like "no likes" and wipe the list.
    if (!_authed) return (tracks: <Track>[], nextHref: null);
    late final dynamic data;
    if (nextHref != null) {
      // Cursor-страница: SC возвращает полный URL уже с offset=<курсор>;
      // достаточно подмешать наш свежий client_id и токен.
      data = await _getUrl(nextHref, true);
    } else {
      final id = await _requireMeId();
      data = await _get('/users/$id/track_likes', {'limit': limit}, true);
    }
    final page = _page(data, _likedTrack);
    return (tracks: page.collection, nextHref: page.nextHref);
  }

  /// GET абсолютного URL (для next_href пагинации). Подмешиваем свежий
  /// client_id поверх собственных query-параметров SC, 401 → refresh + retry.
  Future<dynamic> _getUrl(String url, bool authed) async {
    final uri = Uri.parse(url);
    // next_href приходит из ответа сервера: Bearer уходит только на api-v2,
    // чужой хост игнорируем целиком (токен не утекает на сторонний адрес).
    if (uri.scheme != 'https' || uri.host != 'api-v2.soundcloud.com') {
      throw StateError('refusing next_href on foreign host: ${uri.host}');
    }
    Future<Response<dynamic>> send(String? token) async {
      final cid = await _clientId(token);
      final query = {...uri.queryParameters, 'client_id': cid};
      final full = uri.replace(queryParameters: query).toString();
      return _dio.get(full, options: _authOptions(token));
    }

    if (authed) return (await _withRecovery(send)).data;
    Future<Response<dynamic>> call() => send(null);

    try {
      return (await call()).data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _ids.refresh();
        return (await call()).data;
      }
      rethrow;
    }
  }

  Future<Artist?> _meProfile() async {
    try {
      final me = UserDto.fromJson(asMap(await _get('/me', null, true)));
      _noteUserId('${me.id}');
      return me.toDomain();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<double>?> fetchWaveform(String url) => _waveform(url);

  Future<List<double>?> _waveform(String? url) async {
    if (url == null) return null;
    try {
      final data = asMap((await _dio.get(url)).data);
      final samples = (data['samples'] as List?)?.cast<num>() ?? const [];
      if (samples.isEmpty) return null;
      final max = samples.reduce((a, b) => a > b ? a : b).toDouble();
      return [
        for (final s in samples) (max == 0 ? 0.0 : s / max).clamp(0.04, 1.0),
      ];
    } catch (_) {
      return null;
    }
  }

  Future<UserDto> _resolveUser(String handle) async => UserDto.fromJson(
    asMap(await _get('/resolve', {'url': 'https://soundcloud.com/$handle'})),
  );

  /// Реальные плейлисты/альбомы конкретного пользователя (НЕ глобальный поиск
  /// по нику — тот выдавал чужие коллекции). Анонимные публичные ручки.
  Future<List<Collection>> _userPlaylists(int userId, {bool albums = false}) =>
      _publicOrEmpty(
        'user ${albums ? 'albums' : 'playlists'}',
        () => _userSets(userId, albums: albums, limit: 20),
      );

  /// Like [_userPlaylists], but a failure is thrown.
  Future<List<Collection>> _userSets(
    int userId, {
    required bool albums,
    required int limit,
  }) async {
    final path = albums
        ? '/users/$userId/albums'
        : '/users/$userId/playlists_without_albums';
    return _page(
      await _get(path, {'limit': limit}),
      (j) => PlaylistDto.fromJson(asMap(j['playlist'] ?? j)),
    ).mapList((d) => d.toDomain());
  }

  // ── Агрегаты под экраны ─────────────────────────────────────────────────────
  @override
  Future<HomeData> home() async {
    // Личный стрим — только залогиненным; анонимам секции не будет.
    final stream = _tryAuthed(
      () => streamTracks(limit: 12),
      () => Future.value(<Track>[]),
    );
    final trending = _authed
        ? Future.value(<Track>[])
        : _publicOrEmpty('trending chart', _trending);
    List<Shelf> shelves;
    try {
      shelves = await _mixedShelves();
    } catch (_) {
      shelves = const [];
    }
    // Фоллбек на полки по реальным жанрам, если курированная домашняя пуста.
    if (shelves.isEmpty) {
      shelves = [
        for (final g in _genres.skip(1).take(4))
          (title: _capitalized(g), items: await _searchPlaylists(g)),
      ];
    }
    return (stream: await stream, shelves: shelves, trending: await trending);
  }

  /// Answers `{score, track}` items. Only this kind and genre are known to
  /// work; others answer 404.
  Future<List<Track>> _trending() async {
    final data = await _get('/charts', {
      'kind': 'trending',
      'genre': 'soundcloud:genres:all-music',
      'limit': 20,
    });
    return [
      for (final item in asMapList(asMap(data)['collection']))
        if (item['track'] case final Map<dynamic, dynamic> track)
          TrackDto.fromJson(asMap(track)).toDomain(),
    ];
  }

  @override
  Future<LibraryData> library() async {
    // «Recently played» = реальная история прослушивания (а не дискавери).
    final recent = _personal(() async => _cards(await _playHistory(16)));
    final likes = _personal(() async => _cards(await _meLikes()));
    final playlists = _personal(_mePlaylists);
    final ownAlbums = _personal(_meAlbums);
    final saved = _personal(_likedSets);
    final following = _personal(_meFollowings);
    final history = _personal(_playHistory);
    await Future.wait<Object>([
      recent,
      likes,
      playlists,
      ownAlbums,
      saved,
      following,
      history,
    ], eagerError: true);
    final own = await playlists;
    final sets = await saved;
    final ownIds = {for (final p in own) p.id};
    final likedPlaylists = _joined(const [], [
      for (final set in sets)
        if (!set.isAlbum) set.toDomain(),
    ]).where((p) => !ownIds.contains(p.id)).toList();
    final albums = _joined(await ownAlbums, [
      for (final set in sets)
        if (set.isAlbum) set.toDomain(),
    ]);
    return (
      recentlyPlayed: await recent,
      likes: await likes,
      playlists: own,
      likedPlaylists: likedPlaylists,
      albums: albums,
      following: await following,
      history: await history,
    );
  }

  /// A section of the library: empty when signed out or when SoundCloud has no
  /// such list (404). Any other failure is thrown, as an empty section would
  /// read as "you have none".
  Future<List<T>> _personal<T>(Future<List<T>> Function() load) async {
    if (!_authed) return <T>[];
    try {
      return await load();
    } on DioException catch (e, st) {
      if (e.response?.statusCode != 404) rethrow;
      _log.warning('no such section of the library → empty', e, st);
      return <T>[];
    }
  }

  /// An optional section: a failure empties it instead of failing the screen.
  Future<List<T>> _publicOrEmpty<T>(
    String what,
    Future<List<T>> Function() load,
  ) async {
    try {
      return await load();
    } catch (e, st) {
      _log.warning('$what failed → empty', e, st);
      return <T>[];
    }
  }

  Future<List<Collection>> _meFollowings() async {
    final id = await _requireMeId();
    return _page(
      await _get('/users/$id/followings', {'limit': 40}, true),
      UserDto.fromJson,
    ).mapList(
      (u) => Collection(
        id: '${u.id}',
        title: u.username,
        subtitle: 'following',
        kind: CollectionKind.station,
        target: CollectionTarget.artist,
        handle: u.permalink,
        coverUrl: hiResArtwork(u.avatarUrl),
      ),
    );
  }

  /// Personal: empty when signed out. A failure is thrown, as an empty feed
  /// would read as "nobody posted".
  @override
  Future<List<FeedPost>> feed() async {
    if (!_authed) return const [];
    final data = await _get('/stream', {'limit': 20}, true);
    return _page(
      data,
      StreamItemDto.fromJson,
    ).collection.map((e) => e.toFeedPost()).whereType<FeedPost>().toList();
  }

  @override
  Future<RailData> rail() async {
    final me = _authed ? _meProfile() : Future<Artist?>.value(null);
    // Превью последних лайков и история — личные; анонимам пусто (секции скроются).
    final likes = _tryAuthed(() => _meLikes(6), () => Future.value(<Track>[]));
    final history = _tryAuthed(
      () => _playHistory(),
      () => Future.value(<Track>[]),
    );
    return (me: await me, likes: await likes, history: await history);
  }

  @override
  Future<TrackDetail> trackDetail(String id) async {
    // Только сам трек обязателен — комменты/related не должны ронять страницу.
    final commentsF = _trackComments(id);
    final relatedF = relatedTracks(id);
    final albumsF = _containing(id, 'albums');
    final playlistsF = _containing(id, 'playlists_without_albums');

    final dto = TrackDto.fromJson(asMap(await _get('/tracks/$id')));
    final wave = await _waveform(dto.waveformUrl);
    final track = wave == null
        ? dto.toDomain()
        : dto.toDomain().copyWith(waveform: wave);

    return (
      track: track,
      comments: await commentsF,
      related: await relatedF,
      inPlaylists: [...await albumsF, ...await playlistsF],
    );
  }

  Future<List<Collection>> _containing(String trackId, String kind) =>
      _publicOrEmpty('$kind with $trackId', () async {
        final data = await _get('/tracks/$trackId/$kind', {'limit': 10});
        return _page(data, PlaylistDto.fromJson).mapList((d) => d.toDomain());
      });

  Future<List<Comment>> _trackComments(String id) async {
    try {
      final data = await _get('/tracks/$id/comments', {
        'threaded': 0,
        'filter_replies': 1,
        'limit': 40,
      });
      return _page(data, CommentDto.fromJson).mapList((d) => d.toDomain());
    } catch (e, st) {
      _log.warning('comments failed for $id', e, st);
      return const [];
    }
  }

  @override
  Future<List<String>> trackLikers(String trackId, {int limit = 50}) async {
    final data = await _get('/tracks/$trackId/likers', {'limit': limit});
    return [
      for (final user in asMapList(asMap(data)['collection']))
        if (asInt(user['id']) > 0) '${asInt(user['id'])}',
    ];
  }

  @override
  Future<List<({String trackId, DateTime? likedAt})>> userTrackLikes(
    String userId, {
    int limit = 200,
  }) async {
    final data = await _get('/users/$userId/track_likes', {'limit': limit});
    final likes = <({String trackId, DateTime? likedAt})>[];
    for (final item in asMapList(asMap(data)['collection'])) {
      // One malformed item must not cost the whole page.
      try {
        final id = asInt(asMap(item['track'])['id']);
        if (id <= 0) continue;
        likes.add((
          trackId: '$id',
          likedAt: DateTime.tryParse(asStr(item['created_at'])),
        ));
      } catch (_) {
        continue;
      }
    }
    return likes;
  }

  @override
  Future<List<Track>> tracksByIds(List<String> ids) =>
      _tracksByIds(ids, partial: true);

  @override
  Future<List<Track>> allTracksByIds(List<String> ids) => _tracksByIds(ids);

  Future<List<Track>> _tracksByIds(
    List<String> ids, {
    bool partial = false,
  }) async {
    const batch = 50;
    final tracks = <Track>[];
    for (var i = 0; i < ids.length; i += batch) {
      final csv = ids.skip(i).take(batch).join(',');
      try {
        final data = await _get('/tracks', {'ids': csv});
        if (data is List) {
          for (final item in data) {
            final json = asMap(item);
            if (json.containsKey('title')) {
              tracks.add(TrackDto.fromJson(json).toDomain());
            }
          }
        }
      } catch (e, st) {
        if (!partial) rethrow;
        _log.warning('hydrate batch ($i+) failed', e, st);
      }
    }
    return tracks;
  }

  @override
  Future<List<Track>> relatedTracks(String id) async {
    try {
      final data = await _get('/tracks/$id/related', {'limit': 12});
      return _page(data, TrackDto.fromJson).mapList((d) => d.toDomain());
    } catch (e, st) {
      _log.warning('related failed for $id', e, st);
      return const [];
    }
  }

  @override
  Future<ArtistProfile> artistProfile(String handle) async {
    final user = await _resolveUser(handle);
    // Optional sections never throw, so they can run while the tracks, the
    // only required part, are awaited first.
    final albums = _userPlaylists(user.id, albums: true);
    final playlists = _userPlaylists(user.id);
    final popular = _publicOrEmpty(
      'top tracks',
      () => _topTracks('${user.id}'),
    );
    final similar = _publicOrEmpty(
      'related artists',
      () => _relatedArtists(user.id),
    );
    final links = _publicOrEmpty('web profiles', () => _webProfiles(user.id));
    final tracks = await _latestTracks('${user.id}');
    return (
      artist: user.toDomain(),
      tracks: tracks,
      albums: await albums,
      playlists: await playlists,
      popular: await popular,
      similar: await similar,
      links: await links,
    );
  }

  @override
  Future<Artist> artistByHandle(String handle) async =>
      (await _resolveUser(handle)).toDomain();

  @override
  Future<List<Track>> artistTracks(String artistId) async {
    final popular = await _publicOrEmpty(
      'top tracks',
      () => _topTracks(artistId),
    );
    return popular.isEmpty ? _latestTracks(artistId) : popular;
  }

  Future<List<Track>> _latestTracks(String userId) async => _page(
    await _get('/users/$userId/tracks', {'limit': 20}),
    TrackDto.fromJson,
  ).mapList((d) => d.toDomain());

  Future<List<Track>> _topTracks(String userId) async {
    final data = await _get('/users/$userId/toptracks', {'limit': 10});
    // The server ignores `limit` here.
    return _page(
      data,
      TrackDto.fromJson,
    ).collection.take(10).map((d) => d.toDomain()).toList();
  }

  Future<List<Artist>> _relatedArtists(int userId) async {
    final data = await _get('/users/$userId/relatedartists', {'limit': 10});
    return _page(data, UserDto.fromJson).mapList((u) => u.toDomain());
  }

  /// Answers a bare array. Only web links are kept: they are opened outside
  /// the app, and the artist types them in.
  Future<List<ArtistLink>> _webProfiles(int userId) async {
    final data = await _get('/users/soundcloud:users:$userId/web-profiles');
    final links = <ArtistLink>[];
    for (final item in asMapList(data)) {
      final url = asStr(item['url']);
      final scheme = Uri.tryParse(url)?.scheme;
      if (scheme != 'http' && scheme != 'https') continue;
      final title = asStr(item['title']);
      links.add((
        title: title.isEmpty ? asStr(item['network']) : title,
        url: url,
      ));
    }
    return links;
  }

  @override
  Future<SearchResults> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      return (
        tracks: const <Track>[],
        artists: const <Artist>[],
        playlists: const <Collection>[],
        albums: const <Collection>[],
      );
    }
    final tracksF = _get('/search/tracks', {'q': q, 'limit': 20});
    final usersF = _get('/search/users', {'q': q, 'limit': 15});
    final playlistsF = _get('/search/playlists', {'q': q, 'limit': 15});
    final albumsF = _publicOrEmpty('album search', () async {
      final data = await _get('/search/albums', {'q': q, 'limit': 15});
      return _page(data, PlaylistDto.fromJson).mapList((d) => d.toDomain());
    });
    return (
      tracks: _page(
        await tracksF,
        TrackDto.fromJson,
      ).mapList((d) => d.toDomain()),
      artists: _page(
        await usersF,
        UserDto.fromJson,
      ).mapList((u) => u.toDomain()),
      playlists: _page(
        await playlistsF,
        PlaylistDto.fromJson,
      ).mapList((d) => d.toDomain()),
      albums: await albumsF,
    );
  }

  /// Путь ручки плейлиста: системные (подборки по жанрам и т.п.) имеют
  /// строковый urn-id и живут в `/system-playlists/`, а не в `/playlists/`.
  String _playlistPath(String id) =>
      id.startsWith('soundcloud:system-playlists:')
      ? '/system-playlists/$id'
      : '/playlists/$id';

  /// Hydrate-весь плейлист: оставляем порядок из `tracks[]` ответа, для огрызков
  /// (без `title`) батчами тянем `/tracks?ids=…` (api-v2 принимает CSV id).
  @override
  Future<List<Track>> allPlaylistTracks(String id) async {
    final raw = asMap(await _get(_playlistPath(id)));
    return _hydrateTracks(asMapList(raw['tracks']));
  }

  /// A batch that fails twice fails the whole, unless a [partial] list will do.
  Future<List<Track>> _hydrateTracks(
    List<Map<String, dynamic>> tracksJson, {
    bool partial = false,
  }) async {
    // Восстановим порядок плейлиста через map trackId → index.
    final order = <int, int>{};
    final hydrated = <Track>[];
    final missing = <int>[];
    for (var i = 0; i < tracksJson.length; i++) {
      final m = tracksJson[i];
      final tid = asInt(m['id']);
      order[tid] = i;
      if (m.containsKey('title')) {
        hydrated.add(TrackDto.fromJson(m).toDomain());
      } else {
        missing.add(tid);
      }
    }
    // Батчим запрос недостающих треков. 50 — обычный безопасный размер.
    const batch = 50;
    final fetched = <Track>[];
    for (var i = 0; i < missing.length; i += batch) {
      final ids = missing.skip(i).take(batch).join(',');
      try {
        dynamic data;
        try {
          data = await _get('/tracks', {'ids': ids});
        } catch (_) {
          data = await _get('/tracks', {'ids': ids});
        }
        if (data is List) {
          for (final t in data) {
            final m = asMap(t);
            if (m.containsKey('title')) {
              fetched.add(TrackDto.fromJson(m).toDomain());
            }
          }
        }
      } catch (e, st) {
        if (!partial) rethrow;
        _log.warning('hydrate batch ($i+) failed', e, st);
      }
    }
    final all = [...hydrated, ...fetched];
    all.sort((a, b) {
      final ia = order[int.tryParse(a.id) ?? -1] ?? 1 << 30;
      final ib = order[int.tryParse(b.id) ?? -1] ?? 1 << 30;
      return ia.compareTo(ib);
    });
    return all;
  }

  @override
  Future<PlaylistDetail> playlist(String id) async {
    final raw = asMap(await _get(_playlistPath(id)));
    final dto = PlaylistDto.fromJson(raw);
    // У системных плейлистов все треки — огрызки (только id): гидрируем.
    // What is missing shows in `trackCount`, and [allPlaylistTracks] asks again.
    final tracks = id.startsWith('soundcloud:system-playlists:')
        ? await _hydrateTracks(asMapList(raw['tracks']), partial: true)
        : [for (final t in dto.tracks) t.toDomain()];
    return (playlist: dto.toDomain(), tracks: tracks);
  }

  /// Транскодинг api-v2 — это указатель: GET по нему (с client_id) возвращает
  /// `{"url": "<playable m3u8/mp3>"}`. Этот URL и скармливаем just_audio.
  @override
  Future<String?> resolveStreamUrl(String transcodingUrl) async {
    Future<Response<dynamic>> call() async {
      final cid = await _ids.get();
      // Анонимный резолв (client_id) — без OAuth, чтобы плохой токен не ронял стрим.
      return _dio.get(transcodingUrl, queryParameters: {'client_id': cid});
    }

    try {
      Response<dynamic> res;
      try {
        res = await call();
      } on DioException catch (e) {
        if (e.response?.statusCode == 401) {
          await _ids.refresh();
          res = await call();
        } else {
          rethrow;
        }
      }
      final url = asMap(res.data)['url'];
      return (url is String && url.isNotEmpty) ? url : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> resolveUrl(String url) async {
    // Нормализуем: принимаем полные ссылки и голые soundcloud.com/… пути.
    var u = url.trim();
    if (u.isEmpty) return null;
    if (!u.startsWith('http')) {
      u = u.startsWith('soundcloud.com') ? 'https://$u' : u;
    }
    try {
      final data = asMap(await _get('/resolve', {'url': u}));
      final kind = data['kind'] as String?;
      final id = data['id'];
      switch (kind) {
        case 'track':
          return id == null ? null : '/track/${Uri.encodeComponent('$id')}';
        case 'playlist':
        case 'system-playlist':
          return id == null ? null : '/playlist/${Uri.encodeComponent('$id')}';
        case 'user':
          final permalink = data['permalink'] as String?;
          return (permalink == null || permalink.isEmpty)
              ? null
              : '/artist/${Uri.encodeComponent(permalink)}';
      }
    } catch (e, st) {
      _log.warning('resolveUrl failed: $u', e, st);
    }
    return null;
  }

  /// `/me` с переданным токеном: 200 + наличие `id` ⇒ токен пользовательский.
  @override
  Future<bool> verifyToken(String token) async =>
      await HttpTokenVerifier(_dio, _ids).check(token) is TokenValid;

  @override
  Future<LikeOutcome> setLiked(String trackId, bool liked) async {
    if (!_authed) return LikeOutcome.failed;
    final id = await _meId();
    if (id == null) return _expired ? LikeOutcome.expired : LikeOutcome.failed;
    return writeOutcome(
      liked ? 'PUT' : 'DELETE',
      '/users/$id/track_likes/$trackId',
    );
  }

  // /users/{id}/track_reposts отдаёт обёртки `{created_at, track:{…}}`.
  Future<List<Track>> _meReposts([int limit = 200]) async {
    final id = await _requireMeId();
    return _page(
      await _get('/users/$id/track_reposts', {'limit': limit}, true),
      (j) => TrackDto.fromJson(asMap(j['track'] ?? j)),
    ).mapList((d) => d.toDomain());
  }

  @override
  Future<Set<String>> repostedTrackIds() async {
    final tracks = await _tryAuthed(
      () => _meReposts(),
      () async => const <Track>[],
    );
    return {for (final t in tracks) t.id};
  }

  @override
  Future<LikeOutcome> setReposted(String trackId, bool reposted) async {
    if (!_authed) return LikeOutcome.failed;
    final id = await _meId();
    if (id == null) return _expired ? LikeOutcome.expired : LikeOutcome.failed;
    return writeOutcome(
      reposted ? 'PUT' : 'DELETE',
      '/users/$id/track_reposts/$trackId',
    );
  }

  @override
  Future<({List<String> ids, String? nextHref})> followingsPage({
    String? nextHref,
    int limit = 200,
  }) async {
    // Errors propagate (no anon fallback): an empty page after a failure would
    // look like the end of the list and yield a silently partial set.
    if (!_authed) return (ids: <String>[], nextHref: null);
    late final dynamic data;
    if (nextHref != null) {
      data = await _getUrl(nextHref, true);
    } else {
      final id = await _requireMeId();
      data = await _get('/users/$id/followings', {'limit': limit}, true);
    }
    final page = _page(data, UserDto.fromJson);
    return (
      ids: [for (final u in page.collection) '${u.id}'],
      nextHref: page.nextHref,
    );
  }

  @override
  Future<LikeOutcome> setFollowing(String userId, bool following) async {
    if (!_authed) return LikeOutcome.failed;
    final id = await _meId();
    if (id == null) return _expired ? LikeOutcome.expired : LikeOutcome.failed;
    return writeOutcome(
      following ? 'PUT' : 'DELETE',
      '/users/$id/followings/$userId',
    );
  }

  // `/stream/users/{id}/reposts` отдаёт `{type: track-repost|playlist-repost,
  // track|playlist:{…}}`; `/users/{id}/track_reposts` для чужих — 404.
  @override
  Future<({List<Track> tracks, String? nextHref})> userRepostsPage(
    String userId, {
    String? nextHref,
    int limit = 20,
  }) async {
    final data = nextHref != null
        ? await _getUrl(nextHref, false)
        : await _get('/stream/users/$userId/reposts', {'limit': limit});
    final page = _page(data, StreamItemDto.fromJson);
    return (
      tracks: [
        for (final it in page.collection)
          if (it.isRepost && it.isTrack && it.track != null)
            it.track!.toDomain(),
      ],
      nextHref: page.nextHref,
    );
  }
}
