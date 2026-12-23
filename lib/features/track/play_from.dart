import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_engine.dart';
import '../../shared/models/track.dart';
import '../player/player_controller.dart';

/// What to play after [track] when it is started from its own page: the queue
/// it is already in, or else the tracks related to it.
List<Track> queueFor(
  PlayerController player,
  Track track,
  List<Track> fromPage,
) => player.queueContains(track.id) ? player.queueSnapshot : fromPage;

/// Plays [track] from [position]. The current track just jumps there. Another
/// one has to load first, and until then the engine still has the old source.
void playFrom(
  BuildContext context,
  Track track, {
  required Duration position,
  required List<Track> queue,
}) {
  // The page may be gone before the track has loaded.
  final container = ProviderScope.containerOf(context, listen: false);
  final player = container.read(playerControllerProvider.notifier);
  void seek() {
    if (track.durationMs > 0) {
      player.seekFraction(position.inMilliseconds / track.durationMs);
    }
  }

  final before = container.read(playerControllerProvider);
  if (before.track?.id == track.id) {
    seek();
    if (!before.isPlaying) player.toggle();
    return;
  }
  player.play(track, queue: queueFor(player, track, queue));
  if (position == Duration.zero) return;

  final started = container.read(playerControllerProvider);
  // The new source counts from zero, so its first tick is either the first one
  // ever or earlier than where the old source was.
  var fresh = before.track == null;
  late final StreamSubscription<Duration> ticks;
  ticks = container.read(audioEngineProvider).positionStream.listen((tick) {
    final now = container.read(playerControllerProvider);
    if (now.sessionVersion != started.sessionVersion ||
        now.seekVersion != started.seekVersion) {
      unawaited(ticks.cancel());
      return;
    }
    fresh = fresh || tick < before.position;
    if (!fresh || tick == Duration.zero) return;
    unawaited(ticks.cancel());
    seek();
  });
}
