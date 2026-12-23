import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/wave_type.dart';
import '../../features/player/player_controller.dart';
import '../../shared/format.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/track_context_menu.dart';
import 'queue_actions.dart';
import 'rail_section.dart';
import 'track_line.dart';

/// The next [limit] queued tracks for the right column. Takes no room while
/// nothing is queued.
class UpNextSection extends ConsumerWidget {
  const UpNextSection({super.key, this.limit = 5});

  final int limit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Everything that can change the order of what comes next.
    ref.watch(
      playerControllerProvider.select(
        (p) => (p.queueVersion, p.track?.id, p.shuffle),
      ),
    );
    final player = ref.read(playerControllerProvider.notifier);
    final tracks = player.upcomingTracks.take(limit).toList();
    return RailSection(
      title: 'Up next',
      actionLabel: 'Clear',
      onAction: () => clearUpcoming(ref),
      children: [
        for (final track in tracks)
          HoverRow(
            key: ValueKey(track.id),
            height: 52,
            onTap: () => playFromQueue(ref, track),
            onSecondaryTap: (position) => showTrackContextMenu(
              context: context,
              ref: ref,
              track: track,
              queue: player.queueSnapshot,
              globalPosition: position,
            ),
            child: Row(
              spacing: 8,
              children: [
                Expanded(child: TrackLine(track: track)),
                Text(
                  Fmt.time(Duration(milliseconds: track.durationMs)),
                  style: context.type.numbers,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
