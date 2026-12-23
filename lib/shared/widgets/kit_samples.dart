import 'package:flutter/material.dart';

import '../../app/theme/wave_shape.dart';
import '../models/collection.dart';
import '../models/track.dart';
import '../ui/ui.dart';
import 'collection_card.dart';
import 'collection_row.dart';
import 'media_carousel.dart';
import 'track_row.dart';
import 'view_toggle.dart';
import 'waveform_view.dart';

Track _track(
  String id,
  String title,
  String artist, {
  int seconds = 227,
  int plays = 129000,
  bool goPlus = false,
}) => Track(
  id: id,
  title: title,
  artist: artist,
  durationMs: seconds * 1000,
  likes: 0,
  reposts: 0,
  plays: plays,
  goPlus: goPlus,
  waveform: Track.generateWaveform(id.hashCode),
);

/// Tracks of the `/kit` screen; the first one is the playing one in snapshots.
final kitTracks = [
  _track('kit-1', 'Ледоход', 'Соня Верт', seconds: 252, plays: 341000),
  _track('kit-2', 'Halogen', 'Ines Okafor', plays: 1200000),
  _track(
    'kit-3',
    'A title that is much longer than any row could ever hold, with a remix '
        'and a premiere on top of it (Halla b2b Orr extended version)',
    'Basement Tariq and a long list of guests who all wanted to be named',
    seconds: 5727,
    plays: 48,
    goPlus: true,
  ),
];

const _collections = [
  Collection(
    id: 'kit-p1',
    title: 'Ночные поезда',
    subtitle: '24 tracks',
    kind: CollectionKind.playlist,
  ),
  Collection(
    id: 'kit-p2',
    title: 'Soft Machines, Hard Floors and Other Long Names',
    subtitle: 'Palmares Kid, 2026',
    kind: CollectionKind.album,
  ),
  Collection(
    id: 'kit-t1',
    title: 'Halogen',
    subtitle: 'Ines Okafor',
    kind: CollectionKind.playlist,
    target: CollectionTarget.track,
  ),
  Collection(
    id: 'kit-s1',
    title: 'Station',
    subtitle: 'Based on Ines Okafor',
    kind: CollectionKind.station,
  ),
  Collection(
    id: 'kit-a1',
    title: 'Дом 19',
    subtitle: '',
    kind: CollectionKind.playlist,
    target: CollectionTarget.artist,
  ),
];

/// Rows and tiles in every state, for `/kit`.
class TrackSamples extends StatelessWidget {
  const TrackSamples({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: WaveShape.headerGap,
    children: [
      const SectionHeader(title: 'Tracks'),
      Column(
        children: [
          for (final (i, track) in kitTracks.indexed)
            TrackRow(
              track: track,
              queue: kitTracks,
              index: i + 1,
              showPlays: true,
              trailing: const ['today', '3 days ago', '14 Dec'][i],
            ),
          WaveForceStates(
            hovered: true,
            child: TrackRow(
              track: kitTracks[1],
              index: 4,
              showPlays: true,
              onRemove: () {},
            ),
          ),
        ],
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 420,
          child: Column(
            children: [for (final track in kitTracks) TrackRow(track: track)],
          ),
        ),
      ),
      const SizedBox(height: WaveShape.headerGap),
      const SectionHeader(title: 'Waveforms', trailing: ViewToggle()),
      const SizedBox(height: WaveShape.headerGap),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 480,
          child: WaveformView(
            bars: kitTracks.first.waveform,
            progress: 0.39,
            buffered: 0.7,
            height: 136,
            mirrored: true,
            duration: kitTracks.first.duration,
            onSeek: (_) {},
            comments: const [
              WaveformComment(fraction: 0.055, name: 'Марта'),
              WaveformComment(fraction: 0.15, name: 'Jon', text: 'that drop'),
              WaveformComment(fraction: 0.28, name: 'Sasha'),
              WaveformComment(fraction: 0.52, name: 'Basement Tariq'),
              WaveformComment(fraction: 0.805, name: 'Ines Okafor'),
            ],
          ),
        ),
      ),
      WaveformView(
        bars: kitTracks[1].waveform,
        progress: 0.3,
        buffered: 0.6,
        height: 28,
        duration: kitTracks[1].duration,
        onSeek: (_) {},
      ),
      const SizedBox(height: 28, child: WaveformView(bars: [])),
      const SizedBox(height: WaveShape.headerGap),
      const SectionHeader(title: 'Tiles'),
      CoverGrid(
        children: [
          for (final item in _collections) CollectionCard(item: item),
          WaveForceStates(
            hovered: true,
            child: CollectionCard(item: _collections.first),
          ),
        ],
      ),
      const SizedBox(height: WaveShape.headerGap),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 620,
          child: MediaCarousel(
            title: 'Carousel',
            height: 206,
            onSeeAll: () {},
            children: [
              for (final item in _collections) CollectionCard(item: item),
            ],
          ),
        ),
      ),
      for (final item in _collections.take(3)) CollectionRow(item: item),
    ],
  );
}
