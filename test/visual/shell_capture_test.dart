import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/router.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/cover/cover_providers.dart';
import 'package:waveform_app/core/cover/cover_seed.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/core/recommendations/models.dart';
import 'package:waveform_app/core/recommendations/wave_sources.dart';
import 'package:waveform_app/features/home/mock_tracks.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/player/widgets/volume_button.dart';
import 'package:waveform_app/features/queue/queue_visibility.dart';
import 'package:waveform_app/shared/mock/mock_data.dart';
import 'package:waveform_app/shared/models/artist.dart';
import 'package:waveform_app/shared/widgets/cover_tone.dart';

import '../recommendations/visual_test_fonts.dart';
import '../support/fake_audio_engine.dart';
import '../support/package_fonts.dart';

// Opt in with this ignored marker; the shots land next to it in `shell/`.
final _marker = File('build/visual-review/.capture-shell');

class _SignedInApi extends MockSoundcloudApi {
  const _SignedInApi();

  @override
  Future<RailData> rail() async => (
    me: const Artist(
      id: 'me',
      handle: 'kira',
      name: 'Kira',
      followers: 10,
      likesCount: 412,
      playlistCount: 17,
      followingsCount: 96,
    ),
    likes: Mock.tracks,
    history: Mock.listeningHistory,
  );
}

void main() {
  final enabled = _marker.existsSync();

  setUpAll(() async {
    if (!enabled) return;
    await installVisualTestFonts();
    await loadGeologica();
    await loadPhosphorFonts();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final support = await Directory.systemTemp.createTemp('wf-shell');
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

  for (final colors in [WaveColors.dark, WaveColors.light]) {
    final dark = colors == WaveColors.dark;
    for (final size in const [Size(1440, 900), Size(960, 640)]) {
      final name = '${dark ? 'D' : 'L'}-${size.width.toInt()}';
      testWidgets('capture shell $name', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final engine = FakeAudioEngine();

        Future<void> settle() async {
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 500));
          }
        }

        Future<void> shoot(String screen) async {
          await settle();
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('capture')),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final directory = Directory('build/visual-review/shell');
            await directory.create(recursive: true);
            await File(
              '${directory.path}/$name-$screen.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        Future<ProviderContainer> start({required bool signedIn}) async {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('capture'),
              child: ProviderScope(
                key: UniqueKey(),
                overrides: [
                  soundcloudApiProvider.overrideWithValue(const _SignedInApi()),
                  audioEngineProvider.overrideWithValue(engine),
                  talkerProvider.overrideWithValue(Talker()),
                  coverToneUrlProvider.overrideWith(
                    (ref) => signedIn ? 'led' : null,
                  ),
                  coverSeedProvider.overrideWith(
                    (ref, url) => const CoverSeed(3.42, 0.09),
                  ),
                ],
                child: MaterialApp.router(
                  debugShowCheckedModeBanner: false,
                  routerConfig: appRouter,
                  theme: ThemeData(
                    platform: TargetPlatform.macOS,
                    brightness: dark ? Brightness.dark : Brightness.light,
                    fontFamily: 'Geologica',
                    extensions: [colors],
                  ),
                ),
              ),
            ),
          );
          appRouter.go('/');
          await tester.pump();
          final container = ProviderScope.containerOf(
            tester.element(find.byType(Router<Object>).first),
          );
          if (signedIn) {
            container
                .read(authControllerProvider.notifier)
                .signIn('2-test-token');
          }
          await settle();
          return container;
        }

        var c = await start(signedIn: true);
        final player = c.read(playerControllerProvider.notifier);
        player.play(mockTracks.first, queue: mockTracks);
        await settle();
        engine.emitPosition(const Duration(seconds: 98));
        await shoot('home');
        c.read(queueVisibleProvider.notifier).show();
        await shoot('queue');
        appRouter.go('/library?tab=likes');
        await shoot('likes-queue');
        c.read(waveSourcesProvider.notifier).add({
          for (final track in mockTracks.skip(3)) track.id: WaveSource.stream,
        });
        await shoot('queue-wave');
        c.read(queueVisibleProvider.notifier).hide();
        await shoot('likes');
        appRouter.go('/track/${mockTracks.first.id}');
        await shoot('track');
        await tester.tap(find.byType(VolumeButton));
        await shoot('volume');
        await tester.tapAt(const Offset(600, 400));
        await settle();
        c = await start(signedIn: false);
        await shoot('idle');
        await tester.pumpWidget(const SizedBox());
        await settle();
        expect(tester.takeException(), isNull);
      }, skip: !enabled);
    }
  }
}
