import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/lyrics/genius.dart';
import 'package:waveform_app/core/lyrics/lyrics_key.dart';

class _Server implements HttpClientAdapter {
  _Server(this.body);
  final Object? body;
  final asked = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? _,
    Future<void>? _,
  ) async {
    asked.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _hit(
  String title,
  String artist, {
  String url = 'https://genius.com/right',
  String? everyone,
  String? state,
}) => {
  'type': 'song',
  'result': {
    'title': title,
    'url': url,
    'primary_artist': {'name': artist},
    'artist_names': ?everyone,
    'lyrics_state': ?state,
  },
};

void main() {
  Future<(Uri?, _Server)> find(
    List<Object?> hits, {
    String title = 'A Song (prod. X)',
    String token = 'test',
  }) async {
    final server = _Server({
      'response': {'hits': hits},
    });
    final pages = GeniusPages(Dio()..httpClientAdapter = server, token: token);
    final page = await pages.find(
      LyricsKey(id: '1', title: title, artist: 'Someone', durationMs: 200000),
    );
    return (page, server);
  }

  test('finds the page of the very song', () async {
    final (page, server) = await find([
      _hit('Another Song', 'Someone', url: 'https://genius.com/other'),
      _hit('A Song', 'Someone Else', url: 'https://genius.com/stranger'),
      _hit('A Song (Remix)', 'Someone', url: 'https://genius.com/remix'),
      _hit('A Song', 'Someone'),
    ]);
    expect(page, Uri.parse('https://genius.com/right'));
    final request = server.asked.single;
    expect(request.uri.host, 'api.genius.com');
    expect(request.uri.queryParameters, {'q': 'Someone A Song'});
    expect(request.headers['Authorization'], 'Bearer test');
  });

  test('a slowed version has the words of the original', () async {
    final (page, _) = await find([
      _hit('A Song', 'Someone'),
    ], title: 'A Song (slowed)');
    expect(page, isNotNull);
  });

  test('finds a collaboration under the other artist', () async {
    for (final everyone in ['Other & Someone', 'Other (Ft. Guest & Someone)']) {
      final (page, _) = await find([
        _hit('A Song', 'Other', everyone: everyone),
      ]);
      expect(page, isNotNull, reason: everyone);
    }
  });

  test('sees through the translations Genius adds', () async {
    for (final (title, artist) in [
      ('песня (A Song)', 'Someone'),
      ('песня', 'кто-то (someone else), Someone & Other'),
      ('песня (A Song)', 'кто-то (who) (Ft. Someone)'),
    ]) {
      final (page, _) = await find([
        _hit(title, 'x', everyone: artist),
      ], title: 'песня');
      expect(page, isNotNull, reason: '$title / $artist');
    }
    final (other, _) = await find([_hit('A Song (Interlude)', 'Someone')]);
    expect(other, isNull);
  });

  test('searches for the guest when the uploader is unknown', () async {
    final (_, server) = await find([], title: 'A Song +Guest');
    expect(
      [for (final request in server.asked) request.uri.queryParameters['q']],
      ['Someone A Song', 'Guest A Song'],
    );
  });

  test('skips a page without words', () async {
    final (page, _) = await find([
      _hit('A Song', 'Someone', state: 'unreleased'),
    ]);
    expect(page, isNull);
  });

  test('skips what it cannot read and links outside Genius', () async {
    final (page, _) = await find([
      null,
      {'result': null},
      _hit('A Song', 'Someone', url: 'https://example.com/x'),
      _hit('A Song', 'Someone', url: 'http://genius.com/x'),
    ]);
    expect(page, isNull);
  });

  test('asks nobody without a token', () async {
    final (page, server) = await find([_hit('A Song', 'Someone')], token: '');
    expect(page, isNull);
    expect(server.asked, isEmpty);
  });

  test('an answer of another shape is an error', () {
    final pages = GeniusPages(
      Dio()..httpClientAdapter = _Server({'meta': 1}),
      token: 'test',
    );
    const key = LyricsKey(id: '1', title: 'a', artist: 'b', durationMs: 1);
    expect(pages.find(key), throwsFormatException);
  });
}
