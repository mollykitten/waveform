import '../../core/lyrics/lyrics_query.dart';
import '../../shared/models/track.dart';

/// The Genius search for [track], without the noise of its SoundCloud name.
String geniusSearchUrl(Track track) {
  final name = parseTrackName(track.title, track.artist);
  final words = [?name.artists.firstOrNull, name.title].join(' ');
  return Uri.https('genius.com', '/search', {'q': words}).toString();
}
