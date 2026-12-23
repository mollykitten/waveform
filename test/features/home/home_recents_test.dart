import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/features/home/home_recents.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/models/track.dart';

import 'home_support.dart';

LibraryData _library(List<Collection> recent, List<Track> history) => (
  recentlyPlayed: recent,
  likes: const [],
  playlists: const [],
  likedPlaylists: const [],
  albums: const [],
  following: const [],
  history: history,
);

void main() {
  test('links are six different tracks and the rows never repeat them', () {
    final recents = homeRecents(
      _library(
        [
          for (final i in [0, 1, 0, 2, 3, 1, 4, 5, 6]) card(songs[i]),
        ],
        [songs[0], songs[7], songs[7], ...songs],
      ),
    );

    expect(recents.links.map((item) => item.id), [
      's0',
      's1',
      's2',
      's3',
      's4',
      's5',
    ]);
    expect(recents.rows.map((track) => track.id), [
      's7',
      's6',
      's8',
      's9',
      's10',
      's11',
    ]);
  });

  test('only tracks become links', () {
    const playlist = Collection(
      id: 'p',
      title: 'p',
      subtitle: '',
      kind: CollectionKind.playlist,
    );
    final recents = homeRecents(_library([playlist], [songs[0]]));

    expect(recents.links, isEmpty);
    expect(recents.rows, [songs[0]]);
  });
}
