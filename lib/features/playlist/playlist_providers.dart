import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/feeds.dart';
import '../../core/api/providers.dart';
import '../../core/log/talker.dart';
import '../../shared/models/track.dart';

/// Every track of a playlist. SoundCloud sends long ones with only the first
/// tracks filled in; the rest is asked for here.
///
/// A failure waits for the user: the first tracks are there to be played.
final playlistTracksProvider = FutureProvider.autoDispose
    .family<List<Track>, String>((ref, id) async {
      final (:playlist, :tracks) = await ref.watch(playlistProvider(id).future);
      if (tracks.length >= playlist.trackCount) return tracks;
      try {
        return await ref.watch(soundcloudApiProvider).allPlaylistTracks(id);
      } catch (e, st) {
        ref.read(talkerProvider).warning('playlist $id is incomplete', e, st);
        rethrow;
      }
    }, retry: (_, _) => null);

/// Tracks to go on with: related to the last one of the playlist and not in it.
final wouldFitProvider = FutureProvider.autoDispose.family<List<Track>, String>(
  (ref, id) async {
    final tracks = await ref.watch(playlistTracksProvider(id).future);
    if (tracks.isEmpty) return const [];
    final known = {for (final track in tracks) track.id};
    final related = await ref
        .watch(soundcloudApiProvider)
        .relatedTracks(tracks.last.id);
    return [
      for (final track in related)
        if (known.add(track.id)) track,
    ].take(5).toList();
  },
  retry: (_, _) => null,
);
