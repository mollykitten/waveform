import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_type.dart';
import '../../../core/api/liked_tracks.dart';
import '../../../core/api/reposted_tracks.dart';
import '../../../core/api/soundcloud_api.dart';
import '../../../shared/action_feedback.dart';
import '../../../shared/format.dart';
import '../../../shared/models/feed_post.dart';
import '../../../shared/models/track.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/cover_art.dart';
import '../../../shared/widgets/cover_hero.dart';
import '../../../shared/widgets/go_plus_badge.dart';
import '../../../shared/widgets/live_waveform.dart';
import '../../../shared/widgets/track_context_menu.dart';
import '../../player/player_controller.dart';
import '../feed_people.dart';

/// A post of the feed: who brought it, the track with its waveform and what
/// can be done with it.
class FeedPostCard extends StatefulWidget {
  const FeedPostCard({super.key, required this.post, this.queue});

  static const double cover = 148;

  final FeedPost post;

  /// The tracks of the feed, to go on with after this one.
  final List<Track>? queue;

  @override
  State<FeedPostCard> createState() => _FeedPostCardState();
}

class _FeedPostCardState extends State<FeedPostCard> {
  final _cover = GlobalKey<CoverHeroState>();

  Track get _track => widget.post.track;

  void _openTrack() {
    _cover.currentState?.depart();
    context.push('/track/${_track.id}');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      _ActorLine(post: widget.post),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 18,
        children: [
          // The title next to it leads to the same place.
          ExcludeSemantics(
            child: WavePressable(
              onTap: _openTrack,
              skipTraversal: true,
              builder: (_, _) => CoverHero(
                key: _cover,
                tag: 'cover-track-${_track.id}',
                child: CoverArt(
                  seed: _track.id,
                  imageUrl: _track.coverUrl,
                  size: FeedPostCard.cover,
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TrackLine(
                  track: _track,
                  queue: widget.queue,
                  onOpen: _openTrack,
                ),
                const SizedBox(height: 8),
                _PostWaveform(track: _track),
                const SizedBox(height: 8),
                _Actions(
                  post: widget.post,
                  queue: widget.queue,
                  onOpen: _openTrack,
                ),
              ],
            ),
          ),
        ],
      ),
    ],
  );
}

void _openArtist(BuildContext context, String handle) =>
    context.push('/artist/${Uri.encodeComponent(handle)}');

class _ActorLine extends StatelessWidget {
  const _ActorLine({required this.post});

  final FeedPost post;

  @override
  Widget build(BuildContext context) {
    final small = context.type.small;
    void open() => _openArtist(context, actorHandle(post));
    return Row(
      children: [
        ExcludeSemantics(
          child: WavePressable(
            onTap: open,
            skipTraversal: true,
            radius: 12,
            builder: (_, _) => WaveAvatar(name: post.actor, size: 24),
          ),
        ),
        const SizedBox(width: 9),
        Flexible(
          child: WaveLink(
            text: post.actor,
            onTap: open,
            style: context.type.bodyStrong.copyWith(
              fontSize: small.fontSize,
              height: small.height,
            ),
          ),
        ),
        Text(' ${post.action.name} ${post.timeAgo}', style: small),
      ],
    );
  }
}

class _TrackLine extends ConsumerWidget {
  const _TrackLine({
    required this.track,
    required this.queue,
    required this.onOpen,
  });

  final Track track;
  final List<Track>? queue;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (current, playing) = ref.watch(
      playerControllerProvider.select((player) {
        final current = player.track?.id == track.id;
        return (current, current && player.isPlaying);
      }),
    );
    final player = ref.read(playerControllerProvider.notifier);
    return Row(
      spacing: 12,
      children: [
        WavePlayButton(
          playing: playing,
          accent: current,
          size: 42,
          label: '${playing ? 'Pause' : 'Play'} ${track.title}',
          onTap: () =>
              current ? player.toggle() : player.play(track, queue: queue),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WaveLink(
                text: track.artist,
                onTap: () => _openArtist(context, track.artistHandle),
              ),
              Row(
                spacing: 8,
                children: [
                  Flexible(
                    child: WaveLink(
                      text: track.title,
                      onTap: onOpen,
                      style: context.type.bodyStrong.copyWith(
                        fontSize: 16,
                        height: 1.3,
                      ),
                    ),
                  ),
                  if (track.goPlus) const GoPlusBadge(),
                ],
              ),
            ],
          ),
        ),
        Text(Fmt.time(track.duration), style: context.type.numbers),
      ],
    );
  }
}

/// Apart from the card, so that only it follows the position.
class _PostWaveform extends ConsumerWidget {
  const _PostWaveform({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (current, progress, buffered) = ref.watch(
      playerControllerProvider.select(
        (player) => player.track?.id == track.id
            ? (true, player.progress, player.bufferedFraction)
            : (false, 0.0, 0.0),
      ),
    );
    return LiveWaveform(
      waveformUrl: track.waveformUrl,
      fallbackBars: track.waveform,
      progress: progress,
      buffered: buffered,
      height: 56,
      onSeek: current
          ? ref.read(playerControllerProvider.notifier).seekFraction
          : null,
    );
  }
}

class _Actions extends ConsumerStatefulWidget {
  const _Actions({
    required this.post,
    required this.queue,
    required this.onOpen,
  });

  final FeedPost post;
  final List<Track>? queue;
  final VoidCallback onOpen;

  @override
  ConsumerState<_Actions> createState() => _ActionsState();
}

class _ActionsState extends ConsumerState<_Actions> {
  final _more = GlobalKey();

  /// What this session added to the counts of the post; taken back when
  /// SoundCloud refuses.
  int _likes = 0;
  int _reposts = 0;

  Track get _track => widget.post.track;

  @override
  void didUpdateWidget(_Actions old) {
    super.didUpdateWidget(old);
    if (old.post == widget.post) return;
    _likes = 0;
    _reposts = 0;
  }

  Future<void> _toggleLike() async {
    final post = widget.post;
    final step = ref.read(likedTracksProvider).contains(_track.id) ? -1 : 1;
    setState(() => _likes += step);
    final outcome = await ref
        .read(likedTracksProvider.notifier)
        .toggle(_track.id, track: _track);
    if (!mounted) return;
    if (outcome != LikeOutcome.ok && post == widget.post) {
      setState(() => _likes -= step);
    }
    showWriteOutcome(context, outcome, verb: 'like');
  }

  Future<void> _toggleRepost() async {
    final post = widget.post;
    final step = ref.read(repostedTracksProvider).contains(_track.id) ? -1 : 1;
    setState(() => _reposts += step);
    final outcome = await ref
        .read(repostedTracksProvider.notifier)
        .toggle(_track.id);
    if (!mounted) return;
    if (outcome != LikeOutcome.ok && post == widget.post) {
      setState(() => _reposts -= step);
    }
    showWriteOutcome(context, outcome, verb: 'repost');
  }

  void _menu() {
    final box = _more.currentContext!.findRenderObject()! as RenderBox;
    showTrackContextMenu(
      context: context,
      ref: ref,
      track: _track,
      queue: widget.queue,
      globalPosition: box.localToGlobal(box.size.bottomLeft(Offset.zero)),
    );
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
    final comments = Fmt.count(widget.post.comments);
    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              WaveChip(
                icon: liked ? WaveIcons.heartFill : WaveIcons.heart,
                label: likes,
                selected: liked,
                semanticLabel: '${liked ? 'Unlike' : 'Like'}, $likes likes',
                onTap: _toggleLike,
              ),
              WaveChip(
                icon: WaveIcons.repost,
                label: reposts,
                selected: reposted,
                semanticLabel:
                    '${reposted ? 'Undo repost' : 'Repost'}, $reposts reposts',
                onTap: _toggleRepost,
              ),
              WaveChip(
                icon: WaveIcons.comment,
                label: comments,
                semanticLabel: 'Open the track, $comments comments',
                onTap: widget.onOpen,
              ),
              WaveIconButton(
                key: _more,
                icon: WaveIcons.more,
                label: 'More',
                semanticLabel: 'More for ${_track.title}',
                size: 18,
                box: 34,
                onTap: _menu,
              ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: Text(
            _about(_track),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.numbers,
          ),
        ),
      ],
    );
  }

  String _about(Track track) => [
    if (track.genre.isNotEmpty) '#${track.genre}',
    '${Fmt.count(track.plays)} plays',
  ].join(', ');
}
