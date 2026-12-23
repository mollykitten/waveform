import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/providers.dart';
import '../core/log/talker.dart';
import '../core/recommendations/listening_event.dart';
import '../features/player/player_controller.dart';
import 'models/track.dart';
import 'ui/toast.dart';

/// SoundCloud's station of a track; it begins with the track itself.
String trackStationId(String trackId) =>
    'soundcloud:system-playlists:track-stations:$trackId';

String artistStationId(String userId) =>
    'soundcloud:system-playlists:artist-stations:$userId';

class _Load {
  _Load(this.name);

  final String name;

  /// Ends the wait for this load when another one takes its place.
  final replaced = Completer<List<Track>?>();
}

class _Loading {
  _Load? current;
}

final _loadingProvider = Provider<_Loading>((_) => _Loading());

/// Transitions that do not mean the user picked another track.
const _notAPick = {
  ListeningTransitionCause.naturalCompletion,
  ListeningTransitionCause.crossfadeCompletion,
  ListeningTransitionCause.unplayable,
  ListeningTransitionCause.manualRestart,
};

/// Loads the station and plays it from the top.
Future<void> startStation(
  BuildContext context,
  WidgetRef ref,
  String stationId,
) => playLoaded(
  context,
  name: 'station $stationId',
  failed: "Couldn't start the station",
  load: () => ref.read(soundcloudApiProvider).allPlaylistTracks(stationId),
);

/// Plays what [load] brings, from the top. Another choice takes the place of the one
/// that still loads; the same one again changes nothing. A track the user picks meanwhile is left alone, and so is the current one when nothing could
/// be loaded: then [failed] is shown.
Future<void> playLoaded(
  BuildContext context, {
  required String name,
  required String failed,
  required Future<List<Track>> Function() load,
}) async {
  // Read everything up front: the caller's widget may be gone after the load.
  final container = ProviderScope.containerOf(context, listen: false);
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final loading = container.read(_loadingProvider);
  if (loading.current?.name == name) return;
  final mine = _Load(name);
  loading.current?.replaced.complete(null);
  loading.current = mine;

  void sayFailed() {
    if (overlay != null) showToastOn(overlay, failed);
  }

  var userPicked = false;
  final watch = container.listen(playerControllerProvider, (previous, next) {
    if (previous?.sessionVersion != next.sessionVersion &&
        !_notAPick.contains(next.transitionCause)) {
      userPicked = true;
    }
  });
  try {
    final tracks = await Future.any([load(), mine.replaced.future]);
    if (userPicked || tracks == null) return;
    if (tracks.isEmpty) return sayFailed();
    container
        .read(playerControllerProvider.notifier)
        .play(tracks.first, queue: tracks);
  } catch (e, st) {
    container.read(talkerProvider).warning('$name failed', e, st);
    sayFailed();
  } finally {
    watch.close();
    if (loading.current == mine) loading.current = null;
  }
}
