import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/app.dart';
import 'package:waveform_app/app/router.dart';
import 'package:waveform_app/app/theme/theme_mode_provider.dart';
import 'package:waveform_app/core/api/feeds.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/models/artist.dart';
import 'package:waveform_app/shared/models/track.dart';

import '../features/home/home_support.dart';
import '../recommendations/visual_test_fonts.dart';
import '../support/fake_audio_engine.dart';

/// Home, the feed and the signed-out page in the whole window, with the data
/// of the mockups. Create this ignored marker to take the pictures.
final _marker = File('build/visual-review/.capture-part6');

void main() {
  final enabled = _marker.existsSync();

  setUpAll(() async {
    if (!enabled) return;
    await installVisualTestFonts();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final support = await Directory.systemTemp.createTemp('wf-part6');
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => support.path,
    );
    for (final channel in [
      'tray_manager',
      'window_manager',
      'com.llfbandit.app_links/messages',
      'com.llfbandit.app_links/events',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(channel),
        (_) async => null,
      );
    }
  });

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    for (final size in const [
      Size(1440, 900),
      Size(960, 640),
      Size(1440, 2000),
    ]) {
      final suffix = '${size.width.toInt()}x${size.height.toInt()}';
      testWidgets('capture part 6 ${mode.name} $suffix', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final engine = FakeAudioEngine();

        Future<void> settle() async {
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 400));
          }
        }

        Future<void> shoot(String name) => tester.runAsync(() async {
          final image = await tester
              .renderObject<RenderRepaintBoundary>(
                find.byKey(const ValueKey('capture')),
              )
              .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File(
            'build/visual-review/part6/${mode.name}/$name-$suffix.png',
          );
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });

        Future<ProviderContainer> start(
          HomeApi api, {
          bool signedIn = true,
        }) async {
          await tester.pumpWidget(const SizedBox());
          appRouter.go('/');
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('capture'),
              child: ProviderScope(
                key: UniqueKey(),
                overrides: [
                  initialThemeModeProvider.overrideWithValue(mode),
                  soundcloudApiProvider.overrideWithValue(api),
                  audioEngineProvider.overrideWithValue(engine),
                  talkerProvider.overrideWithValue(Talker()),
                  railProvider.overrideWith(
                    (_) => (
                      me: signedIn
                          ? const Artist(
                              id: 'me',
                              handle: 'kira',
                              name: 'Kira',
                              followers: 10,
                            )
                          : null,
                      likes: <Track>[],
                      history: <Track>[],
                    ),
                  ),
                ],
                child: const WaveformApp(),
              ),
            ),
          );
          await tester.pump();
          final container = ProviderScope.containerOf(
            tester.element(find.byType(WaveformApp)),
          );
          if (signedIn) {
            container
                .read(authControllerProvider.notifier)
                .signIn('2-test-token');
          }
          await settle();
          return container;
        }

        final container = await start(HomeApi());
        container
            .read(playerControllerProvider.notifier)
            .play(songs.first, queue: songs);
        await settle();
        engine.emitPosition(const Duration(seconds: 98));
        await settle();
        await shoot('home');
        appRouter.go('/feed');
        await settle();
        await shoot('feed');
        await tester.tap(find.text('Reposts').last);
        await settle();
        await shoot('feed-reposts');

        await start(HomeApi(failing: true));
        await shoot('home-failed');
        appRouter.go('/feed');
        await settle();
        await shoot('feed-failed');

        final gate = Completer<void>();
        await start(HomeApi(gate: gate));
        await shoot('home-loading');
        appRouter.go('/feed');
        await settle();
        await shoot('feed-loading');
        gate.complete();
        await settle();

        await start(HomeApi(empty: true));
        await shoot('home-empty');
        appRouter.go('/feed');
        await settle();
        await shoot('feed-empty');

        await start(HomeApi(), signedIn: false);
        await shoot('home-anon');
        appRouter.go('/feed');
        await settle();
        await shoot('feed-anon');
        appRouter.go('/library');
        await settle();
        await shoot('library-anon');
        await tester.pumpWidget(const SizedBox());
        await settle();
      }, skip: !enabled);
    }
  }
}
