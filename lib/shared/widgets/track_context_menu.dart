import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/wave_icons.dart';
import '../../core/api/liked_tracks.dart';
import '../../core/api/reposted_tracks.dart';
import '../../features/player/player_controller.dart';
import '../action_feedback.dart';
import '../models/track.dart';
import '../start_station.dart';
import '../ui/ui.dart';
import '../url_share.dart';

enum _Action {
  toggle,
  play,
  playNext,
  station,
  like,
  repost,
  copyLink,
  openSite,
  artist,
  track,
}

List<WaveMenuEntry<_Action>> _entries(WidgetRef ref, Track track) {
  final player = ref.read(playerControllerProvider);
  final liked = ref.read(likedTracksProvider).contains(track.id);
  final reposted = ref.read(repostedTracksProvider).contains(track.id);
  final link = track.permalinkUrl ?? '';
  return [
    if (player.track?.id != track.id)
      const WaveMenuItem(
        value: _Action.play,
        label: 'Play',
        icon: WaveIcons.play,
      )
    else
      WaveMenuItem(
        value: _Action.toggle,
        label: player.isPlaying ? 'Pause' : 'Resume',
        icon: player.isPlaying ? WaveIcons.pause : WaveIcons.play,
      ),
    const WaveMenuItem(
      value: _Action.playNext,
      label: 'Play next',
      icon: WaveIcons.queue,
    ),
    const WaveMenuItem(
      value: _Action.station,
      label: 'Start station',
      icon: WaveIcons.station,
    ),
    const WaveMenuDivider(),
    WaveMenuItem(
      value: _Action.like,
      label: liked ? 'Unlike' : 'Like',
      icon: liked ? WaveIcons.heartFill : WaveIcons.heart,
    ),
    WaveMenuItem(
      value: _Action.repost,
      label: reposted ? 'Remove repost' : 'Repost',
      icon: WaveIcons.repost,
    ),
    if (link.isNotEmpty) ...const [
      WaveMenuDivider(),
      WaveMenuItem(
        value: _Action.copyLink,
        label: 'Copy link',
        icon: WaveIcons.link,
      ),
      WaveMenuItem(
        value: _Action.openSite,
        label: 'Open on SoundCloud',
        icon: WaveIcons.external,
      ),
    ],
    const WaveMenuDivider(),
    const WaveMenuItem(
      value: _Action.artist,
      label: 'Open artist',
      icon: WaveIcons.user,
    ),
    const WaveMenuItem(
      value: _Action.track,
      label: 'Open track page',
      icon: WaveIcons.music,
    ),
  ];
}

/// The menu of a track, at the point of a right click. What it offers depends
/// on whether the track plays, is liked or reposted, and has a link.
Future<void> showTrackContextMenu({
  required BuildContext context,
  required WidgetRef ref,
  required Track track,
  required List<Track>? queue,
  required Offset globalPosition,
}) async {
  // The row may leave the list under the open menu, when the next track starts
  // for one, so what the actions need is taken now.
  final container = ProviderScope.containerOf(context, listen: false);
  final router = GoRouter.maybeOf(context);
  final action = await showWaveMenu<_Action>(
    context,
    position: globalPosition,
    entries: _entries(ref, track),
  );
  if (action == null) return;
  final player = container.read(playerControllerProvider.notifier);
  switch (action) {
    case _Action.play:
      player.play(track, queue: queue);
    case _Action.toggle:
      player.toggle();
    case _Action.playNext:
      player.playNext(track);
    case _Action.station:
      if (context.mounted) {
        await startStation(context, ref, trackStationId(track.id));
      }
    case _Action.like:
      final outcome = await container
          .read(likedTracksProvider.notifier)
          .toggle(track.id, track: track);
      if (context.mounted) showWriteOutcome(context, outcome, verb: 'like');
    case _Action.repost:
      final outcome = await container
          .read(repostedTracksProvider.notifier)
          .toggle(track.id);
      if (context.mounted) showWriteOutcome(context, outcome, verb: 'repost');
    case _Action.copyLink:
      if (context.mounted) {
        await copyToClipboard(context, track.permalinkUrl!, ref: ref);
      }
    case _Action.openSite:
      await openExternalUrl(track.permalinkUrl!);
    case _Action.artist:
      router?.push('/artist/${Uri.encodeComponent(track.artistHandle)}');
    case _Action.track:
      router?.push('/track/${track.id}');
  }
}
