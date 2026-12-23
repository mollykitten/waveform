import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/liked_tracks.dart';
import '../../features/player/player_controller.dart';
import '../action_feedback.dart';
import '../format.dart';
import '../models/track.dart';
import '../ui/ui.dart';
import 'cover_art.dart';
import 'cover_hero.dart';
import 'go_plus_badge.dart';
import 'live_waveform.dart';
import 'track_context_menu.dart';

/// A track in a list, 48 px high. A click beside the text plays it, the title
/// and the cover open the track, the name opens the artist.
///
/// Under [wideFrom] px the waveform and the plays are left out.
class TrackRow extends ConsumerStatefulWidget {
  const TrackRow({
    super.key,
    required this.track,
    this.queue,
    this.index,
    this.showWaveform = true,
    this.showPlays = false,
    this.trailing,
    this.onRemove,
  });

  static const double wideFrom = 760;

  final Track track;

  /// The list to go on with after this track.
  final List<Track>? queue;

  /// A number to show where the play icon is.
  final int? index;
  final bool showWaveform;
  final bool showPlays;

  /// A short note before the heart, for example the date of the like.
  final String? trailing;

  /// Adds a button that takes the track off the list.
  final VoidCallback? onRemove;

  @override
  ConsumerState<TrackRow> createState() => _TrackRowState();
}

class _TrackRowState extends ConsumerState<TrackRow> {
  final _cover = GlobalKey<CoverHeroState>();

  Track get _track => widget.track;

  void _play() {
    final player = ref.read(playerControllerProvider.notifier);
    if (ref.read(playerControllerProvider).track?.id == _track.id) {
      player.toggle();
    } else {
      player.play(_track, queue: widget.queue);
    }
  }

  void _openTrack() {
    _cover.currentState?.depart();
    context.push('/track/${_track.id}');
  }

  void _openArtist() =>
      context.push('/artist/${Uri.encodeComponent(_track.artistHandle)}');

  void _menu(Offset position) => showTrackContextMenu(
    context: context,
    ref: ref,
    track: _track,
    queue: widget.queue,
    globalPosition: position,
  );

  @override
  Widget build(BuildContext context) {
    // Not the whole player: it changes several times a second.
    final (current, playing) = ref.watch(
      playerControllerProvider.select((player) {
        final current = player.track?.id == _track.id;
        return (current, current && player.isPlaying);
      }),
    );
    // Rows grow with the text size of the system.
    final scale = _textScale(context);
    return HoverRow(
      height: 48 * scale,
      selected: current,
      passive: true,
      bleed: 8,
      padding: EdgeInsets.zero,
      onTap: _play,
      onSecondaryTap: _menu,
      builder: (context, hovered) => LayoutBuilder(
        builder: (context, constraints) => _content(
          context,
          width: constraints.maxWidth,
          hovered: hovered,
          current: current,
          playing: playing,
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context, {
    required double width,
    required bool hovered,
    required bool current,
    required bool playing,
  }) {
    final scale = _textScale(context);
    final wide = width >= TrackRow.wideFrom;
    final waveform = wide && widget.showWaveform;
    final plays = wide && widget.showPlays;
    final trailing = width >= 560 ? widget.trailing : null;
    final remove = widget.onRemove;

    // The title and the waveform start at 180 and 220 and share what is left.
    var free = width - 30 - 12 - 36 - 12 - 12 - 30 - 12 - 42 * scale - 12 - 400;
    if (plays) free -= 64 * scale + 12;
    if (trailing != null) free -= 96 * scale + 12;
    if (remove != null) free -= 30 + 12;

    return Row(
      spacing: 12,
      children: [
        _Lead(
          index: widget.index,
          title: _track.title,
          hovered: hovered,
          current: current,
          playing: playing,
          onTap: _play,
        ),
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
                size: 36,
              ),
            ),
          ),
        ),
        Expanded(
          child: _Names(
            track: _track,
            onTrack: _openTrack,
            onArtist: _openArtist,
          ),
        ),
        if (waveform)
          SizedBox(
            width: math.max(80, 220 + free / 2),
            child: _RowWaveform(
              key: ValueKey(_track.id),
              track: _track,
              current: current,
            ),
          ),
        if (plays) _Note(Fmt.count(_track.plays), width: 64 * scale),
        if (trailing != null) _Note(trailing, width: 96 * scale),
        _Like(key: ValueKey('like-${_track.id}'), track: _track),
        if (remove != null)
          HoverReveal(
            visible: hovered,
            grow: false,
            child: WaveIconButton(
              key: const ValueKey('row-remove'),
              icon: WaveIcons.close,
              label: 'Remove',
              semanticLabel: 'Remove ${_track.title}',
              size: 16,
              box: 30,
              onTap: remove,
            ),
          ),
        SizedBox(
          width: 42 * scale,
          // Hours reach into the gap instead of moving the columns.
          child: OverflowBox(
            alignment: Alignment.centerRight,
            minWidth: 0,
            maxWidth: 56 * scale,
            child: Text(
              Fmt.time(_track.duration),
              maxLines: 1,
              style: context.type.numbers,
            ),
          ),
        ),
      ],
    );
  }
}

double _textScale(BuildContext context) =>
    math.max(1, MediaQuery.textScalerOf(context).scale(13) / 13);

/// The number of the row, or its play button.
class _Lead extends StatelessWidget {
  const _Lead({
    required this.index,
    required this.title,
    required this.hovered,
    required this.current,
    required this.playing,
    required this.onTap,
  });

  final int? index;
  final String title;
  final bool hovered;
  final bool current;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final numbered = index != null && !current && !hovered;
    final duration = WaveInput.keyboard ? Duration.zero : WaveMotion.hover;
    return WavePressable(
      onTap: onTap,
      label: '${playing ? 'Pause' : 'Play'} $title',
      builder: (context, _) => SizedBox.square(
        dimension: 30,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (index != null)
              AnimatedOpacity(
                opacity: numbered ? 1 : 0,
                duration: duration,
                child: Text(
                  '$index',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: context.type.numbers,
                ),
              ),
            AnimatedOpacity(
              opacity: numbered ? 0 : 1,
              duration: duration,
              child: WavePlayPauseIcon(
                playing: playing,
                size: 15,
                color: current
                    ? colors.accent
                    : hovered
                    ? colors.textHi
                    : colors.textMid,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Names extends StatelessWidget {
  const _Names({
    required this.track,
    required this.onTrack,
    required this.onArtist,
  });

  final Track track;
  final VoidCallback onTrack;
  final VoidCallback onArtist;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        spacing: 8,
        children: [
          Flexible(
            child: WaveLink(
              text: track.title,
              style: context.type.bodyStrong,
              onTap: onTrack,
            ),
          ),
          if (track.goPlus) const GoPlusBadge(),
        ],
      ),
      WaveLink(text: track.artist, onTap: onArtist),
    ],
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text, {required this.width});

  final String text;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.type.numbers,
    ),
  );
}

/// Apart from the row, so that only it follows the position.
class _RowWaveform extends ConsumerWidget {
  const _RowWaveform({super.key, required this.track, required this.current});

  final Track track;
  final bool current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (progress, buffered) = current
        ? ref.watch(
            playerControllerProvider.select(
              (player) => (player.progress, player.bufferedFraction),
            ),
          )
        : (0.0, 0.0);
    return LiveWaveform(
      waveformUrl: track.waveformUrl,
      fallbackBars: track.waveform,
      progress: progress,
      buffered: buffered,
      height: 22,
      duration: track.duration,
      onSeek: current
          ? ref.read(playerControllerProvider.notifier).seekFraction
          : null,
    );
  }
}

class _Like extends ConsumerWidget {
  const _Like({super.key, required this.track});

  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(
      likedTracksProvider.select((ids) => ids.contains(track.id)),
    );
    return WaveLikeButton(
      liked: liked,
      size: 17,
      box: 30,
      label: '${liked ? 'Unlike' : 'Like'} ${track.title}',
      onTap: () async {
        final outcome = await ref
            .read(likedTracksProvider.notifier)
            .toggle(track.id, track: track);
        if (context.mounted) showLikeOutcome(context, outcome);
      },
    );
  }
}
