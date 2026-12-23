import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/feeds.dart';
import '../../features/auth/login_dialog.dart';
import '../../features/home/home_recents.dart' show distinctTracks;
import '../../features/home/widgets/grid_section.dart';
import '../../features/home/widgets/loaded_section.dart';
import '../models/track.dart';
import '../ui/ui.dart';
import 'cover_art.dart';

/// What any personal page shows without an account: an invitation and music
/// that needs none, the chart and the shelves of SoundCloud.
///
/// It scrolls by itself and takes the whole page; put it into a `PageFrame`
/// without a rail.
class LoggedOutView extends ConsumerWidget {
  const LoggedOutView({
    super.key,
    this.title = 'Your SoundCloud, in its own window',
    this.subtitle =
        'Sign in to see your likes, playlists and the people you follow. '
        'You can also just listen.',
  });

  final String title;

  /// What signing in gives on this page.
  final String subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(homeProvider);
    final chart = distinctTracks(home.asData?.value.trending ?? const []);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        WaveShape.pagePad,
        10,
        WaveShape.pagePad,
        40,
      ),
      children: [
        _Invitation(
          title: title,
          subtitle: subtitle,
          covers: chart.take(6).toList(),
          loading: home.isLoading,
        ),
        const SizedBox(height: WaveShape.sectionGap),
        LoadedSection(
          value: home,
          failed: "Couldn't load music from SoundCloud",
          onRetry: () => ref.invalidate(homeProvider),
          skeleton: const Column(
            spacing: WaveShape.sectionGap,
            children: [
              TracksSkeleton(rows: _chartRows),
              CoversSkeleton(),
            ],
          ),
          data: (data) => Column(
            spacing: WaveShape.sectionGap,
            children: [
              if (chart.isNotEmpty)
                TracksSection(
                  title: 'Popular right now',
                  tracks: chart,
                  rows: _chartRows,
                  numbered: true,
                ),
              for (final shelf in data.shelves)
                if (shelf.items.isNotEmpty)
                  ShelfSection(title: shelf.title, items: shelf.items),
            ],
          ),
        ),
      ],
    );
  }
}

/// About nine tracks whatever the width.
int _chartRows(int columns) => (9 / columns).ceil();

class _Invitation extends StatelessWidget {
  const _Invitation({
    required this.title,
    required this.subtitle,
    required this.covers,
    required this.loading,
  });

  final String title;
  final String subtitle;
  final List<Track> covers;
  final bool loading;

  @override
  Widget build(BuildContext context) => WaveCard(
    padding: const EdgeInsets.all(26),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(330.0, constraints.maxWidth * 0.42);
        return Row(
          spacing: 30,
          children: [
            Expanded(child: _words(context)),
            // Keeps its place while the chart loads.
            if (loading || covers.length == 6)
              SizedBox(
                width: side,
                height: _Covers.heightFor(side),
                child: WaveSwap(
                  id: covers.length == 6,
                  child: covers.length == 6
                      ? _Covers(tracks: covers, width: side)
                      : const SizedBox.expand(),
                ),
              ),
          ],
        );
      },
    ),
  );

  Widget _words(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(header: true, child: Text(title, style: context.type.title)),
      const SizedBox(height: 8),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Text(
          subtitle,
          style: context.type.small.copyWith(fontSize: 15, height: 1.5),
        ),
      ),
      const SizedBox(height: 18),
      WaveButton(
        label: 'Sign in with SoundCloud',
        kind: WaveButtonKind.primary,
        height: 40,
        onTap: () => showLoginDialog(context),
      ),
    ],
  );
}

/// Six covers of the chart. The rows under them are the way to the tracks.
class _Covers extends StatelessWidget {
  const _Covers({required this.tracks, required this.width});

  static const double _gap = 8;

  static double heightFor(double width) => _side(width) * 2 + _gap;
  static double _side(double width) => (width - _gap * 2) / 3;

  final List<Track> tracks;
  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Wrap(
      spacing: _gap,
      runSpacing: _gap,
      children: [
        for (final track in tracks)
          CoverArt(
            seed: track.id,
            imageUrl: track.coverUrl,
            // Rounding must not push the third one to the next line.
            size: _side(width) - 0.01,
          ),
      ],
    ),
  );
}
