import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/shell/rail_section.dart';
import '../../../app/theme/wave_type.dart';
import '../../../core/api/providers.dart';
import '../../../core/api/soundcloud_api.dart';
import '../../../shared/models/artist.dart';
import '../../../shared/models/track.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/cover_art.dart';
import '../../track/widgets/rail_rows.dart';
import 'follow_button.dart';

/// The latest reposts for the right column. It is optional: a failure leaves
/// the section out, and the Reposts tab tells about it.
final _recentRepostsProvider = FutureProvider.autoDispose
    .family<List<Track>, String>((ref, userId) async {
      final page = await ref
          .watch(soundcloudApiProvider)
          .userRepostsPage(userId);
      return page.tracks;
    });

/// The right column: similar artists and what this one has reposted.
class ArtistRail extends ConsumerWidget {
  const ArtistRail({super.key, required this.profile, required this.onReposts});

  final ArtistProfile profile;

  /// Opens the Reposts tab.
  final VoidCallback onReposts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reposts =
        ref.watch(_recentRepostsProvider(profile.artist.id)).asData?.value ??
        const <Track>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RailSection(
          title: 'Similar artists',
          children: [
            for (final artist in profile.similar.take(5))
              _ArtistRow(key: ValueKey(artist.id), artist: artist),
          ],
        ),
        RailSection(
          title: 'Recent reposts',
          actionLabel: 'See all',
          onAction: onReposts,
          children: [
            for (final track in reposts.take(3))
              RailTrackRow(
                key: ValueKey(track.id),
                track: track,
                queue: reposts,
              ),
          ],
        ),
      ],
    );
  }
}

class _ArtistRow extends StatelessWidget {
  const _ArtistRow({super.key, required this.artist});

  final Artist artist;

  @override
  Widget build(BuildContext context) => HoverRow(
    height: 56,
    padding: const EdgeInsets.only(left: 8),
    onTap: () => context.push('/artist/${Uri.encodeComponent(artist.handle)}'),
    child: Row(
      spacing: 12,
      children: [
        CoverArt(
          seed: artist.coverSeed,
          imageUrl: artist.avatarUrl,
          size: 44,
          circular: true,
        ),
        Expanded(
          child: Text(
            artist.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.bodyStrong,
          ),
        ),
        FollowButton(artist: artist, kind: WaveButtonKind.quiet, height: 28),
      ],
    ),
  );
}
