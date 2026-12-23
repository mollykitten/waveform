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

/// A start that waits for its track to load.
class _Waiting {
  _Waiting(this.session, this.seeks, this.target);

  final int session;

  /// Any other seek than ours moves the player off this version.
  int seeks;
  Duration target;

  /// Whether [target] was asked of the engine already.
  bool sought = false;
}

final _waiting = Expando<_Waiting>();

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
  void seek(Duration to) {
    if (track.durationMs > 0) {
      player.seekFraction(to.inMilliseconds / track.durationMs);
    }
  }

  final before = container.read(playerControllerProvider);
  if (before.track?.id == track.id) {
    final waiting = _waiting[player];
    if (waiting != null &&
        waiting.session == before.sessionVersion &&
        waiting.seeks == before.seekVersion &&
        !waiting.sought) {
      waiting.target = position;
    } else {
      seek(position);
    }
    if (!before.isPlaying) player.toggle();
    return;
  }
  player.play(track, queue: queueFor(player, track, queue));

  final started = container.read(playerControllerProvider);
  final waiting = _Waiting(
    started.sessionVersion,
    started.seekVersion,
    position,
  );
  _waiting[player] = waiting;
  // The new source counts from zero, so its first tick is either the first one
  // ever or earlier than where the old source was.
  var fresh = before.track == null || before.position == Duration.zero;
  late final StreamSubscription<Duration> ticks;
  void stop() {
    if (identical(_waiting[player], waiting)) _waiting[player] = null;
    unawaited(ticks.cancel());
  }

  ticks = container.read(audioEngineProvider).positionStream.listen((tick) {
    final now = container.read(playerControllerProvider);
    if (now.sessionVersion != waiting.session ||
        now.seekVersion != waiting.seeks) {
      return stop();
    }
    fresh = fresh || tick < before.position;
    if (!fresh || tick == Duration.zero) return;
    if (waiting.sought) {
      // A source that was still loading starts over from zero after our seek.
      // Once playback has gone on from the target, nothing resets it.
      if (tick > waiting.target + _settled) return stop();
      if (tick > waiting.target - _settled) return;
    }
    if (waiting.target == Duration.zero) return stop();
    waiting.sought = true;
    seek(waiting.target);
    waiting.seeks = container.read(playerControllerProvider).seekVersion;
  });
}

/// How far playback has to get from the target to count as under way.
const _settled = Duration(seconds: 2);
