import '../../shared/models/artist.dart';
import '../../shared/models/collection.dart';
import '../../shared/models/comment.dart';
import '../../shared/models/feed_post.dart';
import '../../shared/models/track.dart';

/// Агрегаты данных под конкретные экраны — один запрос = одно состояние загрузки.

/// Полка главной: заголовок (реальный, от SoundCloud) + карточки.
typedef Shelf = ({String title, List<Collection> items});

/// [trending] is SoundCloud's chart, filled only when signed out.
typedef HomeData = ({
  List<Track> stream,
  List<Shelf> shelves,
  List<Track> trending,
});

typedef LibraryData = ({
  List<Collection> recentlyPlayed,
  List<Collection> likes,
  List<Collection> playlists,
  List<Collection> likedPlaylists,
  List<Collection> albums,
  List<Collection> following,
  List<Track> history,
});

typedef TrackDetail = ({
  Track track,
  List<Comment> comments,
  List<Track> related,
  // Public albums, then playlists, that contain the track.
  List<Collection> inPlaylists,
});

/// A link from the artist's page; [url] is always `http` or `https`.
typedef ArtistLink = ({String title, String url});

/// [popular] (ten at most), [similar] and [links] are optional sections: empty
/// when SoundCloud does not answer for them.
typedef ArtistProfile = ({
  Artist artist,
  List<Track> tracks,
  List<Collection> albums,
  List<Collection> playlists,
  List<Track> popular,
  List<Artist> similar,
  List<ArtistLink> links,
});

typedef RailData = ({
  Artist? me, // профиль залогиненного юзера (null — аноним)
  List<Track> likes, // последние лайкнутые (превью; шорткат в library/likes)
  List<Track> history,
});

typedef SearchResults = ({
  List<Track> tracks,
  List<Artist> artists,
  List<Collection> playlists,
  List<Collection> albums,
});

/// Плейлист/альбом + его треки.
typedef PlaylistDetail = ({Collection playlist, List<Track> tracks});

/// Исход записи лайка. [blocked] — SoundCloud отклонил запрос (часто
/// анти-абуз/капча, особенно под VPN: 401/403/429) → можно предложить
/// верификацию в браузере. [failed] — прочая ошибка/нет авторизации.
/// [expired] — сессия истекла и не обновилась: нужен повторный вход.
enum LikeOutcome { ok, failed, blocked, expired }

/// Запись play-history. [playedAt] — `null`, если api не отдал корректное
/// время.
typedef TimedPlay = ({Track track, DateTime? playedAt});

/// Страница play-history и ссылка на следующую (`null` — это последняя).
typedef PlaysPage = ({List<TimedPlay> plays, String? nextHref});

/// Контракт источника данных SoundCloud. UI зависит только от него,
/// не от способа получения (моки сейчас / api-v2 или официальный API потом).
abstract interface class SoundcloudApi {
  Future<HomeData> home();
  Future<LibraryData> library();
  Future<List<FeedPost>> feed();
  Future<TrackDetail> trackDetail(String id);

  /// One bounded public related page (at most twelve mapped tracks).
  Future<List<Track>> relatedTracks(String id);

  Future<ArtistProfile> artistProfile(String handle);

  /// Who is behind [handle], without what [artistProfile] adds.
  Future<Artist> artistByHandle(String handle);

  /// The most popular tracks of the user [artistId], ten at most; the latest
  /// ones when SoundCloud names none.
  Future<List<Track>> artistTracks(String artistId);

  Future<SearchResults> search(String query);
  Future<PlaylistDetail> playlist(String id);

  /// Полный список треков плейлиста (через `/tracks?ids=…` догружаем те, что в
  /// ответе `/playlists/{id}` пришли «огрызками» с одним `id`). Порядок сохраняем.
  /// Тяжелее [playlist]; зовём только когда реально нужен весь сет (shuffle-all).
  Future<List<Track>> allPlaylistTracks(String id);

  Future<RailData> rail();

  /// Загружает реальную waveform-форму трека по `waveform_url` (JSON `samples`,
  /// нормализованные в 0..1). null — недоступна/ошибка. Кэшируется в UI.
  Future<List<double>?> fetchWaveform(String url);

  /// Резолвит URL транскодинга ([Track.streamUrl]) в проигрываемый
  /// HLS/progressive URL (m3u8/mp3). null — если трек не проигрываем
  /// (мок-данные, не streamable, недоступный транскодинг).
  Future<String?> resolveStreamUrl(String transcodingUrl);

  /// Резолвит публичную ссылку soundcloud.com (трек/артист/плейлист) во
  /// внутренний маршрут приложения (`/track/:id`, `/artist/:handle`,
  /// `/playlist/:id`). Для deep-link'ов и вставки ссылки в omnibox.
  /// null — не распознано/ошибка.
  Future<String?> resolveUrl(String url);

  /// Проверяет, что OAuth-токен опознаётся как пользовательский (`/me`).
  /// Используется при логине, чтобы не принять гостевой/просроченный токен.
  Future<bool> verifyToken(String token);

  /// Лайкнуть/снять лайк с трека (PUT/DELETE). См. [LikeOutcome]: при `blocked`
  /// UI может предложить пройти верификацию (капча/VPN), при `failed`/`blocked`
  /// — откатить оптимистичное изменение.
  Future<LikeOutcome> setLiked(String trackId, bool liked);

  /// Последние прослушивания из `/me/play-history/tracks`.
  Future<List<Track>> historyPage({int limit = 50});

  /// Страница play-history со временем прослушивания. **Cursor-пагинация**, как
  /// у [likesPage]: числовой offset SoundCloud молча игнорирует и отдаёт ту же
  /// первую страницу. Короткая страница — ещё не конец, конец — `null`. Сбой
  /// бросается: пустая страница читалась бы как «больше ничего не играло».
  Future<PlaysPage> historyPageWithTime({int limit = 50, String? nextHref});

  /// The same page for the history list on screen.
  Future<PlaysPage> recentPlaysPage({int limit = 50, String? nextHref});

  /// Страница personal лайков. **Cursor-пагинация**: SC api-v2 не принимает
  /// числовой offset, только курсор формата `timestamp,type,id` из
  /// `next_href` предыдущего ответа. На первой странице [nextHref] = null.
  /// Возвращает доменные [Track] + следующий курсор (null = всё).
  Future<({List<Track> tracks, String? nextHref})> likesPage({
    String? nextHref,
    int limit = 50,
  });

  /// Fresh track items of the signed-in user's home stream (uploads and
  /// reposts of followed accounts), newest first. Requires a user token and
  /// throws a [StateError] without one, so callers decide how to degrade.
  Future<List<Track>> streamTracks({int limit = 40});

  /// Ids of users who liked [trackId] (one public page, newest first). Throws
  /// on transport errors, including HTTP 429, so callers can back off.
  Future<List<String>> trackLikers(String trackId, {int limit = 50});

  /// A user's most recent public likes (track id and the time it was liked),
  /// newest first (one page). Throws on transport errors, including HTTP 429.
  /// Only ids are parsed: callers score likes, they do not display them.
  Future<List<({String trackId, DateTime? likedAt})>> userTrackLikes(
    String userId, {
    int limit = 200,
  });

  /// Full track objects for [ids]; unknown or unavailable ids are omitted.
  /// Batched, so a long list costs several requests.
  Future<List<Track>> tracksByIds(List<String> ids);

  /// [tracksByIds] that throws when a batch fails, so that an id left out is
  /// one SoundCloud no longer has.
  Future<List<Track>> allTracksByIds(List<String> ids);

  /// ID треков, репостнутых текущим пользователем (для подсветки «reposted»).
  Future<Set<String>> repostedTrackIds();

  /// Репост/снять репост (PUT/DELETE `/users/{me}/track_reposts/{id}`).
  /// Тот же контракт что у [setLiked].
  Future<LikeOutcome> setReposted(String trackId, bool reposted);

  /// IDs of the users the signed-in account follows. **Cursor pagination**
  /// like [likesPage]: pass the previous `nextHref`. api-v2 has no per-user
  /// "do I follow X" lookup (`/users/{me}/followings/{id}` answers 404 for
  /// followed and unfollowed alike), so the full list is the only source.
  Future<({List<String> ids, String? nextHref})> followingsPage({
    String? nextHref,
    int limit = 200,
  });

  /// Follow/unfollow a user (PUT/DELETE `/users/{me}/followings/{id}`).
  /// Same contract as [setLiked].
  Future<LikeOutcome> setFollowing(String userId, bool following);

  /// One page of a user's own reposts (`/stream/users/{id}/reposts`, public),
  /// newest first, independent of the spotlight. Playlist reposts are skipped.
  /// Cursor pagination: pass the previous `nextHref`.
  Future<({List<Track> tracks, String? nextHref})> userRepostsPage(
    String userId, {
    String? nextHref,
    int limit = 20,
  });
}
