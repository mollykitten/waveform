import 'package:flutter_test/flutter_test.dart';

import '../support/fake_http.dart';

const _top = '/users/5/toptracks';
const _uploads = '/users/5/tracks';

void main() {
  test('the author alone takes one request', () async {
    final http = FakeHttp({'/resolve': userJson(5)});

    final artist = await fakeApi(http).artistByHandle('user5');

    expect((artist.id, artist.handle), ('5', 'user5'));
    expect(http.paths, ['/resolve']);
  });

  test('their tracks are the popular ones', () async {
    final http = FakeHttp({
      _top: collectionOf([trackJson(1), trackJson(2)]),
    });

    final tracks = await fakeApi(http).artistTracks('5');

    expect(tracks.map((track) => track.id), ['1', '2']);
    expect(http.paths, [_top]);
  });

  for (final (what, top) in [('are none', collectionOf([])), ('fail', 500)]) {
    test('the latest ones when those $what', () async {
      final http = FakeHttp({
        _top: top,
        _uploads: collectionOf([trackJson(3)]),
      });

      final tracks = await fakeApi(http).artistTracks('5');

      expect(tracks.map((track) => track.id), ['3']);
    });
  }
}
