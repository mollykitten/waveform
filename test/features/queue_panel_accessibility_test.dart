import 'package:flutter/material.dart';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/recommendations/models.dart';
import 'package:waveform_app/core/recommendations/wave_sources.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/queue/queue_panel.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import '../support/fake_audio_engine.dart';
import '../support/kit_finders.dart';
import '../support/stub_liked_tracks.dart';

Track t(String id) => Track(
  id: id,
  title: 'T$id',
  artist: 'A',
  durationMs: 100000,
  likes: 0,
  reposts: 0,
  plays: 0,
  waveform: const <double>[],
);

Future<ProviderContainer> pumpPanel(WidgetTester tester) async {
  final engine = FakeAudioEngine();
  addTearDown(engine.dispose);
  tester.view.physicalSize = const Size(600, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        audioEngineProvider.overrideWithValue(engine),
        likedTracksProvider.overrideWith(StubLikedTracks.new),
      ],
      child: const MaterialApp(home: Scaffold(body: QueuePanel())),
    ),
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(QueuePanel)),
  );
  container
      .read(playerControllerProvider.notifier)
      .play(t('1'), queue: [t('1'), t('2'), t('3'), t('4')]);
  await tester.pump();
  return container;
}

List<String> upcoming(ProviderContainer c) => c
    .read(playerControllerProvider.notifier)
    .upcomingTracks
    .map((x) => x.id)
    .toList();

Finder action(String verb, String id) =>
    iconButton(verb == 'remove' ? 'Remove T$id from queue' : 'Move T$id $verb');

Finder button(Finder f) =>
    find.descendant(of: f, matching: find.byType(WavePressable));

Future<void> activate(WidgetTester tester, Finder f) async {
  Focus.of(
    tester.element(find.descendant(of: f, matching: find.byType(Icon))),
  ).requestFocus();
  await tester.pump();
  WaveInput.keyboard = true;
  addTearDown(() => WaveInput.keyboard = false);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('actions are named buttons; boundaries are disabled', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpPanel(tester);

    for (final id in ['2', '3', '4']) {
      expect(action('up', id), findsOneWidget);
      expect(action('down', id), findsOneWidget);
      expect(action('remove', id), findsOneWidget);
    }
    bool enabled(Finder f) =>
        tester.getSemantics(button(f)).flagsCollection.isEnabled ==
        Tristate.isTrue;
    expect(enabled(action('up', '2')), isFalse);
    expect(enabled(action('down', '2')), isTrue);
    expect(enabled(action('up', '4')), isTrue);
    expect(enabled(action('down', '4')), isFalse);
    expect(
      tester
          .getSemantics(button(action('remove', '3')))
          .flagsCollection
          .isButton,
      isTrue,
    );
    semantics.dispose();
  });

  testWidgets('keyboard move up/down reorders and keeps current track', (
    tester,
  ) async {
    final c = await pumpPanel(tester);

    await activate(tester, action('down', '2'));
    expect(upcoming(c), ['3', '2', '4']);
    await activate(tester, action('up', '4'));
    expect(upcoming(c), ['3', '4', '2']);
    expect(c.read(playerControllerProvider).track?.id, '1');
  });

  testWidgets('boundary buttons cannot activate', (tester) async {
    final c = await pumpPanel(tester);

    await tester.tap(action('up', '2'), warnIfMissed: false);
    await tester.tap(action('down', '4'), warnIfMissed: false);
    await tester.pump();
    expect(upcoming(c), ['2', '3', '4']);
  });

  testWidgets('focus stays on the moved row when its button disables', (
    tester,
  ) async {
    final c = await pumpPanel(tester);

    await activate(tester, action('up', '3'));
    expect(upcoming(c), ['3', '2', '4']);
    // 'move up' of the first row is now disabled; focus must not be lost.
    final focused = FocusManager.instance.primaryFocus;
    expect(focused, isNotNull);
    expect(focused!.debugLabel, 'queue row 3');
  });

  testWidgets('remove moves focus to neighbour, then to empty state', (
    tester,
  ) async {
    final c = await pumpPanel(tester);

    await activate(tester, action('remove', '3'));
    expect(upcoming(c), ['2', '4']);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'queue row 4');

    await activate(tester, action('remove', '4'));
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'queue row 2');

    await activate(tester, action('remove', '2'));
    expect(upcoming(c), isEmpty);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'queue empty');
    expect(c.read(playerControllerProvider).track?.id, '1');
  });

  testWidgets('remove then re-add within one frame keeps a live focus node', (
    tester,
  ) async {
    final c = await pumpPanel(tester);
    final pc = c.read(playerControllerProvider.notifier);

    pc.removeFromQueue('3');
    pc.addToQueue(t('3'));
    await tester.pump();
    await tester.pump();

    expect(upcoming(c), ['2', '4', '3']);
    await activate(tester, action('up', '3'));
    expect(upcoming(c), ['2', '3', '4']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a click on the cross folds the row, then removes the track', (
    tester,
  ) async {
    final c = await pumpPanel(tester);

    await tester.tap(action('remove', '3'));
    await tester.pump();
    expect(upcoming(c), ['2', '3', '4']);
    await tester.pumpAndSettle();
    expect(upcoming(c), ['2', '4']);
    expect(find.text('T3'), findsNothing);
  });

  testWidgets('closing the panel halfway through still removes the track', (
    tester,
  ) async {
    final engine = FakeAudioEngine();
    final c = ProviderContainer(
      overrides: [
        audioEngineProvider.overrideWithValue(engine),
        likedTracksProvider.overrideWith(StubLikedTracks.new),
      ],
    );
    addTearDown(c.dispose);
    c
        .read(playerControllerProvider.notifier)
        .play(t('1'), queue: [t('1'), t('2'), t('3'), t('4')]);
    Future<void> show(Widget child) => tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(home: Scaffold(body: child)),
      ),
    );
    await show(const QueuePanel());
    await tester.tap(action('remove', '3'));
    await tester.pump();
    await show(const SizedBox());
    await tester.pump();
    expect(upcoming(c), ['2', '4']);
  });

  testWidgets('a click plays a queued track and keeps the rest', (
    tester,
  ) async {
    final c = await pumpPanel(tester);

    await tester.tap(find.text('T3'));
    await tester.pumpAndSettle();
    expect(c.read(playerControllerProvider).track?.id, '3');
    expect(upcoming(c), ['4']);
  });

  testWidgets('a click in a shuffled queue keeps its order and the way back', (
    tester,
  ) async {
    final c = await pumpPanel(tester);
    final player = c.read(playerControllerProvider.notifier);
    player.toggleShuffle();
    await tester.pumpAndSettle();
    // The deal is random: ask again until something follows the first track.
    do {
      player.play(t('1'), queue: [for (var i = 1; i < 9; i++) t('$i')]);
      await tester.pumpAndSettle();
    } while (upcoming(c).length < 2);
    final order = upcoming(c);
    final picked = order.last;
    await tester.tap(find.text('T$picked'));
    await tester.pumpAndSettle();
    expect(c.read(playerControllerProvider).track?.id, picked);
    expect(upcoming(c), order.where((id) => id != picked));
    player.previous();
    expect(c.read(playerControllerProvider).track?.id, '1');
  });

  testWidgets('wave tracks form their own group with the reason', (
    tester,
  ) async {
    final c = await pumpPanel(tester);
    expect(find.text('Then from My wave'), findsNothing);

    c.read(waveSourcesProvider.notifier).add({
      '3': WaveSource.related,
      '4': WaveSource.related,
    });
    await tester.pump();
    expect(find.text('Next up'), findsOneWidget);
    expect(find.text('Then from My wave'), findsOneWidget);
    expect(find.text('Close to what you play'), findsOneWidget);

    c.read(waveSourcesProvider.notifier).add({'4': WaveSource.stream});
    await tester.pump();
    expect(find.text('A, close to what you play'), findsOneWidget);
    expect(find.text('A, from your stream'), findsOneWidget);
    // Moving across the border of the groups counts through both.
    await activate(tester, action('up', '3'));
    expect(upcoming(c), ['3', '2', '4']);
  });
}
