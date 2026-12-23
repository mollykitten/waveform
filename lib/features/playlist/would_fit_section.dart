import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell/rail_section.dart';
import '../../app/shell/track_line.dart';
import '../../app/theme/wave_icons.dart';
import '../../shared/models/track.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/track_context_menu.dart';
import '../player/player_controller.dart';
import 'playlist_providers.dart';

/// Tracks close to the end of the playlist, for the right column. Takes no
/// room while there are none.
class WouldFitSection extends ConsumerWidget {
  const WouldFitSection({super.key, required this.id});

  final String id;

  void _add(BuildContext context, WidgetRef ref, Track track) {
    final player = ref.read(playerControllerProvider.notifier);
    final queued = player.queueSnapshot.any((other) => other.id == track.id);
    player.addToQueue(track);
    showToast(context, queued ? 'Already in the queue' : 'Added to the queue');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(wouldFitProvider(id)).value ?? const [];
    return RailSection(
      title: 'Would fit here',
      children: [
        for (final track in tracks)
          HoverRow(
            key: ValueKey(track.id),
            height: 56,
            onTap: () => context.push('/track/${track.id}'),
            onSecondaryTap: (position) => showTrackContextMenu(
              context: context,
              ref: ref,
              track: track,
              queue: tracks,
              globalPosition: position,
            ),
            child: Row(
              spacing: 8,
              children: [
                Expanded(child: TrackLine(track: track, cover: 44)),
                WaveIconButton(
                  icon: WaveIcons.plus,
                  label: 'Add to queue',
                  semanticLabel: 'Add ${track.title} to queue',
                  box: 32,
                  onTap: () => _add(context, ref, track),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
