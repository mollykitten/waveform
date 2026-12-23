import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_type.dart';
import '../../../shared/format.dart';
import '../../../shared/models/comment.dart';
import '../../../shared/widgets/waveform_view.dart';
import '../../player/player_controller.dart';

/// The big waveform of the page with the times under it. Kept apart from the
/// rest of the page, as it changes several times a second.
class TrackWaveform extends ConsumerWidget {
  const TrackWaveform({
    super.key,
    required this.trackId,
    required this.bars,
    required this.duration,
    required this.comments,
    required this.onComment,
  });

  static const double height = 136;

  final String trackId;

  /// Empty while the track loads.
  final List<double> bars;
  final Duration duration;
  final List<Comment> comments;
  final ValueChanged<Comment> onComment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (progress, buffered, position) = ref.watch(
      playerControllerProvider.select(
        (player) => player.track?.id == trackId
            ? (player.progress, player.bufferedFraction, player.position)
            : (0.0, 0.0, null),
      ),
    );
    final times = context.type.numbers.copyWith(
      fontSize: 14,
      color: context.colors.textHi,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        WaveformView(
          bars: bars,
          progress: progress,
          buffered: buffered,
          height: height,
          mirrored: true,
          duration: duration == Duration.zero ? null : duration,
          comments: [
            for (final comment in comments)
              WaveformComment(
                fraction: comment.fraction(duration.inMilliseconds),
                name: comment.author,
                onTap: () => onComment(comment),
              ),
          ],
          onSeek: position == null
              ? null
              : ref.read(playerControllerProvider.notifier).seekFraction,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(Fmt.time(position ?? Duration.zero), style: times),
            Text(
              duration == Duration.zero ? '' : Fmt.time(duration),
              style: times,
            ),
          ],
        ),
      ],
    );
  }
}
