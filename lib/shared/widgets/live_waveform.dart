import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/waveform_samples.dart';
import 'waveform_view.dart';

/// [WaveformView] that loads the shape of the track from [waveformUrl]; the
/// cache is shared. A resting line while it loads, [fallbackBars] when there is
/// nothing to load or it failed.
class LiveWaveform extends ConsumerWidget {
  const LiveWaveform({
    super.key,
    required this.waveformUrl,
    required this.fallbackBars,
    this.progress = 0,
    this.buffered = 0,
    this.onSeek,
    this.height = 64,
    this.duration,
    this.mirrored = false,
    this.comments = const [],
    this.markers = const [],
  });

  final String? waveformUrl;
  final List<double> fallbackBars;
  final double progress;
  final double buffered;
  final ValueChanged<double>? onSeek;
  final double height;
  final Duration? duration;
  final bool mirrored;
  final List<WaveformComment> comments;
  final List<double> markers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = waveformUrl;
    final bars = url == null || url.isEmpty
        ? fallbackBars
        : ref
              .watch(waveformSamplesProvider(url))
              .when(
                data: (samples) => samples ?? fallbackBars,
                error: (_, _) => fallbackBars,
                loading: () => const <double>[],
              );
    return WaveformView(
      bars: bars,
      progress: progress,
      buffered: buffered,
      onSeek: onSeek,
      height: height,
      duration: duration,
      mirrored: mirrored,
      comments: comments,
      markers: markers,
    );
  }
}
