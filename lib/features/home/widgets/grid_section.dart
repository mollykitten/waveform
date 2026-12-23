import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/wave_shape.dart';
import '../../../shared/models/collection.dart';
import '../../../shared/models/track.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/collection_card.dart';
import '../../../shared/widgets/track_row.dart';

/// A titled block of equal columns that shows only its first rows.
///
/// "See all" leads to [onSeeAll]. Without a page to go to it unfolds the rest
/// in place, and is there only when something is left out.
class GridSection extends StatefulWidget {
  /// Covers in one row.
  const GridSection.covers({
    super.key,
    required this.title,
    required this.count,
    required this.itemBuilder,
    this.onSeeAll,
    this.minWidth = 128,
  }) : gap = WaveShape.tileGap,
       runGap = WaveShape.tileGap,
       headerGap = WaveShape.headerGap,
       rows = _oneRow;

  /// Track rows, in columns where there is room.
  const GridSection.tracks({
    super.key,
    required this.title,
    required this.count,
    required this.itemBuilder,
    required this.rows,
    this.onSeeAll,
  }) : minWidth = 330,
       gap = 36,
       runGap = 0,
       headerGap = 6;

  final String title;
  final int count;
  final IndexedWidgetBuilder itemBuilder;
  final VoidCallback? onSeeAll;
  final double minWidth;
  final double gap;
  final double runGap;
  final double headerGap;

  /// How many rows to show at this number of columns.
  final int Function(int columns) rows;

  static int _oneRow(int columns) => 1;

  @override
  State<GridSection> createState() => _GridSectionState();
}

class _GridSectionState extends State<GridSection> {
  bool _open = false;

  /// The page forgets sections that are far off screen; this outlives them.
  Object get _place => ('unfolded', widget.title);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final kept = PageStorage.maybeOf(
      context,
    )?.readState(context, identifier: _place);
    if (kept is bool) _open = kept;
  }

  void _toggle() {
    setState(() => _open = !_open);
    PageStorage.maybeOf(
      context,
    )?.writeState(context, _open, identifier: _place);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = gridColumns(
        constraints.maxWidth,
        widget.minWidth,
        widget.gap,
      );
      final fits = columns * widget.rows(columns);
      final folds = widget.onSeeAll == null && widget.count > fits;
      final shown = folds && _open
          ? widget.count
          : math.min(widget.count, fits);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: widget.title,
            actionLabel: widget.onSeeAll != null
                ? 'See all'
                : folds
                ? (_open ? 'Show less' : 'See all')
                : null,
            onAction: widget.onSeeAll ?? _toggle,
          ),
          SizedBox(height: widget.headerGap),
          for (var from = 0; from < shown; from += columns) ...[
            if (from > 0) SizedBox(height: widget.runGap),
            _GridLine(
              gap: widget.gap,
              children: [
                for (var i = from; i < from + columns; i++)
                  i < shown ? widget.itemBuilder(context, i) : const SizedBox(),
              ],
            ),
          ],
        ],
      );
    },
  );
}

class _GridLine extends StatelessWidget {
  const _GridLine({required this.gap, required this.children});

  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: gap,
    children: [for (final child in children) Expanded(child: child)],
  );
}

/// How many columns of [minWidth] or wider fit into [width].
int gridColumns(double width, double minWidth, double gap) =>
    math.max(1, ((width + gap) / (minWidth + gap)).floor());

/// A shelf of SoundCloud under its own title. Takes no room when empty.
class ShelfSection extends StatelessWidget {
  const ShelfSection({
    super.key,
    required this.title,
    required this.items,
    this.onSeeAll,
    this.minWidth = 128,
  });

  final String title;
  final List<Collection> items;
  final VoidCallback? onSeeAll;
  final double minWidth;

  @override
  Widget build(BuildContext context) => GridSection.covers(
    title: title,
    count: items.length,
    minWidth: minWidth,
    onSeeAll: onSeeAll,
    itemBuilder: (_, i) => CollectionCard(item: items[i]),
  );
}

/// Track rows under a title, with [tracks] as their queue.
class TracksSection extends StatelessWidget {
  const TracksSection({
    super.key,
    required this.title,
    required this.tracks,
    required this.rows,
    this.numbered = false,
    this.onSeeAll,
  });

  final String title;
  final List<Track> tracks;
  final int Function(int columns) rows;

  /// Shows the place of each track.
  final bool numbered;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) => GridSection.tracks(
    title: title,
    count: tracks.length,
    rows: rows,
    onSeeAll: onSeeAll,
    itemBuilder: (_, i) => TrackRow(
      key: ValueKey(tracks[i].id),
      track: tracks[i],
      queue: tracks,
      index: numbered ? i + 1 : null,
      showWaveform: false,
    ),
  );
}

/// The shape of a [GridSection] of covers while it loads.
class CoversSkeleton extends StatelessWidget {
  const CoversSkeleton({super.key, this.minWidth = 128, this.round = false});

  final double minWidth;
  final bool round;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = WaveShape.tileGap;
      final columns = gridColumns(constraints.maxWidth, minWidth, gap);
      final side = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const WaveSkeleton(width: 190, height: 20),
          const SizedBox(height: WaveShape.headerGap + 6),
          Row(
            spacing: gap,
            children: [
              for (var i = 0; i < columns; i++)
                WaveSkeleton(
                  width: side,
                  height: side,
                  circle: round,
                  radius: WaveShape.radiusCover,
                ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            spacing: gap,
            children: [
              for (var i = 0; i < columns; i++)
                SizedBox(
                  width: side,
                  child: Align(
                    alignment: round
                        ? Alignment.center
                        : AlignmentDirectional.centerStart,
                    child: WaveSkeleton(width: side * 0.7, height: 14),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
      );
    },
  );
}

/// The shape of a [TracksSection] while it loads.
class TracksSkeleton extends StatelessWidget {
  const TracksSkeleton({super.key, required this.rows});

  final int Function(int columns) rows;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = gridColumns(constraints.maxWidth, 330, 36);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const WaveSkeleton(width: 170, height: 20),
          const SizedBox(height: 14),
          for (var row = 0; row < rows(columns); row++)
            _GridLine(
              gap: 36,
              children: [
                for (var i = 0; i < columns; i++) const _TrackSkeleton(),
              ],
            ),
        ],
      );
    },
  );
}

class _TrackSkeleton extends StatelessWidget {
  const _TrackSkeleton();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 48,
    child: Row(
      children: [
        SizedBox(width: 42),
        WaveSkeleton(width: 36, height: 36),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              FractionallySizedBox(
                widthFactor: 0.6,
                child: WaveSkeleton(height: 12),
              ),
              FractionallySizedBox(
                widthFactor: 0.35,
                child: WaveSkeleton(height: 10),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
