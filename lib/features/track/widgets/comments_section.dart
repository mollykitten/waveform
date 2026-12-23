import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_shape.dart';
import '../../../app/theme/wave_type.dart';
import '../../../shared/format.dart';
import '../../../shared/models/comment.dart';
import '../../../shared/ui/ui.dart';
import '../../player/player_controller.dart';

/// The comments in the order of the track. The one the track has just reached
/// is lit up; its time plays the track from there.
class CommentsSection extends StatefulWidget {
  const CommentsSection({
    super.key,
    required this.trackId,
    required this.comments,
    required this.onPlayFrom,
  });

  /// Sorted by time.
  final List<Comment> comments;
  final String trackId;
  final ValueChanged<Comment> onPlayFrom;

  /// How many the API gives at most; there may be more on the site.
  static const int most = 40;

  @override
  State<CommentsSection> createState() => _CommentsSectionState();
}

class _CommentsSectionState extends State<CommentsSection> {
  static const _folded = 6;
  bool _open = false;

  String get _title => switch (widget.comments.length) {
    0 => 'Comments',
    1 => '1 comment',
    >= CommentsSection.most => '${CommentsSection.most}+ comments',
    final count => '$count comments',
  };

  @override
  Widget build(BuildContext context) {
    final all = widget.comments;
    final shown = _open ? all : all.take(_folded).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(child: SectionHeader(title: _title)),
            if (all.length > 1)
              Text('In track order', style: context.type.small),
          ],
        ),
        const SizedBox(height: WaveShape.headerGap - 7),
        if (all.isEmpty)
          const EmptyState(icon: WaveIcons.comment, title: 'No comments yet'),
        for (final comment in shown)
          _CommentRow(
            key: ValueKey(comment.id),
            comment: comment,
            comments: all,
            trackId: widget.trackId,
            onPlayFrom: () => widget.onPlayFrom(comment),
          ),
        if (all.length > _folded)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: WaveButton(
                label: _open
                    ? 'Show less'
                    : 'Show ${all.length - _folded} more',
                onTap: () => setState(() => _open = !_open),
              ),
            ),
          ),
      ],
    );
  }
}

class _CommentRow extends ConsumerWidget {
  const _CommentRow({
    super.key,
    required this.comment,
    required this.comments,
    required this.trackId,
    required this.onPlayFrom,
  });

  final Comment comment;
  final List<Comment> comments;
  final String trackId;
  final VoidCallback onPlayFrom;

  /// How long a comment stays lit when no other one follows.
  static const _lit = Duration(seconds: 10);

  bool _isNow(PlayerState player) {
    if (player.track?.id != trackId) return false;
    final at = player.position.inMilliseconds;
    if (at < comment.timecodeMs) return false;
    if (at - comment.timecodeMs > _lit.inMilliseconds) return false;
    return comments.lastWhere((c) => c.timecodeMs <= at).id == comment.id;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(playerControllerProvider.select(_isNow));
    final type = context.type;
    final time = Fmt.time(Duration(milliseconds: comment.timecodeMs));
    return HoverRow(
      height: null,
      selected: now,
      bleed: 12,
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        spacing: 12,
        children: [
          WaveAvatar(name: comment.author),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  comment.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.small,
                ),
                Text(
                  comment.text,
                  style: (now ? type.bodyStrong : type.body).copyWith(
                    fontSize: 15,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          WavePressable(
            onTap: onPlayFrom,
            label: 'Play from $time',
            radius: WaveShape.radiusThumb,
            builder: (context, states) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                time,
                style: type.numbers.copyWith(
                  color: states.hovered || states.focused
                      ? context.colors.textHi
                      : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
