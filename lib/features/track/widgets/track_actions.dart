import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_icons.dart';
import '../../../core/api/feeds.dart';
import '../../../core/api/liked_tracks.dart';
import '../../../core/api/reposted_tracks.dart';
import '../../../core/api/soundcloud_api.dart';
import '../../../shared/action_feedback.dart';
import '../../../shared/format.dart';
import '../../../shared/models/track.dart';
import '../../../shared/start_station.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/url_share.dart';
import '../../artist/widgets/follow_button.dart';
import '../../player/player_controller.dart';

/// Like, repost, link, station and the rest; Follow at the right end.
class TrackActions extends ConsumerStatefulWidget {
  const TrackActions({super.key, required this.track});

  final Track track;

  @override
  ConsumerState<TrackActions> createState() => _TrackActionsState();
}

class _TrackActionsState extends ConsumerState<TrackActions> {
  /// Added to the counts at once and taken back when the write fails.
  int _likes = 0;
  int _reposts = 0;
  bool _starting = false;

  Track get _track => widget.track;

  Future<void> _like() async {
    if (!signedInOrAsk(context, ref)) return;
    final step = ref.read(likedTracksProvider).contains(_track.id) ? -1 : 1;
    setState(() => _likes += step);
    final outcome = await ref
        .read(likedTracksProvider.notifier)
        .toggle(_track.id, track: _track);
    if (!mounted) return;
    if (outcome != LikeOutcome.ok) setState(() => _likes -= step);
    showWriteOutcome(context, outcome, verb: 'like');
  }

  Future<void> _repost() async {
    if (!signedInOrAsk(context, ref)) return;
    final step = ref.read(repostedTracksProvider).contains(_track.id) ? -1 : 1;
    setState(() => _reposts += step);
    final outcome = await ref
        .read(repostedTracksProvider.notifier)
        .toggle(_track.id);
    if (!mounted) return;
    if (outcome != LikeOutcome.ok) setState(() => _reposts -= step);
    showWriteOutcome(context, outcome, verb: 'repost');
  }

  Future<void> _copyLink() async {
    final link = _track.permalinkUrl ?? '';
    if (link.isEmpty) return showToast(context, 'This track has no link');
    await copyToClipboard(context, link, message: 'Link copied', ref: ref);
  }

  Future<void> _station() async {
    setState(() => _starting = true);
    await startStation(context, ref, trackStationId(_track.id));
    if (mounted) setState(() => _starting = false);
  }

  Future<void> _more(BuildContext button) async {
    final link = _track.permalinkUrl ?? '';
    final action = await showWaveMenu<VoidCallback>(
      button,
      entries: [
        WaveMenuItem(
          value: () =>
              ref.read(playerControllerProvider.notifier).playNext(_track),
          label: 'Play next',
          icon: WaveIcons.queue,
        ),
        if (link.isNotEmpty) ...[
          WaveMenuItem(
            value: _copyLink,
            label: 'Copy link',
            icon: WaveIcons.link,
          ),
          WaveMenuItem(
            value: () => openExternalUrl(link),
            label: 'Open on SoundCloud',
            icon: WaveIcons.external,
          ),
        ],
      ],
    );
    if (mounted) action?.call();
  }

  @override
  Widget build(BuildContext context) {
    final liked = ref.watch(
      likedTracksProvider.select((ids) => ids.contains(_track.id)),
    );
    final reposted = ref.watch(
      repostedTracksProvider.select((ids) => ids.contains(_track.id)),
    );
    final likes = Fmt.count(_track.likes + _likes);
    final reposts = Fmt.count(_track.reposts + _reposts);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, size) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                WaveChip(
                  icon: liked ? WaveIcons.heartFill : WaveIcons.heart,
                  label: likes,
                  selected: liked,
                  semanticLabel: '${liked ? 'Unlike' : 'Like'}, $likes likes',
                  onTap: _like,
                ),
                WaveChip(
                  icon: WaveIcons.repost,
                  label: reposts,
                  selected: reposted,
                  semanticLabel:
                      '${reposted ? 'Remove repost' : 'Repost'}, '
                      '$reposts reposts',
                  onTap: _repost,
                ),
                // The menu has it too, so it goes first when the row is short.
                if (size.maxWidth >= 480)
                  WaveChip(
                    icon: WaveIcons.link,
                    label: 'Copy link',
                    onTap: _copyLink,
                  ),
                WaveChip(
                  icon: WaveIcons.station,
                  label: 'Start station',
                  onTap: _starting ? null : _station,
                ),
                Builder(
                  builder: (button) => WaveIconButton(
                    icon: WaveIcons.more,
                    label: 'More',
                    box: 34,
                    onTap: () => _more(button),
                  ),
                ),
              ],
            ),
          ),
        ),
        _FollowAuthor(handle: _track.artistHandle),
      ],
    );
  }
}

/// The track itself does not say who its author is by id, so the button comes
/// with their profile, and stays away when that fails.
class _FollowAuthor extends ConsumerWidget {
  const _FollowAuthor({required this.handle});

  final String handle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(artistProfileProvider(handle)).asData?.value;
    return WaveSwap(
      id: profile != null,
      child: profile == null
          ? const SizedBox.shrink()
          : FollowButton(artist: profile.artist),
    );
  }
}
