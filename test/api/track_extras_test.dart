import 'package:flutter_test/flutter_test.dart';

import '../support/fake_http.dart';

Map<String, Object?> _liked(int id, Object? createdAt) => {
  'created_at': createdAt,
  'track': trackJson(id),
};

Map<String, Object?> _trackRoutes([Map<String, Object?> extra = const {}]) => {
  '/tracks/1': trackJson(1),
  '/tracks/1/albums': collectionOf([playlistJson(2, isAlbum: true)]),
  '/tracks/1/playlists_without_albums': collectionOf([playlistJson(3)]),
  ...extra,
};

Map<String, Object?> _searchRoutes([Map<String, Object?> extra = const {}]) => {
  '/search/tracks': collectionOf([trackJson(1)]),
  '/search/users': collectionOf([userJson(2)]),
  '/search/playlists': collectionOf([playlistJson(3)]),
  '/search/albums': collectionOf([playlistJson(4, isAlbum: true)]),
  ...extra,
};

void main() {
  final likedAt = DateTime.utc(2026, 12, 9, 21, 20, 57);

  test('likesPage keeps the like date', () async {
    final http = FakeHttp({
      '/me': {'id': 7},
      '/users/7/track_likes': collectionOf([
        _liked(1, '2026-12-09T21:20:57Z'),
        _liked(2, 'yesterday'),
        // Without a wrapper created_at is the upload date, not a like.
        {...trackJson(3), 'created_at': '2020-01-01T00:00:00Z'},
      ]),
    });

    final page = await fakeApi(http, authed: true).likesPage();

    expect(page.tracks.map((t) => t.likedAt), [likedAt, null, null]);
    expect(page.tracks.first.copyWith(waveform: [1]).likedAt, likedAt);
  });

  test('the rail preview keeps the like date', () async {
    final http = FakeHttp({
      '/me': {'id': 7},
      '/users/7/track_likes': collectionOf([_liked(1, '2026-12-09T21:20:57Z')]),
    });

    final rail = await fakeApi(http, authed: true).rail();

    expect(rail.likes.single.likedAt, likedAt);
  });

  test('albums containing the track come before playlists', () async {
    final http = FakeHttp(_trackRoutes());

    final detail = await fakeApi(http).trackDetail('1');

    expect(detail.inPlaylists.map((c) => c.id), ['2', '3']);
    final limits = http.requests
        .where((u) => u.path.startsWith('/tracks/1/'))
        .where((u) => u.path.contains('album'))
        .map((u) => u.queryParameters['limit']);
    expect(limits, ['10', '10']);
  });

  test(
    'a failed containing-set request keeps the other and the track',
    () async {
      final http = FakeHttp(
        _trackRoutes({'/tracks/1/playlists_without_albums': 404}),
      );

      final detail = await fakeApi(http).trackDetail('1');

      expect(detail.track.id, '1');
      expect(detail.inPlaylists.map((c) => c.id), ['2']);
    },
  );

  test('search returns albums', () async {
    final http = FakeHttp(_searchRoutes());

    final results = await fakeApi(http).search('x');

    expect(results.albums.map((c) => c.id), ['4']);
    final albums = http.requests.singleWhere((u) => u.path == '/search/albums');
    expect(albums.queryParameters['q'], 'x');
    expect(albums.queryParameters['limit'], '15');
  });

  test('a failed album search keeps the rest', () async {
    final http = FakeHttp(_searchRoutes({'/search/albums': 404}));

    final results = await fakeApi(http).search('x');

    expect(results.albums, isEmpty);
    expect(results.tracks, hasLength(1));
    expect(results.playlists, hasLength(1));
  });
}
