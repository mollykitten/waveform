import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/feeds.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/shared/models/feed_post.dart';

import '../support/fake_http.dart';

Object? _offline() => throw const SocketException('offline');

/// Answers [body] once it was asked [failures] times in vain.
Object? Function() _after(int failures, Object? body) {
  var asked = 0;
  return () => asked++ < failures ? 503 : body;
}

/// Sixty tracks of which only the first ten are filled in.
final _tracks = [
  for (var id = 1; id <= 60; id++) id <= 10 ? trackJson(id) : {'id': id},
];

Map<String, Object?> _playlist(
  Object? Function() rest, {
  String path = '/playlists/5',
}) => {
  path: {...playlistJson(5), 'tracks': _tracks},
  '/tracks': rest,
};

final _rest = [for (var id = 11; id <= 60; id++) trackJson(id)];

class _Offline extends MockSoundcloudApi {
  int calls = 0;

  @override
  Future<List<FeedPost>> feed() {
    calls++;
    throw const SocketException('offline');
  }

  @override
  Future<LibraryData> library() {
    calls++;
    throw const SocketException('offline');
  }
}

void main() {
  group('the play history', () {
    const path = '/me/play-history/tracks';

    test('says that it could not be read', () async {
      final api = fakeApi(FakeHttp({path: 503}), authed: true);

      await expectLater(api.recentPlaysPage(), throwsA(isA<Exception>()));
      await expectLater(api.historyPageWithTime(), throwsA(isA<Exception>()));
      expect(await api.historyPage(), isEmpty);
    });

    test('says that titles could not be read', () async {
      final api = fakeApi(FakeHttp({'/tracks': 503}));

      await expectLater(api.allTracksByIds(['1']), throwsA(isA<Exception>()));
      expect(await api.tracksByIds(['1']), isEmpty);
    });

    test('comes with the time of every play', () async {
      final api = fakeApi(
        FakeHttp({
          path: {
            'collection': [
              {'played_at': 1000, 'track': trackJson(1)},
            ],
          },
        }),
        authed: true,
      );

      final plays = (await api.recentPlaysPage()).plays;

      expect(plays.single.track.id, '1');
      expect(plays.single.playedAt?.millisecondsSinceEpoch, 1000);
    });

    test('goes on by the link, not by an offset', () async {
      const link = 'https://api-v2.soundcloud.com$path?offset=1700,x&limit=50';
      final http = FakeHttp({
        path: collectionOf([
          {'played_at': 1000, 'track': trackJson(1)},
        ], next: link),
      });
      final api = fakeApi(http, authed: true);

      final first = await api.recentPlaysPage();
      await api.recentPlaysPage(nextHref: first.nextHref);

      expect(first.nextHref, link);
      expect(
        [for (final uri in http.requests) uri.queryParameters['offset']],
        [null, '1700,x'],
      );
    });
  });

  group('a long playlist', () {
    test('asks again for a batch that failed', () async {
      final http = FakeHttp(_playlist(_after(1, _rest)));

      final tracks = await fakeApi(http).allPlaylistTracks('5');

      expect(tracks.map((track) => track.id), [
        for (var id = 1; id <= 60; id++) '$id',
      ]);
    });

    test('fails when the batch fails twice', () async {
      final http = FakeHttp(_playlist(_after(2, _rest)));

      await expectLater(
        fakeApi(http).allPlaylistTracks('5'),
        throwsA(isA<Exception>()),
      );
      expect(http.paths.where((path) => path == '/tracks'), hasLength(2));
    });

    test('made by SoundCloud opens with what there is and says how many '
        'there should be', () async {
      const id = 'soundcloud:system-playlists:x:1';
      final http = FakeHttp(
        _playlist(() => 503, path: '/system-playlists/$id'),
      );

      final detail = await fakeApi(http).playlist(id);

      expect(detail.tracks, hasLength(10));
      expect(detail.playlist.trackCount, 60);
    });
  });

  group('the feed', () {
    for (final (what, answer) in <(String, Object? Function())>[
      ('no connection', _offline),
      ('a server error', () => 500),
    ]) {
      test('$what is not an empty feed', () async {
        final api = fakeApi(FakeHttp({'/stream': answer}), authed: true);

        await expectLater(api.feed(), throwsA(isA<Exception>()));
      });
    }

    test('is empty when signed out', () async {
      expect(await fakeApi(FakeHttp({'/stream': _offline})).feed(), isEmpty);
    });
  });

  group('the library', () {
    const sections = [
      '/users/7/track_likes',
      '/users/7/playlists_without_albums',
      '/users/7/albums',
      '/users/7/playlist_likes',
      '/users/7/followings',
      '/me/play-history/tracks',
    ];
    Map<String, Object?> routes() => {
      '/me': {'id': 7},
      for (final section in sections) section: collectionOf(const []),
    };

    for (final path in ['/me', ...sections]) {
      test('fails when $path cannot be reached', () async {
        final http = FakeHttp({...routes(), path: _offline});

        await expectLater(
          fakeApi(http, authed: true).library(),
          throwsA(anything),
        );
      });
    }

    test('goes without a section SoundCloud does not have', () async {
      final http = FakeHttp({...routes(), '/users/7/albums': 404});

      final library = await fakeApi(http, authed: true).library();

      expect(library.albums, isEmpty);
    });
  });

  test('the screens hear of a failure at once', () async {
    final api = _Offline();
    final container = ProviderContainer(
      overrides: [soundcloudApiProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    container
      ..listen(feedProvider, (_, _) {})
      ..listen(libraryProvider, (_, _) {});

    await pumpEventQueue();

    final feed = container.read(feedProvider);
    final library = container.read(libraryProvider);
    expect((feed.hasError, feed.isLoading), (true, false));
    expect((library.hasError, library.isLoading), (true, false));
    expect(api.calls, 2);
  });
}
