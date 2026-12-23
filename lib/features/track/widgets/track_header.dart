import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_shape.dart';
import '../../../app/theme/wave_type.dart';
import '../../../shared/models/comment.dart';
import '../../../shared/models/track.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/cover_art.dart';
import '../../../shared/widgets/cover_hero.dart';
import '../../../shared/widgets/go_plus_badge.dart';
import '../../../shared/widgets/selectable_block.dart';
import '../../player/player_controller.dart';
import 'track_waveform.dart';

/// Play, title and waveform on the left, the cover on the right. The cover and
/// the waveform stay in place while the track loads: the cover is where the
/// one that was clicked lands, and the waveform grows out of its line.
class TrackHeader extends StatelessWidget {
  const TrackHeader({
    super.key,
    required this.trackId,
    required this.track,
    required this.bars,
    required this.comments,
    required this.onPlay,
    required this.onComment,
  });

  final String trackId;

  /// Null while nothing is known about it.
  final Track? track;
  final List<double> bars;
  final List<Comment> comments;
  final VoidCallback? onPlay;
  final ValueChanged<Comment> onComment;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (_, box) => _build(box.maxWidth));

  /// By the width of the page, not of the window: the right column takes its
  /// part. 202 of 656 and 288 of 796, as drawn.
  Widget _build(double width) {
    final track = this.track;
    final side = (202 + (width - 656) * 0.61).clamp(150.0, 288.0);
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 26,
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: side),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: WaveSwap(
                      id: track?.id,
                      child: track == null
                          ? const _TitleSkeleton()
                          : _Title(
                              track: track,
                              onPlay: onPlay,
                              narrow: width < 600,
                            ),
                    ),
                  ),
                  TrackWaveform(
                    trackId: trackId,
                    bars: bars,
                    duration: track?.duration ?? Duration.zero,
                    comments: comments,
                    onComment: onComment,
                  ),
                ],
              ),
            ),
          ),
          CoverHero(
            tag: 'cover-track-$trackId',
            page: true,
            child: CoverArt(
              seed: trackId,
              imageUrl: track?.coverUrl,
              size: side,
              radius: WaveShape.radiusCover,
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends ConsumerWidget {
  const _Title({
    required this.track,
    required this.onPlay,
    required this.narrow,
  });

  final Track track;
  final VoidCallback? onPlay;
  final bool narrow;

  /// Longer titles are set smaller, or they would push the waveform down.
  int get _long => narrow ? 20 : 40;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(
      playerControllerProvider.select(
        (player) => player.track?.id == track.id && player.isPlaying,
      ),
    );
    final type = context.type;
    final style = track.title.length > _long
        ? type.title.copyWith(fontSize: 26, letterSpacing: -0.52)
        : type.title.copyWith(fontSize: 38, letterSpacing: -0.76);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 18,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: WavePlayButton(
            playing: playing,
            size: 60,
            accent: true,
            onTap: onPlay,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              SelectableBlock(
                child: Semantics(
                  header: true,
                  child: Text(
                    track.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
              ),
              Row(
                spacing: 10,
                children: [
                  Flexible(
                    child: WaveLink(
                      text: track.artist,
                      style: type.body.copyWith(
                        fontSize: 16,
                        color: context.colors.textMid,
                      ),
                      onTap: () => context.push(
                        '/artist/${Uri.encodeComponent(track.artistHandle)}',
                      ),
                    ),
                  ),
                  if (track.goPlus) const GoPlusBadge(),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TitleSkeleton extends StatelessWidget {
  const _TitleSkeleton();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 3),
    child: Row(
      spacing: 18,
      children: [
        WaveSkeleton(height: 60, circle: true),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              WaveSkeleton(width: 260, height: 32),
              WaveSkeleton(width: 120, height: 16),
            ],
          ),
        ),
      ],
    ),
  );
}
