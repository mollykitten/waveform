import 'dart:math';

import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/lyrics/lrclib_client.dart';
import 'package:waveform_app/core/lyrics/lyrics.dart';
import 'package:waveform_app/shared/models/artist.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/models/comment.dart';
import 'package:waveform_app/shared/models/feed_post.dart';
import 'package:waveform_app/shared/models/track.dart';

/// The account in the README pictures. Every name in this file is made up and
/// every cover in `covers/` was drawn for the project.

/// Address of the cover [name]; the test puts the file behind it.
String coverUrl(String name) => 'https://covers.invalid/$name.jpg';

/// A slow swell with beats on it, fine enough for the wide waveform.
List<double> _waveform(int seed) {
  final random = Random(seed);
  final phase = random.nextDouble() * pi;
  return [
    for (var i = 0; i < 280; i++)
      () {
        final x = i / 280;
        final fade = min(1.0, min(x, 1 - x) * 9 + 0.12);
        final swell = 0.5 + 0.26 * sin(x * pi * 5 + phase);
        final slow = 0.14 * sin(x * pi * 2 + phase * 2);
        final beat = i % 4 == 0 ? 0.12 : 0.0;
        final noise = (random.nextDouble() - 0.5) * 0.18;
        return ((swell + slow + beat + noise) * fade).clamp(0.05, 1.0);
      }(),
  ];
}

Track _track(
  String cover,
  String title,
  String artist,
  String length, {
  int plays = 48000,
  int likes = 1240,
  int reposts = 96,
  String genre = 'Electronic',
  String? id,
  String postedAt = '3 days ago',
  String description = '',
}) {
  final [minutes, seconds] = [for (final s in length.split(':')) int.parse(s)];
  final key = id ?? cover;
  return Track(
    id: key,
    title: title,
    artist: artist,
    artistPermalink: 'artist-$cover',
    durationMs: (minutes * 60 + seconds) * 1000,
    likes: likes,
    reposts: reposts,
    plays: plays,
    genre: genre,
    postedAt: postedAt,
    description: description,
    coverUrl: coverUrl(cover),
    waveform: _waveform(key.codeUnits.fold(7, (sum, unit) => sum * 31 + unit)),
  );
}

final ledokhod = _track(
  'led',
  'Ледоход',
  'Соня Верт',
  '4:12',
  plays: 341000,
  likes: 2914,
  reposts: 203,
  genre: 'Ambient',
  postedAt: '2 hours ago',
  description:
      'Записано на Неве в апреле: гидрофон, виолончель и труба Кости Ланге. '
      'Весь лёд настоящий.',
);
final kite = _track('kite', 'Kite', 'Jun Arai', '2:58', plays: 92000);
final halogen = _track('hal', 'Halogen', 'Ines Okafor', '3:27', plays: 1200000);
final draught = _track('skv', 'Сквозняк', 'Лида Ор', '3:33', genre: 'Ambient');
final sixteen = _track(
  'six',
  'Sixteen Windows',
  'Marta Quill',
  '4:44',
  plays: 210000,
  genre: 'Dub techno',
);
final rinse = _track(
  'rin',
  'Rinse Set, 14 March',
  'Halla b2b Orr',
  '58:20',
  plays: 17000,
  genre: 'Breaks',
);
final overpass = _track(
  'ovr',
  'Overpass',
  'Low Relief',
  '7:05',
  plays: 66000,
  genre: 'Dub techno',
);
final prospekt = _track(
  'pro',
  'Проспект',
  'Дом 19',
  '3:49',
  plays: 129000,
  genre: 'Indie',
);
final dontCall = _track(
  'nez',
  'Не звони',
  'тёплый ток',
  '3:16',
  plays: 8410,
  genre: 'Indie',
);
final brokenLift = _track(
  'dub',
  'Dub for a Broken Lift',
  'Basement Tariq',
  '5:49',
  plays: 54000,
  genre: 'Dub techno',
);
final nightBus = _track(
  'kva',
  '(FREE DL) DJ SLON x MC Ветка - ночной автобус [VIP mix]',
  'slon.wav',
  '5:11',
  plays: 2304,
  genre: 'Breaks',
);
final thirdFloor = _track(
  'dem',
  'Третий этаж (demo)',
  'муха',
  '2:41',
  plays: 911,
  genre: 'Indie',
);
final softMachines = _track(
  'soft',
  'Soft Machines, Hard Floors',
  'Palmares Kid',
  '6:38',
  plays: 77000,
);

/// In the order they were liked, with the days since.
final _liked = [
  (ledokhod, 0),
  (kite, 0),
  (halogen, 1),
  (draught, 3),
  (sixteen, 5),
  (rinse, 9),
  (overpass, 11),
  (prospekt, 14),
  (dontCall, 21),
  (brokenLift, 25),
  (nightBus, 32),
  (thirdFloor, 36),
  (softMachines, 42),
  for (final (i, track) in _moreBySonya.indexed) (track, 44 + i * 2),
];

const _likesCount = 412;

final _moreBySonya = [
  for (final (cover, title, length) in [
    ('skv', 'Полынья', '5:36'),
    ('nez', 'Тонкий лёд', '3:08'),
    ('pro', 'Март, плюс два', '4:51'),
  ])
    _track(cover, title, 'Соня Верт', length, id: 'sonya-$cover'),
];

Collection _playlist(String cover, String title, int tracks) => Collection(
  id: 'playlist-$cover',
  title: title,
  subtitle: 'Kira',
  kind: CollectionKind.playlist,
  trackCount: tracks,
  coverUrl: coverUrl(cover),
);

final nightTrains = _playlist('ovr', 'Ночные поезда', 10);
final _playlists = [
  nightTrains,
  _playlist('dem', 'For the long drive', 61),
  _playlist('dub', 'Drums only', 18),
  _playlist('skv', 'Неделя без слов', 33),
  _playlist('kva', 'Kitchen, loud', 40),
];

final nightTrainTracks = [
  overpass,
  ledokhod,
  sixteen,
  dontCall,
  draught,
  prospekt,
  halogen,
  thirdFloor,
  brokenLift,
  rinse,
];

/// What My wave adds behind the playlist.
final waveTail = [softMachines, nightBus, kite];

const _artistCovers = {
  'Соня Верт': 'led',
  'Marta Quill': 'six',
  'Jun Arai': 'kite',
  'Дом 19': 'pro',
  'Low Relief': 'ovr',
  'Ines Okafor': 'hal',
  'Лида Ор': 'skv',
};

FeedPost _post(Track track, String when, {String? by, String cover = ''}) =>
    FeedPost(
      id: 'post-${track.id}-$when',
      actor: by ?? track.artist,
      actorPermalink: by == null ? track.artistPermalink : 'artist-$cover',
      action: by == null ? FeedAction.posted : FeedAction.reposted,
      timeAgo: when,
      track: track,
      tag: track.genre,
    );

/// Answers every page with the scene above.
class ReadmeApi extends MockSoundcloudApi {
  const ReadmeApi();

  static List<Track> _likes() {
    final now = DateTime.now();
    return [
      for (var i = 0; i < _likesCount; i++)
        () {
          final (track, days) = _liked[i % _liked.length];
          final round = i ~/ _liked.length;
          final at = now.subtract(Duration(days: days + round * 50));
          return round == 0
              ? track.copyWith(likedAt: at)
              : _again(track, round).copyWith(likedAt: at);
        }(),
    ];
  }

  /// Another track by the same artist, as far as counts are concerned.
  static Track _again(Track track, int number) => Track(
    id: '${track.id}-$number',
    title: track.title,
    artist: track.artist,
    artistPermalink: track.artistPermalink,
    durationMs: track.durationMs,
    likes: track.likes,
    reposts: track.reposts,
    plays: track.plays,
    genre: track.genre,
    coverUrl: track.coverUrl,
    waveform: track.waveform,
  );

  @override
  Future<RailData> rail() async => (
    me: const Artist(
      id: 'me',
      handle: 'kira',
      name: 'Kira',
      followers: 10,
      likesCount: _likesCount,
      playlistCount: 17,
      followingsCount: 96,
    ),
    likes: [for (final (track, _) in _liked) track],
    history: nightTrainTracks,
  );

  @override
  Future<HomeData> home() async => (
    stream: [ledokhod, thirdFloor, nightBus, sixteen, draught, softMachines],
    shelves: [
      (
        title: 'Mixed for you',
        items: [
          for (final (cover, title) in [
            ('kva', 'Kitchen, loud'),
            ('dem', 'For the long drive'),
            ('skv', 'Неделя без слов'),
            ('ovr', 'Ночные поезда'),
            ('dub', 'Drums only'),
          ])
            _playlist(cover, title, 20),
        ],
      ),
    ],
    trending: <Track>[],
  );

  @override
  Future<LibraryData> library() async => (
    recentlyPlayed: [
      for (final track in [
        sixteen,
        overpass,
        kite,
        brokenLift,
        draught,
        dontCall,
      ])
        Collection(
          id: track.id,
          title: track.title,
          subtitle: track.artist,
          kind: CollectionKind.playlist,
          target: CollectionTarget.track,
          coverUrl: track.coverUrl,
        ),
    ],
    likes: <Collection>[],
    playlists: _playlists,
    likedPlaylists: <Collection>[],
    albums: <Collection>[],
    following: [
      for (final MapEntry(key: name, value: cover) in _artistCovers.entries)
        Collection(
          id: 'artist-$cover',
          title: name,
          subtitle: '',
          kind: CollectionKind.station,
          target: CollectionTarget.artist,
          handle: 'artist-$cover',
          coverUrl: coverUrl(cover),
        ),
    ],
    history: [
      ledokhod,
      halogen,
      prospekt,
      rinse,
      softMachines,
      thirdFloor,
      nightBus,
    ],
  );

  @override
  Future<List<FeedPost>> feed() async => [
    _post(softMachines, '2 hours ago', by: 'Marta Quill', cover: 'six'),
    _post(prospekt, '5 hours ago'),
    _post(ledokhod, '6 hours ago', by: 'Jun Arai', cover: 'kite'),
    _post(overpass, 'yesterday'),
  ];

  @override
  Future<TrackDetail> trackDetail(String id) async => (
    track: ledokhod,
    comments: [
      for (final (i, (author, seconds, text)) in const [
        ('муха', 14, 'это вступление я бы слушала час'),
        ('Jun Arai', 38, 'the ice cracking sample, wow'),
        ('slon.wav', 71, 'бас пошёл'),
        ('Marta Quill', 96, 'here. this chord right here'),
        ('Basement Tariq', 131, 'playing this one out on Friday'),
        ('Ines Okafor', 203, 'the outro deserves its own track'),
      ].indexed)
        Comment(
          id: 'comment-$i',
          author: author,
          timecodeMs: seconds * 1000,
          text: text,
        ),
    ],
    related: [draught, halogen, sixteen, kite, brokenLift, overpass],
    inPlaylists: [nightTrains, _playlists[3]],
  );

  @override
  Future<Artist> artistByHandle(String handle) async => Artist(
    id: handle,
    handle: handle,
    name: ledokhod.artist,
    followers: 18400,
  );

  @override
  Future<List<Track>> artistTracks(String artistId) async => _moreBySonya;

  @override
  Future<PlaylistDetail> playlist(String id) async =>
      (playlist: nightTrains, tracks: nightTrainTracks);

  @override
  Future<List<Track>> allPlaylistTracks(String id) async => nightTrainTracks;

  @override
  Future<List<Track>> relatedTracks(String id) async => [
    kite,
    softMachines,
    nightBus,
  ];

  @override
  Future<SearchResults> search(String query) async => (
    tracks: [brokenLift, overpass],
    artists: const [
      Artist(
        id: 'artist-ovr',
        handle: 'low-relief',
        name: 'Low Relief',
        followers: 5200,
        avatarUrl: 'https://covers.invalid/ovr.jpg',
      ),
    ],
    playlists: [
      const Collection(
        id: 'concrete-hours',
        title: 'Concrete hours',
        subtitle: 'Low Relief',
        kind: CollectionKind.playlist,
        coverUrl: 'https://covers.invalid/hal.jpg',
      ),
    ],
    albums: <Collection>[],
  );

  @override
  Future<({List<Track> tracks, String? nextHref})> likesPage({
    String? nextHref,
    int limit = 50,
  }) async => (tracks: _likes(), nextHref: null);

  @override
  Future<PlaysPage> historyPageWithTime({
    int limit = 50,
    String? nextHref,
  }) async => mockPlaysPage(_plays, limit: limit, nextHref: nextHref);

  /// Four hundred plays over a month, most of them in the evening.
  static final List<TimedPlay> _plays = () {
    final random = Random(19);
    const hours = [
      ...[0, 0, 0, 1, 1, 8, 8, 9, 9, 9, 10, 12, 13, 13, 15, 16, 17],
      ...[18, 18, 19, 19, 19, 20, 20, 20, 20, 21, 21, 21, 21, 21],
      ...[22, 22, 22, 22, 22, 23, 23, 23, 23],
    ];
    final weights = [
      (sixteen, 72),
      (ledokhod, 61),
      (overpass, 50),
      (prospekt, 42),
      (kite, 38),
      (halogen, 31),
      (draught, 27),
      (brokenLift, 24),
      (dontCall, 19),
      (softMachines, 16),
      (thirdFloor, 11),
      (nightBus, 7),
      (rinse, 2),
    ];
    return [
      for (final (track, count) in weights)
        for (var i = 0; i < count; i++)
          (
            track: _again(track, random.nextInt(9)),
            playedAt: DateTime(
              2026,
              11,
              23 + random.nextInt(28),
              hours[random.nextInt(hours.length)],
              random.nextInt(60),
            ),
          ),
    ];
  }();
}

/// Words written for the pictures, a line every five seconds.
class ReadmeLyrics implements LyricsSource {
  const ReadmeLyrics();

  static const _first = Duration(seconds: 55); // not motion
  static const _step = Duration(seconds: 5); // not motion
  static const _lines = [
    'двери закрылись, город поплыл',
    'фонари бегут по мокрому стеклу',
    'я забыла, какой у дома этаж',
    'у водителя играет наш трек',
    '',
    'ночной автобус, не тормози',
    'провези нас мимо рассвета',
    'ночной автобус, не тормози',
    'я ещё не готова к этому дню',
    'кто-то спит, прижавшись к окну',
    'бас гуляет в поручнях',
    'конечная там, где кончится звук',
    'но мы поедем дальше',
    '',
    'ночной автобус, не тормози',
    'провези нас мимо рассвета',
    'ночной автобус, не тормози',
    'я ещё не готова к этому дню',
  ];

  @override
  Future<Lyrics?> find(LyricsKey key) async => Lyrics(
    synced: true,
    lines: [for (final (i, text) in _lines.indexed) _line(text, i)],
  );

  static LyricLine _line(String text, int index) {
    final start = _first + _step * index;
    final end = start + _step * 0.9;
    final pieces = text.isEmpty ? const <String>[] : text.split(' ');
    final words = <LyricWord>[];
    var from = 0;
    for (final (i, piece) in pieces.indexed) {
      words.add(
        LyricWord(
          from: from,
          to: from + piece.length,
          start: start + (end - start) * (i / pieces.length),
          end: start + (end - start) * ((i + 1) / pieces.length),
        ),
      );
      from += piece.length + 1;
    }
    return LyricLine(text, start: start, end: end, words: words);
  }
}
