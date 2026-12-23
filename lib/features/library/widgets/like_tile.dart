import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/collection.dart';
import '../../../shared/models/track.dart';
import '../../../shared/widgets/collection_card.dart';
import '../../../shared/widgets/track_context_menu.dart';
import '../../player/player_controller.dart';

/// A liked track as a tile. It plays within [queue]; the cover opens it.
class LikeTile extends ConsumerWidget {
  const LikeTile({super.key, required this.track, required this.queue});

  final Track track;
  final List<Track> queue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (current, playing) = ref.watch(
      playerControllerProvider.select((player) {
        final current = player.track?.id == track.id;
        return (current, current && player.isPlaying);
      }),
    );
    final player = ref.read(playerControllerProvider.notifier);
    return CollectionCard(
      item: Collection(
        id: track.id,
        title: track.title,
        subtitle: track.artist,
        kind: CollectionKind.playlist,
        target: CollectionTarget.track,
        coverUrl: track.coverUrl,
      ),
      playing: playing,
      onPlay: () =>
          current ? player.toggle() : player.play(track, queue: queue),
      onSecondaryTap: (position) => showTrackContextMenu(
        context: context,
        ref: ref,
        track: track,
        queue: queue,
        globalPosition: position,
      ),
    );
  }
}
