import '../../core/api/soundcloud_api.dart';
import '../../shared/models/collection.dart';
import '../../shared/models/track.dart';

/// The listening history as the home page splits it: [links] at the top and
/// the [rows] of "Recently played", which never repeat a link.
typedef HomeRecents = ({List<Collection> links, List<Track> rows});

HomeRecents homeRecents(LibraryData library, {int links = 6}) {
  final seen = <String>{};
  final top = [
    for (final item in library.recentlyPlayed)
      if (item.target == CollectionTarget.track && seen.add(item.id)) item,
  ].take(links).toList();
  final shown = {for (final item in top) item.id};
  return (
    links: top,
    rows: [
      for (final track in library.history)
        if (shown.add(track.id)) track,
    ],
  );
}

/// [library] with [history] in place of its own, which is as old as the
/// library and knows nothing of what was played here. An empty [history], as
/// while it loads, changes nothing.
LibraryData withHistory(LibraryData library, List<Track> history) =>
    history.isEmpty
    ? library
    : (
        recentlyPlayed: [
          for (final track in history)
            Collection(
              id: track.id,
              title: track.title,
              subtitle: track.artist,
              kind: CollectionKind.playlist,
              target: CollectionTarget.track,
              coverUrl: track.coverUrl,
            ),
        ],
        likes: library.likes,
        playlists: library.playlists,
        likedPlaylists: library.likedPlaylists,
        albums: library.albums,
        following: library.following,
        history: history,
      );

/// [tracks] without repeats, in the same order.
List<Track> distinctTracks(Iterable<Track> tracks) {
  final seen = <String>{};
  return [
    for (final track in tracks)
      if (seen.add(track.id)) track,
  ];
}
