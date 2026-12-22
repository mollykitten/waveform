import 'package:flutter_test/flutter_test.dart';

import '../support/fake_http.dart';

Map<String, Object?> _routes([Map<String, Object?> extra = const {}]) => {
  '/resolve': userJson(5, description: 'two\nlines'),
  '/users/5/tracks': collectionOf([trackJson(1)]),
  ...extra,
};

void main() {
  test('popular keeps the answer order and stops at ten', () async {
    final http = FakeHttp(
      _routes({
        '/users/5/toptracks': collectionOf([
          for (var id = 30; id > 0; id--) trackJson(id),
        ]),
      }),
    );

    final profile = await fakeApi(http).artistProfile('user5');

    expect(profile.popular.map((t) => t.id), [
      for (var id = 30; id > 20; id--) '$id',
    ]);
  });

  test('parses the bio, similar artists and web links', () async {
    final http = FakeHttp(
      _routes({
        '/users/5/relatedartists': collectionOf([userJson(8), userJson(9)]),
        '/users/soundcloud:users:5/web-profiles': [
          {'network': 'personal', 'title': 'site', 'url': 'https://a.example'},
          {'network': 'instagram', 'title': '', 'url': 'http://b.example'},
          {'network': 'personal', 'title': 'x', 'url': 'javascript:alert(1)'},
          {'network': 'personal', 'title': 'y', 'url': 'file:///etc/passwd'},
        ],
      }),
    );

    final profile = await fakeApi(http).artistProfile('user5');

    expect(profile.artist.description, 'two\nlines');
    expect(profile.similar.map((a) => a.handle), ['user8', 'user9']);
    expect(profile.links, [
      (title: 'site', url: 'https://a.example'),
      (title: 'instagram', url: 'http://b.example'),
    ]);
  });

  for (final status in [404, 429]) {
    test('a $status on the optional sections keeps the profile', () async {
      final http = FakeHttp(
        _routes({
          '/users/5/toptracks': status,
          '/users/5/relatedartists': status,
          '/users/soundcloud:users:5/web-profiles': status,
        }),
      );

      final profile = await fakeApi(http).artistProfile('user5');

      expect(profile.tracks.map((t) => t.id), ['1']);
      expect(profile.popular, isEmpty);
      expect(profile.similar, isEmpty);
      expect(profile.links, isEmpty);
    });
  }
}
