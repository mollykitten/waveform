import 'dart:convert';
import 'dart:isolate';

import 'package:dio/dio.dart';

import 'genius_page.dart';
import 'letters.dart';
import 'lyrics.dart';
import 'lyrics_key.dart';
import 'lyrics_match.dart';
import 'lyrics_query.dart';

/// Client access token of the official Genius API. It comes from
/// `--dart-define=GENIUS_ACCESS_TOKEN=…` and is never kept in the source.
/// Without it nothing is asked and the app only links to a Genius search.
///
/// A token is made at https://genius.com/api-clients.
const geniusAccessToken = String.fromEnvironment('GENIUS_ACCESS_TOKEN');

/// Finds the page of a song through the official API. The API gives no lyrics,
/// so the page itself is what the listener gets to see.
class GeniusPages {
  GeniusPages(this._dio, {required this.token}) {
    _dio.options
      ..connectTimeout = _timeout
      ..receiveTimeout = _timeout;
  }

  static const _timeout = Duration(seconds: 10);
  static const _maxSearches = 2;
  static const _userAgent = 'Waveform (desktop music player)';
  static const _search = 'https://api.genius.com/search';

  final Dio _dio;
  final String token;

  /// Null when there is no token or no such song. Throws when Genius could not
  /// be asked.
  Future<Uri?> find(LyricsKey key) async {
    final query = parseTrackName(
      key.title,
      key.artist,
      durationMs: key.durationMs,
    );
    if (token.isEmpty || query.skip || query.title.isEmpty) return null;
    for (final words in searchWords(query).take(_maxSearches)) {
      final response = await _dio.get<String>(
        _search,
        queryParameters: {'q': words},
        options: Options(
          // Genius calls a repeated answer HTML, and dio would not decode it.
          responseType: ResponseType.plain,
          headers: {'Authorization': 'Bearer $token'},
        ),
      );
      final body = _decode(response.data ?? '');
      final page = _pageOf(body, query) ?? _pageOf(body, query, loose: true);
      if (page != null) return page;
    }
    return null;
  }

  /// The words on [page]. Throws when Genius doesn't give the page, which it
  /// may do with a check for robots: that is for the user to pass, in a window.
  Future<Lyrics?> read(Uri page) async {
    final response = await _dio.getUri<String>(
      page,
      options: Options(
        responseType: ResponseType.plain,
        headers: {'User-Agent': _userAgent},
      ),
    );
    return _parseApart(response.data ?? '', page);
  }

  /// Off the UI thread: a page is some 300 KB. Static, to send nothing else.
  static Future<Lyrics?> _parseApart(String body, Uri page) =>
      Isolate.run(() => parseGeniusPage(body, page));

  static Object? _decode(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      // Its message would carry the response body into the log.
      return null;
    }
  }

  static Uri? _pageOf(Object? body, LyricsQuery query, {bool loose = false}) {
    if (body case {'response': {'hits': final List<Object?> hits}}) {
      for (final hit in hits) {
        if (hit case {
          'result':
              {
                'title': final String title,
                'url': final String url,
                'primary_artist': {'name': final String artist},
              } &&
              final song,
        } when _hasLyrics(song) && _isBy(query, title, artist, song, loose)) {
          final page = Uri.tryParse(url);
          if (page != null && _isGenius(page)) return page;
        }
      }
      return null;
    }
    throw const FormatException('unexpected genius response');
  }

  /// A page can exist before its words do, for a song that isn't out yet.
  static bool _hasLyrics(Map<Object?, Object?> song) =>
      const {null, 'complete'}.contains(song['lyrics_state']);

  /// The track may be on the page of the other artist of a collaboration.
  static bool _isBy(
    LyricsQuery query,
    String title,
    String artist,
    Map<Object?, Object?> song,
    bool loose,
  ) => [artist, song['artist_names']].whereType<String>().any(
    (names) => isSameSong(
      query,
      _untranslated(title),
      _untranslated(names),
      loose: loose,
    ),
  );

  /// Genius adds a translation or a Latin spelling to names in other scripts:
  /// `попал (I'm screwed)`.
  static String _untranslated(String name) =>
      name.replaceAllMapped(_translation, (match) => match.group(1)!);

  static final _translation = RegExp(
    '([$notLatin][^$latin()]*)'
    r'\((?![fF][tT]\.|[fF][eE][aA][tT])[^()\u0400-\u052F]*\)',
    unicode: true,
  );

  static bool _isGenius(Uri page) =>
      page.isScheme('https') &&
      (page.host == 'genius.com' || page.host.endsWith('.genius.com'));
}

/// What to type into a search for the song, the likeliest first. One artist at
/// a time: a list of them finds nothing.
List<String> searchWords(LyricsQuery query) {
  final title = withoutBrackets(query.title);
  final people = {for (final name in query.artists) ...splitArtists(name)};
  return people.isEmpty ? [title] : [for (final name in people) '$name $title'];
}
