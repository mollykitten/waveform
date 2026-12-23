import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/recommendations/wave_sources.dart';
import '../../features/player/player_controller.dart';
import '../../shared/models/track.dart';

/// Changes whenever what comes next may have changed: watch this, then read
/// `upcomingTracks`.
Object queueOrder(PlayerState player) =>
    (player.queueVersion, player.track?.id, player.shuffle);

/// Jumps to a track that is already queued, keeping the queue and, for wave
/// tracks, the record of where each one came from.
///
/// Playing a track deals a shuffled queue anew, so there the track is brought
/// to the front and stepped to instead.
void playFromQueue(WidgetRef ref, Track track) {
  final player = ref.read(playerControllerProvider.notifier);
  if (ref.read(playerControllerProvider).shuffle) {
    final index = player.upcomingTracks.indexWhere((t) => t.id == track.id);
    if (index >= 0) {
      player.reorderUpcoming(index, 0);
      player.next();
      // After stepping back, next goes through the history first.
      if (ref.read(playerControllerProvider).track?.id == track.id) return;
    }
  }
  if (ref.read(waveSourcesProvider).isNotEmpty) {
    ref.read(waveSourcesProvider.notifier).add(const {}, startsQueue: true);
  }
  player.play(track, queue: player.queueSnapshot);
}

/// Drops everything that would play after the current track.
void clearUpcoming(WidgetRef ref) {
  final player = ref.read(playerControllerProvider.notifier);
  for (final track in [...player.upcomingTracks]) {
    player.removeFromQueue(track.id);
  }
}
