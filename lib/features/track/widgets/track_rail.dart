import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell/rail_section.dart';
import '../../../app/shell/up_next_section.dart';
import '../../../core/api/feeds.dart';
import '../../../core/api/soundcloud_api.dart';
import '../../../shared/models/track.dart';
import 'rail_rows.dart';

/// The right column: what plays next, where the track is, and more by its
/// author.
class TrackRail extends StatelessWidget {
  const TrackRail({super.key, required this.detail});

  /// Null while it loads.
  final TrackDetail? detail;

  static const _rows = 3;

  @override
  Widget build(BuildContext context) {
    final detail = this.detail;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const UpNextSection(),
        if (detail != null) ...[
          RailSection(
            title: 'In playlists',
            children: [
              for (final item in detail.inPlaylists.take(_rows))
                RailCollectionRow(key: ValueKey(item.id), item: item),
            ],
          ),
          _MoreByAuthor(track: detail.track),
        ],
      ],
    );
  }
}

class _MoreByAuthor extends ConsumerWidget {
  const _MoreByAuthor({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref
        .watch(artistProfileProvider(track.artistHandle))
        .asData
        ?.value;
    if (profile == null) return const SizedBox.shrink();
    final known = profile.popular.isEmpty ? profile.tracks : profile.popular;
    final tracks = [
      for (final other in known)
        if (other.id != track.id) other,
    ];
    return RailSection(
      title: 'More by ${track.artist}',
      children: [
        for (final other in tracks.take(TrackRail._rows))
          RailTrackRow(key: ValueKey(other.id), track: other, queue: tracks),
      ],
    );
  }
}
