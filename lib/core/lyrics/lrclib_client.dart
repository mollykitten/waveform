import 'dart:convert';
import 'dart:isolate';

import 'package:dio/dio.dart';

import 'lyrics.dart';
import 'lyrics_key.dart';
import 'lyrics_match.dart';
import 'lyrics_query.dart';
import 'spelling.dart';

export 'lyrics_key.dart';

/// Where the words of a track come from.
abstract interface class LyricsSource {
  /// Null when there is nothing for this track. Throws when the service could
  /// not be asked.
  Future<Lyrics?> find(LyricsKey key);
}

/// The open lyrics database at lrclib.net. Only a title and an artist name
/// are ever sent.
class LrclibLyrics implements LyricsSource {
  LrclibLyrics(this._dio) {
    _dio.options
      ..connectTimeout = _timeout
      ..receiveTimeout = _timeout;
  }

  static const _timeout = Duration(seconds: 10);
  static const _search = 'https://lrclib.net/api/search';
  static const _maxArtists = 3;

  final Dio _dio;

  @override
  Future<Lyrics?> find(LyricsKey key) async {
    final query = parseTrackName(
      key.title,
      key.artist,
      durationMs: key.durationMs,
    );
    if (query.skip || query.title.isEmpty) return null;

    LyricsMatch? best;
    for (final parameters in _requests(query)) {
      try {
        final body = await _get(parameters);
        final match = await _matchApart(body, query, key.durationMs);
        if (match != null && match.beats(best)) best = match;
      } catch (_) {
        if (best == null) rethrow;
        break;
      }
      if (best?.timed ?? false) break;
    }
    return best?.lyrics;
  }

  Iterable<Map<String, String>> _requests(LyricsQuery query) {
    // A search for a producer's name in brackets finds nothing.
    final title = withoutBrackets(query.title);
    return [
      for (final artist in query.artists.take(_maxArtists)) ...[
        {'track_name': title, 'artist_name': artist},
        // The search doesn't know that both spellings are one artist.
        if (latinSpelling(artist) case final latin?)
          {'track_name': title, 'artist_name': latin},
      ],
      if (searchTokens(title).length >= 3) {'q': title},
    ];
  }

  Future<String> _get(Map<String, String> parameters) async {
    final response = await _dio.get<String>(
      _search,
      queryParameters: parameters,
      options: Options(responseType: ResponseType.plain),
    );
    return response.data ?? '';
  }
}

/// A top-level function, so the closure sent to the isolate holds no client.
Future<LyricsMatch?> _matchApart(
  String body,
  LyricsQuery query,
  int durationMs,
) => Isolate.run(() => bestMatch(query, _hits(body), durationMs));

List<LrclibHit> _hits(String body) {
  Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException {
    // Its message would carry the response body into the log.
    json = null;
  }
  if (json is! List) {
    throw const FormatException('unexpected lrclib response');
  }
  return [
    for (final item in json)
      if (item is Map) LrclibHit.fromJson(item),
  ];
}
