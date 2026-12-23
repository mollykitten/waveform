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

/// Play, title and waveform on the left, the cover on the right; on a narrow
/// page the cover comes first and the waveform takes a row. The cover and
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

  /// Narrower pages have the cover beside the title and the waveform under
  /// both. Next to the cover it would come out lower than the column of the
  /// title and the waveform, with a hole below.
  static const _stackedBelow = 720.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 4),
    // By the width of the page, not of the window: the right column takes its
    // part.
    child: LayoutBuilder(
      builder: (_, box) => box.maxWidth < _stackedBelow
          ? _stacked(box.maxWidth)
          : _sideBySide(box.maxWidth),
    ),
  );

  Widget _stacked(double width) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 20,
    children: [
      Row(
        spacing: 22,
        children: [
          _cover((width * 0.3).clamp(140.0, 200.0)),
          Expanded(child: _title(narrow: width < 600)),
        ],
      ),
      _waveform(),
    ],
  );

  /// 288 of 796, as drawn.
  Widget _sideBySide(double width) {
    final side = (288 + (width - 796) * 0.61).clamp(240.0, 288.0);
    return Row(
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
                  child: _title(),
                ),
                _waveform(),
              ],
            ),
          ),
        ),
        _cover(side),
      ],
    );
  }

  Widget _title({bool narrow = false}) {
    final track = this.track;
    return WaveSwap(
      id: track?.id,
      child: track == null
          ? const _TitleSkeleton()
          : _Title(track: track, onPlay: onPlay, narrow: narrow),
    );
  }

  Widget _waveform() => TrackWaveform(
    trackId: trackId,
    bars: bars,
    duration: track?.duration ?? Duration.zero,
    comments: comments,
    onComment: onComment,
  );

  Widget _cover(double side) => CoverHero(
    tag: 'cover-track-$trackId',
    page: true,
    child: CoverArt(
      seed: trackId,
      imageUrl: track?.coverUrl,
      size: side,
      radius: WaveShape.radiusCover,
    ),
  );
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
  double get _size {
    final long = track.title.length > (narrow ? 20 : 40);
    if (narrow) return long ? 24 : 30;
    return long ? 26 : 38;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(
      playerControllerProvider.select(
        (player) => player.track?.id == track.id && player.isPlaying,
      ),
    );
    final type = context.type;
    final style = type.title.copyWith(
      fontSize: _size,
      letterSpacing: -0.02 * _size,
    );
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
