import 'package:flutter_test/flutter_test.dart';

import '../support/fake_http.dart';

const _next =
    'https://api-v2.soundcloud.com/users/7/playlist_likes?offset=2&limit=100';
const _first = '/users/7/playlist_likes?limit=100';
const _second = '/users/7/playlist_likes?offset=2&limit=100';

Map<String, Object?> _like(int id, {bool isAlbum = false}) => {
  'created_at': '2026-12-01T00:00:00Z',
  'kind': 'like',
  'playlist': playlistJson(id, isAlbum: isAlbum),
};

Map<String, Object?> _routes([Map<String, Object?> extra = const {}]) => {
  '/me': {'id': 7},
  '/users/7/playlists_without_albums': collectionOf([playlistJson(1)]),
  '/users/7/albums': collectionOf([playlistJson(2, isAlbum: true)]),
  _first: collectionOf([
    _like(3),
    _like(4, isAlbum: true),
    _like(2, isAlbum: true),
    {'kind': 'like'},
  ], next: _next),
  _second: collectionOf([_like(5), _like(6, isAlbum: true), _like(1)]),
  ...extra,
};

Iterable<String> _ids(Iterable<dynamic> items) => [
  for (final item in items) item.id as String,
];

void main() {
  test('joins the pages, splits albums and drops repeats', () async {
    final library = await fakeApi(FakeHttp(_routes()), authed: true).library();

    expect(_ids(library.playlists), ['1']);
    expect(_ids(library.likedPlaylists), ['3', '5']);
    expect(_ids(library.albums), ['2', '4', '6']);
  });

  test('a failed second page keeps the first', () async {
    final library = await fakeApi(
      FakeHttp(_routes({_second: 429})),
      authed: true,
    ).library();

    expect(_ids(library.likedPlaylists), ['3']);
    expect(_ids(library.albums), ['2', '4']);
  });

  test('a failed first page leaves only your own collections', () async {
    final library = await fakeApi(
      FakeHttp(_routes({_first: 404})),
      authed: true,
    ).library();

    expect(_ids(library.playlists), ['1']);
    expect(library.likedPlaylists, isEmpty);
    expect(_ids(library.albums), ['2']);
  });

  test('stops after ten pages', () async {
    final http = FakeHttp(
      _routes({
        _first: collectionOf([_like(3)], next: _next),
        _second: collectionOf([_like(5)], next: _next),
      }),
    );

    await fakeApi(http, authed: true).library();

    expect(http.paths.where((p) => p == '/users/7/playlist_likes').length, 10);
  });

  test('signed out: empty lists and no personal or search calls', () async {
    final http = FakeHttp(_routes());

    final library = await fakeApi(http).library();

    expect(library.playlists, isEmpty);
    expect(library.likedPlaylists, isEmpty);
    expect(library.albums, isEmpty);
    expect(http.paths.where((p) => p.contains('playlist_likes')), isEmpty);
    expect(http.paths.where((p) => p.startsWith('/search/')), isEmpty);
  });

  test('signed in: the library never searches', () async {
    final http = FakeHttp(_routes());

    await fakeApi(http, authed: true).library();

    expect(http.paths.where((p) => p.startsWith('/search/')), isEmpty);
  });
}
