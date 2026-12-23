import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/features/search/best_match.dart';
import 'package:waveform_app/shared/models/artist.dart';
import 'package:waveform_app/shared/models/collection.dart';

import '../library/library_stage.dart' show like;

SearchResults _found({
  String? track,
  String? artist,
  String? playlist,
  String? album,
}) {
  Collection set(String title) => Collection(
    id: title,
    title: title,
    subtitle: 'mira',
    kind: CollectionKind.playlist,
  );
  return (
    tracks: [if (track != null) like(1, title: track)],
    artists: [
      if (artist != null)
        Artist(id: '1', handle: 'h', name: artist, followers: 1),
    ],
    playlists: [if (playlist != null) set(playlist)],
    albums: [if (album != null) set(album)],
  );
}

String? _name(SearchResults results, String query) =>
    switch (bestMatchOf(results, query)) {
      TrackMatch(:final track) => track.title,
      ArtistMatch(:final artist) => artist.name,
      CollectionMatch(:final item) => item.title,
      null => null,
    };

void main() {
  test('the same name beats one that begins with the query', () {
    final found = _found(track: 'Дом', artist: 'Дом 19', album: 'Домна');
    expect(_name(found, ' дом '), 'Дом');
  });

  test('a beginning beats a word inside', () {
    final found = _found(artist: 'My Kite', playlist: 'Kite songs');
    expect(_name(found, 'kite'), 'Kite songs');
  });

  test('equally close: the artist, then the track', () {
    expect(
      bestMatchOf(_found(track: 'Kite', artist: 'Kite'), 'kite'),
      isA<ArtistMatch>(),
    );
    expect(
      bestMatchOf(_found(track: 'Kite', album: 'Kite'), 'kite'),
      isA<TrackMatch>(),
    );
  });

  test('words may be split between title and artist', () {
    final found = _found(track: 'Kite', artist: 'Someone');
    expect(_name(found, 'okafor kite'), 'Kite');
  });

  test('no name alike: the first track; nothing found: nothing', () {
    expect(_name(_found(track: 'A', artist: 'B'), 'zzz'), 'A');
    expect(_name(_found(artist: 'B'), 'zzz'), 'B');
    expect(bestMatchOf(_found(), 'zzz'), isNull);
  });
}
