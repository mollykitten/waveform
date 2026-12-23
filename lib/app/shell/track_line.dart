import 'package:flutter/material.dart';

import '../../app/theme/wave_type.dart';
import '../../shared/models/track.dart';
import '../../shared/widgets/cover_art.dart';

/// Cover, title and artist: the middle of a narrow track row.
class TrackLine extends StatelessWidget {
  const TrackLine({super.key, required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      CoverArt(seed: track.id, imageUrl: track.coverUrl, size: 38),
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
              track.artist,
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
