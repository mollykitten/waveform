import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/features/recommendations/widgets/wave_ribbon.dart';
import 'package:window_manager/window_manager.dart';

/// Times the frames of a playing wave on a real window and quits:
/// `flutter run --profile -d macos -t test/visual/wave_frame_benchmark.dart`
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The runner keeps its window hidden until it is asked for.
  await windowManager.ensureInitialized();
  await windowManager.setSize(const Size(1440, 900));
  await windowManager.show();
  await windowManager.focus();
  final timings = <FrameTiming>[];
  SchedulerBinding.instance.addTimingsCallback((batch) {
    timings.addAll(batch);
    if (timings.length < 700) return;
    // The first frames compile shaders and open the window.
    final steady = timings.sublist(100);
    String spread(Duration Function(FrameTiming) of) {
      final all = [for (final t in steady) of(t).inMicroseconds]..sort();
      double at(double share) => all[(all.length * share).floor()] / 1000;
      return 'p50 ${at(.5)} p95 ${at(.95)} p99 ${at(.99)} ms';
    }

    final view = PlatformDispatcher.instance.views.first;
    stdout
      ..writeln(
        'BENCH window ${view.physicalSize.width}x${view.physicalSize.height} at ${view.devicePixelRatio}',
      )
      ..writeln('BENCH build+paint ${spread((t) => t.buildDuration)}')
      ..writeln('BENCH raster ${spread((t) => t.rasterDuration)}');
    exit(0);
  });
  runApp(const _Benchmark());
}

class _Benchmark extends StatefulWidget {
  const _Benchmark();

  @override
  State<_Benchmark> createState() => _BenchmarkState();
}

class _BenchmarkState extends State<_Benchmark>
    with SingleTickerProviderStateMixin {
  final _motion = WaveRibbonMotion(open: true, playing: true);

  // Not a WaveRibbon: that one stops whenever the window loses focus.
  late final _ticker = createTicker((_) => _motion.advance(1 / 60));

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: WaveColors.dark.bg,
    // The page of a 1440x900 window; more than that is cut off.
    child: OverflowBox(
      minWidth: 1440,
      maxWidth: 1440,
      minHeight: 900,
      maxHeight: 900,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: WaveRibbonPainter(
            motion: _motion,
            colors: WaveRibbonColors.of(WaveColors.dark, Brightness.dark),
          ),
        ),
      ),
    ),
  );
}
