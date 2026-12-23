import '../../shared/models/track.dart';

enum LikesOrder {
  recent('Recently liked'),
  first('First liked'),
  title('Title'),
  artist('Artist');

  const LikesOrder(this.label);
  final String label;
}

/// What the likes are narrowed down to and how they are sorted.
typedef LikesFilter = ({String query, String? genre, LikesOrder order});

const noLikesFilter = (query: '', genre: null, order: LikesOrder.recent);

/// Whether [track] has [query] in its title or artist, whatever the case.
bool trackMatches(Track track, String query) {
  final needle = query.trim().toLowerCase();
  return track.title.toLowerCase().contains(needle) ||
      track.artist.toLowerCase().contains(needle);
}

/// The likes that pass [filter], in its order. [tracks] come newest first; the
/// same list is returned when there is nothing to do.
List<Track> likesView(List<Track> tracks, LikesFilter filter) {
  final (:query, :genre, :order) = filter;
  final genreKey = genre?.toLowerCase();
  final plain = query.trim().isEmpty && genre == null;
  final kept = plain
      ? tracks
      : [
          for (final track in tracks)
            if ((genreKey == null ||
                    track.genre.trim().toLowerCase() == genreKey) &&
                trackMatches(track, query))
              track,
        ];
  return switch (order) {
    LikesOrder.recent => kept,
    LikesOrder.first => kept.reversed.toList(),
    LikesOrder.title => _sorted(kept, (track) => track.title),
    LikesOrder.artist => _sorted(kept, (track) => track.artist),
  };
}

/// Equal names keep the order in which they were liked.
List<Track> _sorted(List<Track> tracks, String Function(Track) name) {
  final keyed = [
    for (final (index, track) in tracks.indexed)
      (name(track).trim().toLowerCase(), index, track),
  ];
  keyed.sort((a, b) {
    final byName = a.$1.compareTo(b.$1);
    return byName != 0 ? byName : a.$2.compareTo(b.$2);
  });
  return [for (final (_, _, track) in keyed) track];
}

/// Genres of [tracks], the most common first. Spellings that differ only in
/// case count as one, under the first of them.
List<String> genresOf(List<Track> tracks) {
  final counts = <String, ({String name, int count})>{};
  for (final track in tracks) {
    final name = track.genre.trim();
    if (name.isEmpty) continue;
    counts.update(
      name.toLowerCase(),
      (seen) => (name: seen.name, count: seen.count + 1),
      ifAbsent: () => (name: name, count: 1),
    );
  }
  final sorted = counts.values.toList()
    ..sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0 ? byCount : a.name.compareTo(b.name);
    });
  return [for (final genre in sorted) genre.name];
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// When a track was liked: "today", "3 days ago", "14 Dec", "14 Dec 2024".
String likedOn(DateTime at, DateTime now) {
  final day = at.toLocal();
  final today = now.toLocal();
  // Calendar days: midnight counts, not 24 hours; UTC has no clock changes.
  final days = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
  final date = '${day.day} ${_months[day.month - 1]}';
  return switch (days) {
    <= 0 => 'today',
    1 => 'yesterday',
    < 7 => '$days days ago',
    _ => day.year == today.year ? date : '$date ${day.year}',
  };
}
