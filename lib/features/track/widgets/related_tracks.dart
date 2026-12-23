import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_shape.dart';
import '../../../shared/models/collection.dart';
import '../../../shared/models/track.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/collection_card.dart';
import '../../../shared/widgets/track_context_menu.dart';
import '../../player/player_controller.dart';
import '../play_from.dart';

/// Tracks like the one on the page, as covers.
class RelatedTracks extends StatelessWidget {
  const RelatedTracks({super.key, required this.tracks, required this.queue});

  final List<Track> tracks;

  /// The track of the page and then [tracks].
  final List<Track> queue;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHeader(title: 'More like this'),
      const SizedBox(height: WaveShape.headerGap),
      CoverGrid(
        children: [
          for (final track in tracks)
            _RelatedTile(key: ValueKey(track.id), track: track, queue: queue),
        ],
      ),
    ],
  );
}

class _RelatedTile extends ConsumerWidget {
  const _RelatedTile({super.key, required this.track, required this.queue});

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
      onPlay: () => current
          ? player.toggle()
          : player.play(track, queue: queueFor(player, track, queue)),
      onSecondaryTap: (position) => showTrackContextMenu(
        context: context,
        ref: ref,
        track: track,
        queue: queueFor(player, track, queue),
        globalPosition: position,
      ),
    );
  }
}
