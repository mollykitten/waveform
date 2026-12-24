import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/app.dart';
import 'package:waveform_app/app/router.dart';
import 'package:waveform_app/app/theme/theme_mode_provider.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/cache/image_cache.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/core/lyrics/lyrics_provider.dart';
import 'package:waveform_app/core/lyrics/mock_lyrics.dart';
import 'package:waveform_app/core/recommendations/models.dart';
import 'package:waveform_app/core/recommendations/providers.dart';
import 'package:waveform_app/core/recommendations/wave_sources.dart';
import 'package:waveform_app/features/omnibox/omnibox_providers.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/queue/queue_visibility.dart';
import 'package:waveform_app/features/recommendations/wave_controller.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/view_mode.dart';

import '../recommendations/visual_test_fonts.dart';
import '../support/fake_audio_engine.dart';
import 'readme_scene.dart';

/// Takes the pictures of the README and the docs into `screenshots/`. Runs
/// only on macOS and only while this ignored marker exists. Afterwards the
/// files are made smaller with
/// `pngquant --quality 80-98 --skip-if-larger --strip --ext .png --force`.
final _marker = File('build/visual-review/.capture-readme');

const _window = Size(1440, 900);
const _density = 2.0;

/// What macOS would draw `⌘` and `↵` with. The system finds the second font by
/// itself; a test needs a name that `WaveType.fontFamilyFallback` asks for.
const _systemFonts = {
  '.AppleSystemUIFont': '/System/Library/Fonts/SFNS.ttf',
  'Segoe UI Symbol': '/System/Library/Fonts/Apple Symbols.ttf',
};

Future<void> _loadSystemFonts() async {
  for (final MapEntry(key: family, value: path) in _systemFonts.entries) {
    final bytes = await File(path).readAsBytes();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
}

/// Puts the drawn covers into the disk cache the app reads artwork from, so
/// that nothing is asked for over the network.
Future<void> _loadCovers() async {
  final files = Directory('test/visual/covers').listSync().whereType<File>();
  for (final file in files) {
    final name = file.uri.pathSegments.last.split('.').first;
    await waveformImageCache.putFile(
      coverUrl(name),
      await file.readAsBytes(),
      fileExtension: 'jpg',
    );
  }
}

void main() {
  final enabled = Platform.isMacOS && _marker.existsSync();

  setUpAll(() async {
    if (!enabled) return;
    await installVisualTestFonts();
    await _loadSystemFonts();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final support = await Directory.systemTemp.createTemp('wf-readme');
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => support.path,
    );
    for (final channel in [
      'tray_manager',
      'window_manager',
      'com.llfbandit.app_links/messages',
      'com.llfbandit.app_links/events',
      'waveform/audio_output',
      'waveform/audio_output_events',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(channel),
        (_) async => null,
      );
    }
    await _loadCovers();
  });

  void capture(
    String name,
    Future<void> Function(_Stage stage) arrange, {
    ThemeMode theme = ThemeMode.dark,
    List<Override> overrides = const [],
  }) => testWidgets(
    'readme shot $name',
    (tester) async {
      debugDisableShadows = false;
      try {
        final stage = await _Stage.open(tester, theme, overrides);
        await arrange(stage);
        await stage.settle();
        await stage.shoot(name);
        await stage.close();
      } finally {
        debugDisableShadows = true;
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    skip: !enabled,
  );

  final lineup = [ledokhod, softMachines, halogen, thirdFloor];

  capture('track-page', (stage) async {
    await stage.play(ledokhod, lineup);
    appRouter.go('/track/${ledokhod.id}');
  });

  capture(
    'my-wave',
    (stage) async {
      await stage.play(ledokhod, lineup);
      appRouter.go('/recommendations');
    },
    overrides: [
      recommendationsProvider.overrideWithBuild(
        (_, _) => RecommendationState(items: [Recommendation(ledokhod, '')]),
      ),
      waveControllerProvider.overrideWithBuild(
        (_, _) => const WaveState(active: true),
      ),
      currentTrackInWaveProvider.overrideWithValue(true),
    ],
  );

  // A messy name on purpose: this is what the lyrics have to be found by.
  capture(
    'lyrics',
    (stage) async {
      await stage.play(nightBus, lineup);
      appRouter.go('/lyrics');
    },
    overrides: [lyricsSourceProvider.overrideWithValue(const ReadmeLyrics())],
  );

  capture(
    'lyrics-light',
    (stage) async {
      await stage.play(sixteen, lineup);
      appRouter.go('/lyrics');
    },
    theme: ThemeMode.light,
    overrides: [lyricsSourceProvider.overrideWithValue(const MockLyrics())],
  );

  capture('omnibox', (stage) async {
    await stage.play(ledokhod, lineup);
    stage.read(omniboxControllerProvider).text = 'li';
    stage.read(omniboxQueryProvider.notifier).set('li');
    stage.read(omniboxOpenProvider.notifier).open();
    await stage.settle();
    stage.read(omniboxControllerProvider).selection =
        const TextSelection.collapsed(offset: 2);
  });

  capture('library', (stage) async {
    stage.read(viewModeProvider.notifier).set(ViewMode.list);
    await stage.play(ledokhod, lineup);
    appRouter.go('/library?tab=likes');
  });

  capture('playlist', (stage) async {
    await stage.play(ledokhod, nightTrainTracks);
    appRouter.go('/playlist/${nightTrains.id}');
  });

  capture('queue', (stage) async {
    await stage.play(ledokhod, [...nightTrainTracks.take(7), ...waveTail]);
    stage.read(waveSourcesProvider.notifier).add({
      waveTail[0].id: WaveSource.stream,
      waveTail[1].id: WaveSource.coLikers,
      waveTail[2].id: WaveSource.related,
    });
    appRouter.go('/playlist/${nightTrains.id}');
    stage.read(queueVisibleProvider.notifier).show();
  });

  capture('stats', (stage) async {
    await stage.play(ledokhod, lineup);
    appRouter.go('/stats');
  });

  capture(
    'light',
    (stage) => stage.play(ledokhod, lineup),
    theme: ThemeMode.light,
  );
}

/// The whole app in a window of the README, signed in.
class _Stage {
  _Stage._(this._tester, this._engine);

  final WidgetTester _tester;
  final FakeAudioEngine _engine;
  late final ProviderContainer _container;

  static Future<_Stage> open(
    WidgetTester tester,
    ThemeMode theme,
    List<Override> overrides,
  ) async {
    tester.view.physicalSize = _window * _density;
    tester.view.devicePixelRatio = _density;
    addTearDown(tester.view.reset);
    final stage = _Stage._(tester, FakeAudioEngine());
    appRouter.go('/');
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('capture'),
        child: Stack(
          textDirection: TextDirection.ltr,
          children: [
            ProviderScope(
              overrides: [
                initialThemeModeProvider.overrideWithValue(theme),
                soundcloudApiProvider.overrideWithValue(const ReadmeApi()),
                audioEngineProvider.overrideWithValue(stage._engine),
                talkerProvider.overrideWithValue(Talker()),
                ...overrides,
              ],
              child: const WaveformApp(),
            ),
            const _WindowButtons(),
          ],
        ),
      ),
    );
    await tester.pump();
    stage._container = ProviderScope.containerOf(
      tester.element(find.byType(WaveformApp)),
    );
    stage.read(authControllerProvider.notifier).signIn('2-test-token');
    await stage.settle();
    return stage;
  }

  T read<T>(ProviderListenable<T> provider) => _container.read(provider);

  Future<void> play(Track track, List<Track> queue) async {
    read(playerControllerProvider.notifier).play(track, queue: queue);
    await settle();
    _engine.emitPosition(const Duration(seconds: 98));
    await settle();
  }

  /// Covers are read and decoded outside the clock of the test.
  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await _tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await _tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shoot(String name) => _tester.runAsync(() async {
    final image = await _tester
        .renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('capture')),
        )
        .toImage(pixelRatio: _density);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      'screenshots/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });

  Future<void> close() async {
    await _tester.pumpWidget(const SizedBox());
    // The image cache tidies up ten seconds after it was used.
    await _tester.pump(const Duration(seconds: 15));
  }
}

/// macOS draws these over the window, where a test has none.
class _WindowButtons extends StatelessWidget {
  const _WindowButtons();

  static const _colors = [
    Color(0xFFFF5F57),
    Color(0xFFFEBC2E),
    Color(0xFF28C840),
  ];

  @override
  Widget build(BuildContext context) => Stack(
    textDirection: TextDirection.ltr,
    children: [
      for (final (i, color) in _colors.indexed)
        Positioned(
          // As `MainFlutterWindow.swift` places them.
          left: 20.0 + i * 23,
          top: 19,
          width: 14,
          height: 14,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
    ],
  );
}
