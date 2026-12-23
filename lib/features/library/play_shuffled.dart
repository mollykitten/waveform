import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/recommendations/listening_event.dart';
import '../../shared/models/track.dart';
import '../player/player_controller.dart';

final _random = Random();

/// Session changes the player makes by itself.
const _notAPick = {
  ListeningTransitionCause.naturalCompletion,
  ListeningTransitionCause.crossfadeCompletion,
  ListeningTransitionCause.unplayable,
  ListeningTransitionCause.manualRestart,
};

/// Plays what [load] brings in random order. That can take a while: a track
/// the user starts meanwhile is left alone. Takes the container, as the page
/// may be gone by then.
Future<void> playShuffled(
  ProviderContainer container,
  Future<List<Track>> Function() load,
) async {
  var userPicked = false;
  final watch = container.listen(playerControllerProvider, (before, now) {
    if (before?.sessionVersion != now.sessionVersion &&
        !_notAPick.contains(now.transitionCause)) {
      userPicked = true;
    }
  });
  try {
    final tracks = [...await load()]..shuffle(_random);
    if (userPicked || tracks.isEmpty) return;
    container.read(playerControllerProvider.notifier)
      // Before the play, so that next and previous follow the new order.
      ..setShuffle(true)
      ..play(tracks.first, queue: tracks);
  } finally {
    watch.close();
  }
}
