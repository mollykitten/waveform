import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/core/lyrics/lrclib_client.dart';
import 'package:waveform_app/core/lyrics/lyrics_provider.dart';
import 'package:waveform_app/core/lyrics/mock_lyrics.dart';

import '../../support/fake_http.dart';

const path = '/api/search';

LyricsKey key(String title, {String artist = 'A'}) =>
    LyricsKey(id: '1', title: title, artist: artist, durationMs: 200000);

Map<String, Object?> answer({bool synced = false}) => {
  'trackName': 'one two three',
  'artistName': 'A',
  'duration': 200.0,
  'plainLyrics': 'made up line',
  if (synced) 'syncedLyrics': '[00:01.00]made up line',
};

LrclibLyrics client(FakeHttp http) =>
    LrclibLyrics(Dio()..httpClientAdapter = http);

void main() {
  const first = '$path?track_name=one two three&artist_name=A';
  const second = '$path?q=one two three';

  test('stops at the first timed hit and sends only the names', () async {
    final http = FakeHttp({
      first: [answer(synced: true)],
    });

    final lyrics = await client(http).find(key('one two three'));

    expect(lyrics!.synced, isTrue);
    expect(http.requests.single.queryParameters, {
      'track_name': 'one two three',
      'artist_name': 'A',
    });
  });

  test('keeps plain words while looking for timed ones', () async {
    final http = FakeHttp({
      first: [answer()],
      second: [answer(synced: true)],
    });

    final lyrics = await client(http).find(key('one two three'));

    expect(lyrics!.synced, isTrue);
    expect(http.requests, hasLength(2));
  });

  test('asks at most three artists and then by title', () async {
    final http = FakeHttp({path: <Object>[]});

    final lyrics = await client(
      http,
    ).find(key('B & C & D - one two three', artist: 'E'));

    expect(lyrics, isNull);
    expect(http.requests, hasLength(4));
    expect(http.requests.last.queryParameters, {'q': 'one two three'});
  });

  test('asks for a Cyrillic artist in Latin letters too', () async {
    final http = FakeHttp({
      '$path?track_name=Song&artist_name=фортуна⋆812': <Object>[],
      '$path?track_name=Song&artist_name=фортуна 812': <Object>[],
      '$path?track_name=Song&artist_name=fortuna 812': [
        {
          'trackName': 'Song',
          'artistName': 'FORTUNA 812',
          'duration': 200.0,
          'syncedLyrics': '[00:01.00]made up line',
        },
      ],
    });

    final lyrics = await client(
      http,
    ).find(key('Song (prod. x)', artist: 'фортуна⋆812'));

    expect(lyrics!.synced, isTrue);
    expect(http.requests, hasLength(2));
  });

  test('does not ask about a track without words', () async {
    final http = FakeHttp({});

    expect(await client(http).find(key('x type beat')), isNull);
    expect(http.requests, isEmpty);
  });

  test('throws on a failed or odd answer', () async {
    for (final body in <Object>[
      429,
      500,
      {'code': 1},
    ]) {
      final lookup = client(FakeHttp({path: body})).find(key('Song'));

      await expectLater(lookup, throwsException, reason: '$body');
    }
  });

  test('returns plain words found before a failure', () async {
    final http = FakeHttp({
      first: [answer()],
      second: 503,
    });

    final lyrics = await client(http).find(key('one two three'));

    expect(lyrics!.synced, isFalse);
  });

  test('provider fails once, without a retry', () async {
    final http = FakeHttp({path: 500});
    final container = ProviderContainer(
      overrides: [
        talkerProvider.overrideWithValue(
          Talker(settings: TalkerSettings(useConsoleLogs: false)),
        ),
        lyricsSourceProvider.overrideWithValue(client(http)),
      ],
    );
    addTearDown(container.dispose);
    final provider = lyricsProvider(key('Song'));
    container.listen(provider, (_, _) {}, onError: (_, _) {});

    await expectLater(container.read(provider.future), throwsA(anything));
    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(http.requests, hasLength(1));
    expect(container.read(provider).hasError, isTrue);
  });

  test('mock words cover the track, with a pause', () async {
    final lyrics = (await const MockLyrics().find(key('Song')))!;

    expect(lyrics.lines.length, inInclusiveRange(14, 18));
    expect(lyrics.lines.where((l) => l.isBreak), hasLength(1));
    expect(lyrics.lines.last.end!.inSeconds, greaterThan(170));
    expect(lyrics.lines.last.end!.inSeconds, lessThanOrEqualTo(200));
    for (final line in lyrics.lines.where((l) => !l.isBreak)) {
      expect(
        line.words.map((w) => line.text.substring(w.from, w.to)).join(' '),
        line.text,
      );
    }
  });
}
