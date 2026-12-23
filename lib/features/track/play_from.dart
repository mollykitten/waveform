import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/track.dart';
import '../player/player_controller.dart';

/// What to play after [track] when it is started from its own page: the queue
/// it is already in, or else the tracks related to it.
List<Track> queueFor(
  PlayerController player,
  Track track,
  List<Track> fromPage,
) => player.queueContains(track.id) ? player.queueSnapshot : fromPage;

/// Plays [track] from [position]; the current track just jumps there.
void playFrom(
  BuildContext context,
  Track track, {
  required Duration position,
  required List<Track> queue,
}) {
  final container = ProviderScope.containerOf(context, listen: false);
  final player = container.read(playerControllerProvider.notifier);
  final now = container.read(playerControllerProvider);
  if (now.track?.id != track.id) {
    player.play(track, queue: queueFor(player, track, queue), start: position);
    return;
  }
  if (track.durationMs > 0) {
    player.seekFraction(position.inMilliseconds / track.durationMs);
  }
  if (!now.isPlaying) player.toggle();
}
