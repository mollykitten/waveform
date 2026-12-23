import 'package:flutter/material.dart';

import '../../app/theme/wave_type.dart';
import '../../shared/models/track.dart';
import '../../shared/widgets/cover_art.dart';

/// Cover, title and artist: the middle of a narrow track row.
class TrackLine extends StatelessWidget {
  const TrackLine({super.key, required this.track, this.cover = 38, this.note});

  final Track track;

  /// Side of the cover.
  final double cover;

  /// Said after the artist, for example why the track was suggested.
  final String? note;

  @override
  Widget build(BuildContext context) => Row(
    spacing: cover > 40 ? 12 : 10,
    children: [
      CoverArt(seed: track.id, imageUrl: track.coverUrl, size: cover),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodyStrong,
            ),
            Text(
              note == null ? track.artist : '${track.artist}, $note',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.small,
            ),
          ],
        ),
      ),
    ],
  );
}
