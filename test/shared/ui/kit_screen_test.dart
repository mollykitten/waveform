import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/ui/kit_screen.dart';
import 'package:waveform_app/shared/widgets/kit_samples.dart';

import '../../support/package_fonts.dart';
import '../../support/stub_liked_tracks.dart';
import '../widgets/support.dart' show PlayerSpy;
import 'support.dart';

/// Set to a folder to write PNGs of `/kit` there:
/// `KIT_SNAPSHOTS=/tmp/kit flutter test test/shared/ui/kit_screen_test.dart`
final _snapshots = Platform.environment['KIT_SNAPSHOTS'];

Future<void> _show(
  WidgetTester tester,
  Size size,
  Brightness brightness, {
  Key? boundary,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: ProviderScope(
        overrides: [
          playerControllerProvider.overrideWith(
            () => PlayerSpy(
              PlayerState(
                track: kitTracks.first,
                isPlaying: true,
                position: const Duration(seconds: 98),
                buffered: const Duration(seconds: 170),
              ),
            ),
          ),
          likedTracksProvider.overrideWith(
            () => StubLikedTracks({kitTracks[1].id}),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: KitScreen(brightness: brightness),
        ),
      ),
    ),
  );
  // Past the delay of the skeletons; the spinners never settle.
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Outside the fake clock of a widget test, where file reads never finish.
  setUpAll(() async {
    await loadGeologica();
    await loadPhosphorFonts();
  });

  for (final brightness in Brightness.values) {
    testWidgets('lays out in the smallest window, ${brightness.name}', (
      tester,
    ) async {
      await _show(tester, const Size(960, 640), brightness);

      expect(tester.takeException(), isNull);
      expect(find.text('UI kit'), findsOneWidget);
    });
  }

  testWidgets('the theme switch turns the screen light', (tester) async {
    await _show(tester, const Size(1440, 900), Brightness.dark);
    Color background() => tester
        .widget<Material>(
          find
              .descendant(
                of: find.byType(KitScreen),
                matching: find.byType(Material),
              )
              .first,
        )
        .color!;
    final dark = background();

    await tester.tap(find.text('Light'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(background().computeLuminance(), greaterThan(0.9));
    expect(dark.computeLuminance(), lessThan(0.1));
  });

  testWidgets('snapshots', skip: _snapshots == null, (tester) async {
    // Tests draw shadows as solid blocks; a picture needs the real ones.
    debugDisableShadows = false;
    for (final brightness in Brightness.values) {
      const boundary = ValueKey('snapshot');
      await tester.pumpWidget(const SizedBox());
      await _show(
        tester,
        const Size(1440, 4000),
        brightness,
        boundary: boundary,
      );
      await tester.runAsync(() async {
        final render = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(boundary),
        );
        final image = await render.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '$_snapshots/kit-${brightness.name}.png',
        ).writeAsBytes(data!.buffer.asUint8List());
      });
    }
    debugDisableShadows = true;
  });

  testWidgets('snapshot of the open layers', skip: _snapshots == null, (
    tester,
  ) async {
    // Tests draw shadows as solid blocks; a picture needs the real ones.
    debugDisableShadows = false;
    const boundary = ValueKey('snapshot');
    await _show(
      tester,
      const Size(1440, 900),
      Brightness.dark,
      boundary: boundary,
    );
    await tester.ensureVisible(find.text('Menu'));
    await tester.pump();
    await tester.tap(find.text('Toast'));
    await tester.tap(find.text('Menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final pointer = await mouse(tester);
    await pointer.moveTo(const Offset(2, 2));
    await tester.runAsync(() async {
      final render = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(boundary),
      );
      final image = await render.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '$_snapshots/kit-layers.png',
      ).writeAsBytes(data!.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
  });
}
