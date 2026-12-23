import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/deeplinks/clipboard_watcher.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/player/widgets/sidebar_player.dart';
import 'package:waveform_app/features/player/widgets/volume_button.dart';
import 'package:waveform_app/features/queue/queue_visibility.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/cover_art.dart';
import 'package:waveform_app/shared/widgets/go_plus_badge.dart';
import 'package:waveform_app/shared/widgets/live_waveform.dart';

import '../support/fake_audio_engine.dart';
import '../support/kit_finders.dart';
import '../support/stub_liked_tracks.dart';

Track track(String id, {String? url, bool goPlus = false, String? title}) =>
    Track(
      id: id,
      title: title ?? 'Track $id',
      artist: 'Artist',
      durationMs: 100000,
      likes: 0,
      reposts: 0,
      plays: 0,
      waveform: const [0.2, 0.6, 0.4],
      permalinkUrl: url,
      goPlus: goPlus,
    );

class _Watcher implements ClipboardWatcher {
  final seen = <String>[];
  @override
  void markSeen(String url) => seen.add(url);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late FakeAudioEngine engine;
  late _Watcher watcher;
  final clipboard = <String>[];

  setUp(() {
    engine = FakeAudioEngine();
    watcher = _Watcher();
    clipboard.clear();
    WaveInput.keyboard = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
  });

  tearDown(() {
    WaveInput.keyboard = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    engine.dispose();
  });

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    double height = 900,
    bool showCover = true,
    WaveColors colors = WaveColors.dark,
    List<Track> queue = const [],
  }) async {
    tester.view.physicalSize = Size(960, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioEngineProvider.overrideWithValue(engine),
          soundcloudApiProvider.overrideWithValue(const MockSoundcloudApi()),
          likedTracksProvider.overrideWith(StubLikedTracks.new),
          clipboardWatcherProvider.overrideWith((ref) => watcher),
        ],
        child: MaterialApp(
          theme: ThemeData(extensions: [colors]),
          home: Scaffold(
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SizedBox(
                  width: 256,
                  child: SidebarPlayer(showCover: showCover),
                ),
                const VolumeButton(),
              ],
            ),
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SidebarPlayer)),
    );
    if (queue.isNotEmpty) {
      container
          .read(playerControllerProvider.notifier)
          .play(queue.first, queue: queue);
    }
    await tester.pumpAndSettle();
    return container;
  }

  for (final colors in [WaveColors.dark, WaveColors.light]) {
    for (final height in [640.0, 760.0, 900.0, 1200.0]) {
      final light = colors == WaveColors.light;
      testWidgets('fits a window $height high, light=$light', (tester) async {
        await pump(
          tester,
          height: height,
          colors: colors,
          queue: [track('1', goPlus: true, title: 'A long title ' * 6)],
        );
        expect(tester.takeException(), isNull);
        final cover = tester.getSize(find.byType(CoverArt)).width;
        expect(cover, SidebarPlayer.coverSide(height));
        expect(find.byType(GoPlusBadge), findsOneWidget);
      });
    }
  }

  test('the cover is as wide as the column from 760 on', () {
    expect(SidebarPlayer.coverSide(1200), 224);
    expect(SidebarPlayer.coverSide(760), 224);
    expect(SidebarPlayer.coverSide(640), 104);
  });

  testWidgets('without a track there is a hint and no controls', (
    tester,
  ) async {
    await pump(tester);
    expect(find.textContaining('Nothing playing.'), findsOneWidget);
    // Space does nothing for a guest, so it is not promised.
    expect(find.textContaining('Space'), findsNothing);
    expect(find.byType(WavePlayButton), findsNothing);
  });

  testWidgets('My wave hides the cover but keeps the controls', (tester) async {
    await pump(tester, showCover: false, queue: [track('1')]);
    expect(find.byType(CoverArt), findsNothing);
    expect(find.byType(WavePlayButton), findsOneWidget);
  });

  testWidgets('every control does its job', (tester) async {
    final c = await pump(tester, queue: [track('1'), track('2'), track('3')]);
    PlayerState state() => c.read(playerControllerProvider);
    Future<void> tap(String label) async {
      await tester.tap(iconButton(label));
      await tester.pumpAndSettle();
    }

    await tap('Repeat');
    expect(state().repeat, isTrue);
    await tap('Repeat is on');
    await tap('Next');
    expect(state().track?.id, '2');
    await tap('Previous');
    expect(state().track?.id, '1');
    await tap('Shuffle');
    expect(state().shuffle, isTrue);
    await tester.tap(find.byType(WavePlayButton));
    await tester.pumpAndSettle();
    expect(state().isPlaying, isFalse);
    await tester.tap(find.byType(WaveLikeButton));
    await tester.pumpAndSettle();
    expect(state().liked, isTrue);
    await tap('Queue');
    expect(c.read(queueVisibleProvider), isTrue);
    // Outside a wave there is nothing to teach.
    expect(iconButton('Not for me'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the waveform seeks by click, arrows and a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, queue: [track('1')]);
    await tester.tapAt(tester.getCenter(find.byType(LiveWaveform)));
    await tester.pump();
    expect(engine.lastSeek!.inSeconds, closeTo(50, 1));

    final node = tester.getSemantics(find.bySemanticsLabel('Seek'));
    expect(node.flagsCollection.isSlider, isTrue);
    expect(node.value, endsWith('of 1:40'));

    final focus = tester
        .widgetList<Focus>(find.byType(Focus))
        .singleWhere((focus) => focus.debugLabel == 'seek');
    Focus.of(
      tester.element(
        find
            .descendant(
              of: find.byWidget(focus),
              matching: find.byType(MouseRegion),
            )
            .first,
      ),
    ).requestFocus();
    await tester.pump();
    final before = engine.lastSeek!;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(engine.lastSeek! - before, const Duration(seconds: 5));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(engine.lastSeek, before);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(engine.lastSeek, before);
    semantics.dispose();
  });

  testWidgets('right click copies the link of the playing track', (
    tester,
  ) async {
    const url = 'https://soundcloud.com/artist/a%20b?secret_token=s-test#t=2';
    final c = await pump(tester, queue: [track('1', url: url)]);
    final before = c.read(playerControllerProvider);
    // On the title, a control of its own: the menu still belongs to the track.
    await tester.tap(find.text('Track 1'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    // The square test font is too wide for the longest name in the old menu.
    tester.takeException();
    await tester.tap(find.text('Copy link'));
    await tester.pumpAndSettle();
    expect(clipboard, [url]);
    expect(watcher.seen, [url]);
    expect(c.read(playerControllerProvider), same(before));
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the menu key opens the menu; no link, no copy', (tester) async {
    await pump(tester, queue: [track('1')]);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await tester.pumpAndSettle();
    expect(find.text('Play next'), findsOneWidget);
    expect(find.text('Copy link'), findsNothing);
  });

  testWidgets('a new track fades in, but not when a key asked for it', (
    tester,
  ) async {
    final c = await pump(tester, queue: [track('1'), track('2'), track('3')]);
    final player = c.read(playerControllerProvider.notifier);
    player.next();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(CoverArt), findsNWidgets(2));
    await tester.pumpAndSettle();
    expect(find.byType(CoverArt), findsOneWidget);

    WaveInput.keyboard = true;
    player.next();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    final fade = find.ancestor(
      of: find.byKey(const ValueKey('3')),
      matching: find.byType(FadeTransition),
    );
    expect(tester.widget<FadeTransition>(fade.first).opacity.value, 1);
    expect(find.text('Track 3'), findsOneWidget);
    expect(find.text('Track 2'), findsNothing);
  });

  testWidgets('the wheel over the button, the slider and mute set the volume', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final c = await pump(tester);
    c.read(playerControllerProvider.notifier).setVolume(0.5);
    await tester.pump();
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    pointer.hover(tester.getCenter(find.byType(VolumeButton)));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -20)));
    expect(c.read(playerControllerProvider).volume, closeTo(0.6, 0.001));

    await tester.tap(find.byType(VolumeButton));
    await tester.pumpAndSettle();
    expect(find.text('60%'), findsOneWidget);
    await tester.tap(iconButton('Mute'));
    await tester.pumpAndSettle();
    expect(c.read(playerControllerProvider).muted, isTrue);
    expect(find.text('0%'), findsOneWidget);
    expect(
      tester.getSemantics(iconButton('Unmute')).flagsCollection.isEnabled,
      isNot(Tristate.isFalse),
    );
    semantics.dispose();
  });

  testWidgets('the waveform tells the time under the pointer', (tester) async {
    await pump(tester, queue: [track('1')]);
    final mark = find.byKey(const ValueKey('waveform-time'));
    double opacity() => tester.widget<AnimatedOpacity>(mark).opacity;
    expect(opacity(), 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(LiveWaveform)));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    expect(
      find.descendant(of: mark, matching: find.text('0:50')),
      findsOneWidget,
    );
    // One stop for Tab: the slider around it.
    final inside = find.descendant(
      of: find.byType(LiveWaveform),
      matching: find.byType(MouseRegion),
    );
    expect(Focus.of(tester.element(inside.first)).debugLabel, 'WaveformView');
    expect(Focus.of(tester.element(inside.first)).canRequestFocus, isFalse);
  });
}
