import 'package:flutter_test/flutter_test.dart';

import '../support/fake_http.dart';

const _shelfTitle = 'selection';

Map<String, Object?> _routes([Map<String, Object?> extra = const {}]) => {
  '/me': {'id': 7},
  '/stream': collectionOf(const []),
  '/mixed-selections': collectionOf([
    {
      'title': _shelfTitle,
      'items': collectionOf([playlistJson(3)]),
    },
  ]),
  '/charts': collectionOf([
    {'score': 2, 'track': trackJson(11)},
    {'score': 1, 'track': trackJson(10)},
    {'score': 0},
  ]),
  ...extra,
};

void main() {
  test('signed out: the chart comes in order', () async {
    final http = FakeHttp(_routes());

    final home = await fakeApi(http).home();

    expect(home.trending.map((t) => t.id), ['11', '10']);
    final chart = http.requests.singleWhere((u) => u.path == '/charts');
    expect(chart.queryParameters['kind'], 'trending');
    expect(chart.queryParameters['genre'], 'soundcloud:genres:all-music');
    expect(chart.queryParameters['limit'], '20');
  });

  test('signed in: the chart is not requested', () async {
    final http = FakeHttp(_routes());

    final home = await fakeApi(http, authed: true).home();

    expect(home.trending, isEmpty);
    expect(http.paths, isNot(contains('/charts')));
  });

  for (final status in [404, 429]) {
    test('a $status on the chart leaves the shelves', () async {
      final http = FakeHttp(_routes({'/charts': status}));

      final home = await fakeApi(http).home();

      expect(home.trending, isEmpty);
      expect(home.shelves.map((s) => s.title), [_shelfTitle]);
    });
  }
}
