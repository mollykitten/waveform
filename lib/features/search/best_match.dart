import '../../core/api/soundcloud_api.dart';
import '../../shared/models/artist.dart';
import '../../shared/models/collection.dart';
import '../../shared/models/track.dart';

/// The one result shown large above the others.
sealed class BestMatch {
  const BestMatch();
}

class TrackMatch extends BestMatch {
  const TrackMatch(this.track);
  final Track track;
}

class ArtistMatch extends BestMatch {
  const ArtistMatch(this.artist);
  final Artist artist;
}

/// A playlist or an album.
class CollectionMatch extends BestMatch {
  const CollectionMatch(this.item);
  final Collection item;
}

/// Picks among the first results of each kind the one whose name is closest to
/// [query]. SoundCloud ranks each kind by itself and does not say which kind
/// was meant. With names equally close an artist wins, then a track.
BestMatch? bestMatchOf(SearchResults results, String query) {
  final (:tracks, :artists, :playlists, :albums) = results;
  final candidates = <(int, BestMatch)>[
    if (artists.firstOrNull case final artist?)
      (_closeness(artist.name, '', query), ArtistMatch(artist)),
    if (tracks.firstOrNull case final track?)
      (_closeness(track.title, track.artist, query), TrackMatch(track)),
    for (final item in [?albums.firstOrNull, ?playlists.firstOrNull])
      (_closeness(item.title, item.subtitle, query), CollectionMatch(item)),
  ];
  (int, BestMatch)? best;
  for (final candidate in candidates) {
    if (best == null || candidate.$1 > best.$1) best = candidate;
  }
  // No name looks like the query: the search itself found a track by it.
  if (best?.$1 == 0 && tracks.isNotEmpty) return TrackMatch(tracks.first);
  return best?.$2;
}

/// 3 the same name, 2 begins with it, 1 has all its words, 0 none of these.
int _closeness(String name, String by, String query) {
  final title = name.trim().toLowerCase();
  final asked = query.trim().toLowerCase();
  if (title == asked) return 3;
  if (title.startsWith(asked)) return 2;
  final all = '$title ${by.toLowerCase()}';
  return asked.split(RegExp(r'\s+')).every(all.contains) ? 1 : 0;
}
