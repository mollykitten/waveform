import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell/page_frame.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/feeds.dart';
import '../../core/api/soundcloud_api.dart';
import '../../shared/format.dart';
import '../../shared/models/comment.dart';
import '../../shared/models/track.dart';
import '../../shared/ui/ui.dart';
import '../player/player_controller.dart';
import 'play_from.dart';
import 'widgets/comments_section.dart';
import 'widgets/folded_text.dart';
import 'widgets/related_tracks.dart';
import 'widgets/track_actions.dart';
import 'widgets/track_header.dart';
import 'widgets/track_rail.dart';

/// A track: its waveform, comments and what is around it.
class TrackScreen extends ConsumerStatefulWidget {
  const TrackScreen({super.key, required this.trackId});

  final String trackId;

  @override
  ConsumerState<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends ConsumerState<TrackScreen> {
  /// Asked to try again, and no answer yet.
  bool _trying = false;

  @override
  void didUpdateWidget(TrackScreen old) {
    super.didUpdateWidget(old);
    if (old.trackId != widget.trackId) _trying = false;
  }

  @override
  Widget build(BuildContext context) {
    final trackId = widget.trackId;
    // The page of the playing track goes along with the player. A page the
    // user opened while something else plays stays where it is.
    ref.listen(playerControllerProvider.select((s) => s.track), (prev, next) {
      if (prev?.id == trackId && next != null && next.id != trackId) {
        context.go('/track/${next.id}');
      }
    });
    final provider = trackDetailProvider(trackId);
    ref.listen(provider, (prev, next) {
      if (!_trying) return;
      if (next.hasValue || !identical(next.error, prev?.error)) {
        setState(() => _trying = false);
      }
    });
    final detail = ref.watch(provider);
    // Riverpod goes on trying by itself for half a minute, "loading" all along.
    if (detail.hasError && !detail.hasValue && !_trying) {
      return PageFrame(
        child: EmptyState(
          icon: WaveIcons.offline,
          title: "Couldn't load this track",
          actionLabel: 'Try again',
          onAction: () {
            setState(() => _trying = true);
            ref.invalidate(provider);
          },
        ),
      );
    }
    final value = detail.value;
    return PageFrame(
      maxWidth: 1100,
      rail: TrackRail(detail: value),
      child: _TrackPage(
        // The scroll offset and open sections belong to one track.
        key: ValueKey(trackId),
        trackId: trackId,
        detail: value,
        track: value?.track ?? _known(trackId),
      ),
    );
  }

  /// What the player already knows, to show before the page has loaded.
  Track? _known(String trackId) => ref
      .read(playerControllerProvider.notifier)
      .queueSnapshot
      .where((track) => track.id == trackId)
      .firstOrNull;
}

class _TrackPage extends ConsumerWidget {
  const _TrackPage({
    super.key,
    required this.trackId,
    required this.detail,
    required this.track,
  });

  final String trackId;
  final TrackDetail? detail;
  final Track? track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = this.detail;
    final track = this.track;
    final queue = [?track, ...?detail?.related];
    final comments = [...?detail?.comments]
      ..sort((a, b) => a.timecodeMs.compareTo(b.timecodeMs));

    void play() {
      final player = ref.read(playerControllerProvider.notifier);
      if (ref.read(playerControllerProvider).track?.id == trackId) {
        player.toggle();
      } else if (track != null) {
        player.play(track, queue: queueFor(player, track, queue));
      }
    }

    void playComment(Comment comment) {
      if (track == null) return;
      playFrom(
        context,
        track,
        position: Duration(milliseconds: comment.timecodeMs),
        queue: queue,
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        WaveShape.pagePad,
        10,
        WaveShape.pagePad,
        40,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 22,
        children: [
          TrackHeader(
            trackId: trackId,
            track: track,
            bars: detail?.track.waveform ?? const [],
            comments: comments,
            onPlay: track == null ? null : play,
            onComment: playComment,
          ),
          WaveSwap(
            id: detail != null,
            child: detail == null
                ? const _BodySkeleton()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 22,
                    children: [
                      TrackActions(track: detail.track),
                      _About(track: detail.track),
                      CommentsSection(
                        trackId: trackId,
                        comments: comments,
                        onPlayFrom: playComment,
                      ),
                      if (detail.related.isNotEmpty)
                        RelatedTracks(tracks: detail.related, queue: queue),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// The description, then the genre, the age and the plays.
class _About extends StatelessWidget {
  const _About({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final facts = [
      if (track.genre.isNotEmpty) track.genre,
      if (track.postedAt.isNotEmpty) 'posted ${track.postedAt}',
      '${Fmt.count(track.plays)} plays',
    ].join(', ');
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            if (track.description.trim().isNotEmpty)
              FoldedText(
                track.description,
                lines: 5,
                style: context.type.body.copyWith(fontSize: 15),
              ),
            Text(
              facts[0].toUpperCase() + facts.substring(1),
              style: context.type.small,
            ),
          ],
        ),
      ),
    );
  }
}

class _BodySkeleton extends StatelessWidget {
  const _BodySkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 22,
    children: [
      Row(
        spacing: 8,
        children: [
          WaveSkeleton(width: 80, height: 34, radius: WaveShape.radiusControl),
          WaveSkeleton(width: 72, height: 34, radius: WaveShape.radiusControl),
          WaveSkeleton(width: 106, height: 34, radius: WaveShape.radiusControl),
        ],
      ),
      WaveSkeleton(width: 420, height: 16),
      WaveSkeleton(width: 140, height: 20),
      WaveSkeleton(height: 40, radius: WaveShape.radiusControl),
      WaveSkeleton(height: 40, radius: WaveShape.radiusControl),
    ],
  );
}
