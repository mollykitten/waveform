import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/core/cover/cover_palette.dart';
import 'package:waveform_app/core/cover/cover_seed.dart';
import 'package:waveform_app/features/recommendations/widgets/wave_ribbon.dart';

/// The colours of the subtree under a cover, as `CoverTone` sets them.
WaveColors _covered(Brightness brightness) {
  final palette = coverPalette(const CoverSeed(3.2, 0.08), brightness);
  return WaveColors(
    bg: palette.cover,
    surface: palette.coverSurface,
    surface2: palette.coverLine,
    line: palette.coverLine,
    waveLow: palette.coverLine,
    textHi: palette.coverHi,
    accent: palette.coverHi,
    textMid: palette.coverMid,
    wave: palette.coverWave,
  );
}

void main() {
  Widget host(
    Widget ribbon, {
    bool reduced = false,
    bool onStage = true,
    ThemeData? theme,
  }) => Theme(
    data: theme ?? AppTheme.dark,
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: TickerMode(
        enabled: onStage,
        child: Center(child: SizedBox(width: 600, height: 400, child: ribbon)),
      ),
    ),
  );

  WaveRibbonPainter painter(WidgetTester tester) =>
      tester
              .widget<CustomPaint>(
                find.descendant(
                  of: find.byType(WaveRibbon),
                  matching: find.byType(CustomPaint),
                ),
              )
              .painter!
          as WaveRibbonPainter;

  Future<void> run(WidgetTester tester, Duration time) async {
    const frame = Duration(milliseconds: 16);
    for (var t = Duration.zero; t < time; t += frame) {
      await tester.pump(frame);
    }
  }

  group('shape', () {
    // Printed by my_wave_reference.js of the design.
    final reference = [
      (
        1184.0,
        848.0,
        7.0,
        1.0,
        [
          (0, 0, 477.921),
          (0, 40, 188.802),
          (5, 75, 152.598),
          (31, 75, 234.841),
          (32, 75, 494.439),
          (40, 100, 443.73),
          (63, 150, 501.467),
          (63, 20, 498.264),
        ],
      ),
      (
        704.0,
        588.0,
        31.5,
        0.25,
        [
          (0, 0, 229.569),
          (0, 40, 144.574),
          (5, 75, 105.811),
          (31, 75, 162.838),
          (32, 75, 342.842),
          (40, 100, 344.385),
          (63, 150, 247.035),
          (63, 20, 260.77),
        ],
      ),
      (
        390.0,
        212.0,
        7.0,
        1.0,
        [
          (0, 0, 120.986),
          (0, 40, 53.012),
          (5, 75, 38.15),
          (31, 75, 58.71),
          (32, 75, 123.61),
          (40, 100, 101.908),
          (63, 150, 124.005),
          (63, 20, 120.26),
        ],
      ),
    ];
    for (final (w, h, t, e, points) in reference) {
      test('follows the reference at ${w.toInt()}x${h.toInt()}', () {
        final ys = Float32List(ribbonThreads * (ribbonSteps + 1));
        layOutRibbon(ys, Size(w, h), time: t, energy: e, fold: 1);
        for (final (thread, step, y) in points) {
          expect(
            ys[thread * (ribbonSteps + 1) + step],
            closeTo(y, 0.01),
            reason: 'thread $thread, step $step',
          );
        }
      });
    }

    test('keeps clear of the button and of the text below', () {
      final ys = Float32List(ribbonThreads * (ribbonSteps + 1));
      for (final size in [const Size(1184, 848), const Size(704, 588)]) {
        var overTitle = 0.0;
        var overTrack = 0.0;
        var nearest = double.infinity;
        for (var t = 0.0; t < 400; t += 0.7) {
          layOutRibbon(ys, size, time: t, energy: 1, fold: 1);
          for (var i = 0; i < ribbonThreads; i++) {
            for (var j = 0; j <= ribbonSteps; j++) {
              final x = (j / ribbonSteps - 0.5) * size.width;
              final y = ys[i * (ribbonSteps + 1) + j];
              if (x.abs() < 110 && y > overTitle) overTitle = y;
              if (x.abs() < 250 && y > overTrack) overTrack = y;
              if (x.abs() < 46) {
                final away = (y - size.height * 0.43).abs();
                if (away < nearest) nearest = away;
              }
            }
          }
        }
        expect(nearest, greaterThan(46), reason: 'the button, $size');
        // The title is 51 high, the row under it 49 with a gap of 18, and
        // both stand on a margin of 7 %.
        final bottom = size.height * 0.93;
        expect(overTitle, lessThan(bottom - 118), reason: 'the title, $size');
        expect(overTrack, lessThan(bottom - 49), reason: 'the track, $size');
      }
    });
  });

  group('colours', () {
    test('neutral greys with an orange heart', () {
      final dark = WaveRibbonColors.of(WaveColors.dark, Brightness.dark);
      expect(dark.edge, WaveColors.dark.wave);
      expect(dark.middle, WaveColors.dark.textMid);
      _near(dark.heart, const Color.fromARGB(255, 255, 110, 40));
      final light = WaveRibbonColors.of(WaveColors.light, Brightness.light);
      expect(light.edge, WaveColors.light.wave);
      expect(light.heart, WaveColors.light.accent);
    });

    test('a cover lends its hue and the heart stays warm', () {
      final dark = WaveRibbonColors.of(
        _covered(Brightness.dark),
        Brightness.dark,
      );
      expect(dark.middle, _covered(Brightness.dark).textMid);
      _near(dark.heart, const Color.fromARGB(255, 255, 140, 82));
      final light = WaveRibbonColors.of(
        _covered(Brightness.light),
        Brightness.light,
      );
      _near(light.heart, const Color.fromARGB(255, 214, 66, 6));
    });
  });

  group('motion', () {
    testWidgets('drifts at rest and livens up while playing', (tester) async {
      await tester.pumpWidget(host(const WaveRibbon()));
      await run(tester, const Duration(seconds: 1));
      final motion = painter(tester).motion;
      final drift = motion.time - 7;
      expect(motion.energy, 0);

      await tester.pumpWidget(
        host(const WaveRibbon(open: true, playing: true)),
      );
      final fold = motion.fold;
      await run(tester, const Duration(seconds: 2));
      expect(motion.energy, closeTo(1, 0.02));
      expect(motion.fold, greaterThan(fold));
      final before = motion.time;
      await run(tester, const Duration(seconds: 1));
      expect(motion.time - before, greaterThan(drift * 1.5));

      await tester.pumpWidget(host(const WaveRibbon(open: true)));
      await run(tester, const Duration(milliseconds: 500));
      expect(motion.energy, inExclusiveRange(0.02, 0.9), reason: 'no jump');
      await run(tester, const Duration(milliseconds: 500));
      expect(motion.energy, lessThan(0.03), reason: 'calm after a second');
      final calm = motion.time;
      await run(tester, const Duration(seconds: 1));
      expect(motion.time, greaterThan(calm), reason: 'still drifting');
    });

    testWidgets('an interrupted calm turns back from where it is', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(const WaveRibbon(open: true, playing: true)),
      );
      await run(tester, const Duration(seconds: 2));
      await tester.pumpWidget(host(const WaveRibbon(open: true)));
      await run(tester, const Duration(milliseconds: 300));
      final motion = painter(tester).motion;
      final halfway = motion.energy;
      await tester.pumpWidget(
        host(const WaveRibbon(open: true, playing: true)),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(motion.energy, closeTo(halfway, 0.08));
      await run(tester, const Duration(seconds: 2));
      expect(motion.energy, closeTo(1, 0.02));
    });

    testWidgets('repaints without rebuilding', (tester) async {
      await tester.pumpWidget(host(const WaveRibbon(playing: true)));
      final before = painter(tester);
      await run(tester, const Duration(milliseconds: 200));
      expect(painter(tester), same(before));
    });

    testWidgets('still and reduced motion hold the reference picture', (
      tester,
    ) async {
      for (final view in [
        host(const WaveRibbon.still()),
        host(const WaveRibbon(playing: true), reduced: true),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(view);
        await tester.pump();
        expect(tester.binding.transientCallbackCount, 0);
        await tester.pump(const Duration(seconds: 1));
        final motion = painter(tester).motion;
        expect((motion.time, motion.energy, motion.fold), (7.0, 1.0, 1.0));
      }
    });

    testWidgets('stops while the window is inactive or hidden', (tester) async {
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      await tester.pumpWidget(host(const WaveRibbon(playing: true)));
      await run(tester, const Duration(seconds: 1));
      final motion = painter(tester).motion;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pump();
        expect(tester.binding.transientCallbackCount, 0, reason: '$state');
      }
      final stopped = motion.time;
      await tester.pump(const Duration(minutes: 1));
      expect(motion.time, stopped);

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await run(tester, const Duration(milliseconds: 64));
      expect(motion.time, greaterThan(stopped));
      expect(motion.time - stopped, lessThan(0.3), reason: 'no jump');
    });

    testWidgets('stops on a covered or closed screen', (tester) async {
      await tester.pumpWidget(host(const WaveRibbon(playing: true)));
      await run(tester, const Duration(seconds: 1));
      final motion = painter(tester).motion;
      await tester.pumpWidget(
        host(const WaveRibbon(playing: true), onStage: false),
      );
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
      final stopped = motion.time;
      await tester.pump(const Duration(minutes: 1));
      expect(motion.time, stopped);
      await tester.pumpWidget(host(const WaveRibbon(playing: true)));
      await run(tester, const Duration(milliseconds: 64));
      expect(motion.time - stopped, lessThan(0.3), reason: 'no jump');

      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  testWidgets('paints threads that fade out at both sides', (tester) async {
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      const size = Size(600, 400);
      WaveRibbonPainter(
        motion: WaveRibbonMotion.still(),
        colors: WaveRibbonColors.of(WaveColors.dark, Brightness.dark),
      ).paint(Canvas(recorder), size);
      final picture = recorder.endRecording();
      final image = await picture.toImage(600, 400);
      final bytes = (await image.toByteData())!.buffer.asUint8List();
      int strongest(int x) {
        var alpha = 0;
        for (var y = 0; y < 400; y++) {
          final a = bytes[(y * 600 + x) * 4 + 3];
          if (a > alpha) alpha = a;
        }
        return alpha;
      }

      expect(strongest(300), greaterThan(200));
      expect(strongest(0), lessThan(12));
      expect(strongest(599), lessThan(12));
      image.dispose();
      picture.dispose();
    });
  });
}

void _near(Color actual, Color expected) {
  for (final (a, b) in [
    (actual.r, expected.r),
    (actual.g, expected.g),
    (actual.b, expected.b),
  ]) {
    expect(a * 255, closeTo(b * 255, 14), reason: '$actual vs $expected');
  }
}
