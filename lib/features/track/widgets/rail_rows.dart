import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell/track_line.dart';
import '../../../app/theme/wave_type.dart';
import '../../../shared/format.dart';
import '../../../shared/models/collection.dart';
import '../../../shared/models/track.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/collection_card.dart';
import '../../../shared/widgets/cover_art.dart';
import '../../../shared/widgets/track_context_menu.dart';
import '../../player/player_controller.dart';

/// A track in the right column. A click plays it and goes on with [queue].
class RailTrackRow extends ConsumerWidget {
  const RailTrackRow({super.key, required this.track, required this.queue});

  final Track track;
  final List<Track> queue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(
      playerControllerProvider.select((s) => s.track?.id == track.id),
    );
    final player = ref.read(playerControllerProvider.notifier);
    return HoverRow(
      height: 56,
      selected: current,
      onTap: () =>
          current ? player.toggle() : player.play(track, queue: queue),
      onSecondaryTap: (position) => showTrackContextMenu(
        context: context,
        ref: ref,
        track: track,
        queue: queue,
        globalPosition: position,
      ),
      child: Row(
        spacing: 8,
        children: [
          Expanded(child: TrackLine(track: track, cover: 44)),
          Text(Fmt.time(track.duration), style: context.type.numbers),
        ],
      ),
    );
  }
}

/// A playlist or an album in the right column; a click opens it.
class RailCollectionRow extends StatelessWidget {
  const RailCollectionRow({super.key, required this.item});

  final Collection item;

  @override
  Widget build(BuildContext context) => HoverRow(
    height: 56,
    onTap: () => openCollection(context, item),
    child: Row(
      spacing: 12,
      children: [
        CoverArt(seed: item.coverSeed, imageUrl: item.coverUrl, size: 44),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodyStrong,
              ),
              if (item.subtitle.isNotEmpty)
                Text(
                  item.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.small,
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
