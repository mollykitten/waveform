import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/app.dart';
import 'package:waveform_app/app/router.dart';
import 'package:waveform_app/app/theme/theme_mode_provider.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/features/home/mock_tracks.dart';
import 'package:waveform_app/features/omnibox/omnibox_providers.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/queue/queue_visibility.dart';
import 'package:waveform_app/features/shortcuts/shortcuts_overlay.dart';
import 'package:waveform_app/shared/mock/mock_data.dart';
import 'package:waveform_app/shared/widgets/track_row.dart';

import '../recommendations/visual_test_fonts.dart';
import '../support/fake_audio_engine.dart';

// Opt in by writing a label (`before`, `after`) into this ignored marker, then
// compare the folders under build/visual-review/screens with `diff -rq`. Each
// label holds a `dark` and a `light` folder.
final _marker = File('build/visual-review/.capture-screens');

const _sizes = [Size(1440, 900), Size(960, 640), Size(1440, 2400)];

/// Name of the shot and the route that shows it, signed in.
final _routes = {
  'home': '/',
  'feed': '/feed',
  'recommendations': '/recommendations',
  'stats': '/stats',
  'settings': '/settings',
  'logs': '/logs',
  'welcome': '/welcome',
  for (final tab in ['likes', 'playlists', 'albums', 'following', 'history'])
    'library-$tab': '/library?tab=$tab',
  'track': '/track/${mockTracks.first.id}',
  'artist': '/artist/test',
  'playlist': '/playlist/${Mock.playlists.first.id}',
  'search': '/search?q=a',
};

/// The log screen prints timestamps, so it gets entries with a fixed time.
void _seedLog(Talker talker) {
  talker.cleanHistory();
  final time = DateTime(2026, 1, 1, 12);
  for (final level in [LogLevel.info, LogLevel.warning, LogLevel.error]) {
    talker.logCustom(
      TalkerLog('${level.name} entry', logLevel: level, time: time),
    );
  }
}

void main() {
  final enabled = _marker.existsSync();
  final label = enabled ? _marker.readAsStringSync().trim() : '';

  setUpAll(() async {
    if (!enabled) return;
    await installVisualTestFonts();
    final support = await Directory.systemTemp.createTemp('wf-capture');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => support.path,
    );
    // Desktop plugins that have no implementation under flutter test.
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

  for (final (theme, size) in [
    for (final theme in [ThemeMode.dark, ThemeMode.light])
      for (final size in _sizes) (theme, size),
  ]) {
    final suffix = '${size.width.toInt()}x${size.height.toInt()}';

    Future<void> shoot(WidgetTester tester, String name) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('capture')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final directory = Directory(
          'build/visual-review/screens/$label/${theme.name}',
        );
        await directory.create(recursive: true);
        await File(
          '${directory.path}/$name-$suffix.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    testWidgets('capture ${theme.name} screens at $suffix', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final engine = FakeAudioEngine();
      final talker = Talker();
      // Overflow at the narrow size is existing behaviour, not ours to fail on.
      final layoutErrors = <String>[];
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        final message = details.exceptionAsString();
        if (!message.contains('overflowed')) return onError?.call(details);
        layoutErrors.add(message);
      };
      // Restored before any failure is reported, or the run hangs.
      addTearDown(() => FlutterError.onError = onError);

      Future<void> settle() async {
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
      }

      Future<ProviderContainer> start({required bool signedIn}) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('capture'),
            child: MediaQuery(
              data: MediaQueryData.fromView(
                tester.view,
              ).copyWith(disableAnimations: true),
              child: ProviderScope(
                key: UniqueKey(),
                overrides: [
                  initialThemeModeProvider.overrideWithValue(theme),
                  soundcloudApiProvider.overrideWithValue(
                    const MockSoundcloudApi(),
                  ),
                  audioEngineProvider.overrideWithValue(engine),
                  talkerProvider.overrideWithValue(talker),
                ],
                child: const WaveformApp(),
              ),
            ),
          ),
        );
        appRouter.go('/');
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

      Future<void> open(String route) async {
        appRouter.go(route);
        await settle();
      }

      try {
        var container = await start(signedIn: true);
        container
            .read(playerControllerProvider.notifier)
            .play(mockTracks.first, queue: mockTracks);
        await settle();
        engine.emitPosition(const Duration(seconds: 60));
        await settle();

        for (final MapEntry(key: name, value: route) in _routes.entries) {
          if (name == 'logs') _seedLog(talker);
          await open(route);
          await shoot(tester, name);
          if (name == 'welcome') {
            for (var step = 2; step <= 5; step++) {
              await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
              await settle();
              await shoot(tester, 'welcome-step$step');
            }
          }
        }

        await open('/');
        container.read(queueVisibleProvider.notifier).toggle();
        await settle();
        await shoot(tester, 'queue');
        container.read(queueVisibleProvider.notifier).toggle();

        container.read(omniboxOpenProvider.notifier).open();
        await settle();
        await shoot(tester, 'omnibox');
        container.read(omniboxOpenProvider.notifier).close();
        await settle();

        container.read(shortcutsOverlayOpenProvider.notifier).open();
        await settle();
        await shoot(tester, 'shortcuts-overlay');
        container.read(shortcutsOverlayOpenProvider.notifier).close();

        await open('/track/${mockTracks.first.id}');
        for (var i = 0; i < 20; i++) {
          if (find.byType(TrackRow).evaluate().isNotEmpty) break;
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -200),
          );
          await settle();
        }
        final row = find.byType(TrackRow).first;
        await tester.ensureVisible(row);
        await settle();
        await tester.tap(row, buttons: kSecondaryButton);
        await settle();
        await shoot(tester, 'context-menu');

        container = await start(signedIn: false);
        await shoot(tester, 'home-anon');
        await open('/feed');
        await shoot(tester, 'feed-anon');
        await tester.tap(find.text('Sign in').first);
        await settle();
        await shoot(tester, 'login-dialog');

        await tester.pumpWidget(const SizedBox());
        await settle();
      } finally {
        FlutterError.onError = onError;
      }
      for (final error in layoutErrors.toSet()) {
        debugPrint(
          'captured error in ${theme.name} at $suffix: ${error.split('\n').first}',
        );
      }
    }, skip: !enabled);
  }
}
