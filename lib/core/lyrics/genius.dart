import 'package:dio/dio.dart';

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

  static const _timeout = Duration(seconds: 6);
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
    final response = await _dio.get<Object?>(
      _search,
      queryParameters: {'q': searchWords(query)},
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    return _pageOf(response.data, query);
  }

  static Uri? _pageOf(Object? body, LyricsQuery query) {
    if (body case {'response': {'hits': final List<Object?> hits}}) {
      for (final hit in hits) {
        if (hit case {
          'result': {
            'title': final String title,
            'url': final String url,
            'primary_artist': {'name': final String artist},
          },
        } when isSameSong(query, title, artist)) {
          final page = Uri.tryParse(url);
          if (page != null && _isGenius(page)) return page;
        }
      }
      return null;
    }
    throw const FormatException('unexpected genius response');
  }

  static bool _isGenius(Uri page) =>
      page.isScheme('https') &&
      (page.host == 'genius.com' || page.host.endsWith('.genius.com'));
}

/// What to type into a search for the song.
String searchWords(LyricsQuery query) =>
    [?query.artists.firstOrNull, query.title].join(' ');
