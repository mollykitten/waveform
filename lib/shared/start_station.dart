import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/providers.dart';
import '../core/log/talker.dart';
import '../core/recommendations/listening_event.dart';
import '../features/player/player_controller.dart';
import 'widgets/toast.dart';

/// SoundCloud's station of a track; it begins with the track itself.
String trackStationId(String trackId) =>
    'soundcloud:system-playlists:track-stations:$trackId';

String artistStationId(String userId) =>
    'soundcloud:system-playlists:artist-stations:$userId';

class _Loading {
  bool busy = false;
}

final _loadingProvider = Provider<_Loading>((_) => _Loading());

/// Transitions that do not mean the user picked another track.
const _notAPick = {
  ListeningTransitionCause.naturalCompletion,
  ListeningTransitionCause.crossfadeCompletion,
  ListeningTransitionCause.unplayable,
  ListeningTransitionCause.manualRestart,
};

/// Loads the station and plays it from the top. One load at a time. A track the
/// user picks meanwhile is left alone, and so is the current one when the
/// station cannot be loaded.
Future<void> startStation(
  BuildContext context,
  WidgetRef ref,
  String stationId,
) async {
  // Read everything up front: the caller's widget may be gone after the load.
  final container = ProviderScope.containerOf(context, listen: false);
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final loading = container.read(_loadingProvider);
  if (loading.busy) return;
  loading.busy = true;

  var userPicked = false;
  final watch = container.listen(playerControllerProvider, (previous, next) {
    if (previous?.sessionVersion != next.sessionVersion &&
        !_notAPick.contains(next.transitionCause)) {
      userPicked = true;
    }
  });
  try {
    final api = container.read(soundcloudApiProvider);
    final tracks = await api.allPlaylistTracks(stationId);
    if (userPicked) return;
    if (tracks.isEmpty) {
      _failed(overlay);
      return;
    }
    container
        .read(playerControllerProvider.notifier)
        .play(tracks.first, queue: tracks);
  } catch (e, st) {
    container.read(talkerProvider).warning('station $stationId failed', e, st);
    _failed(overlay);
  } finally {
    watch.close();
    loading.busy = false;
  }
}

void _failed(OverlayState? overlay) {
  if (overlay != null) showToastOn(overlay, "couldn't start the station");
}
