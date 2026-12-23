import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/shell/page_frame.dart';
import 'package:waveform_app/app/shell/rail_section.dart';
import 'package:waveform_app/app/shell/shell_layout.dart';
import 'package:waveform_app/app/shell/up_next_section.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/queue/queue_panel.dart';
import 'package:waveform_app/features/queue/queue_visibility.dart';
import 'package:waveform_app/shared/models/track.dart';

import '../../support/fake_audio_engine.dart';
import '../../support/stub_liked_tracks.dart';

Track _track(String id) => Track(
  id: id,
  title: 'Track $id with a title long enough to be cut off in the column',
  artist: 'Исполнитель $id',
  durationMs: 95000,
  likes: 0,
  reposts: 0,
  plays: 0,
  waveform: const <double>[],
);

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required double width,
  Widget? rail,
  double? maxWidth,
  PageFrameRegistry? registry,
}) async {
  final engine = FakeAudioEngine();
  addTearDown(engine.dispose);
  tester.view.physicalSize = Size(width, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  Widget frame = PageFrame(
    rail: rail,
    maxWidth: maxWidth,
    child: const SizedBox.expand(key: ValueKey('page')),
  );
  if (registry != null) {
    frame = PageFrameScope(registry: registry, child: frame);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        audioEngineProvider.overrideWithValue(engine),
        likedTracksProvider.overrideWith(StubLikedTracks.new),
      ],
      child: MaterialApp(home: Scaffold(body: frame)),
    ),
  );
  return ProviderScope.containerOf(tester.element(find.byType(PageFrame)));
}

const _rail = RailSection(title: 'Similar', children: [Text('row')]);

double _pageWidth(WidgetTester tester) =>
    tester.getSize(find.byKey(const ValueKey('page'))).width;

void main() {
  testWidgets('the column takes its width from 1180 up and goes away below', (
    tester,
  ) async {
    await _pump(tester, width: 1180, rail: _rail);
    expect(find.text('Similar'), findsOneWidget);
    expect(_pageWidth(tester), 1180 - ShellLayout.railWidth);

    tester.view.physicalSize = const Size(1179, 640);
    await tester.pump();
    expect(find.text('Similar'), findsNothing);
    expect(_pageWidth(tester), 1179);
  });

  testWidgets('maxWidth caps and centres the page', (tester) async {
    await _pump(tester, width: 1440, maxWidth: 600);
    final page = tester.getRect(find.byKey(const ValueKey('page')));
    expect(page.width, 600);
    expect(page.center.dx, 720);
  });

  testWidgets('an open queue replaces the rail, or opens a column', (
    tester,
  ) async {
    final c = await _pump(tester, width: 1440);
    expect(find.byType(QueuePanel), findsNothing);
    c.read(queueVisibleProvider.notifier).show();
    await tester.pumpAndSettle();
    expect(find.byType(QueuePanel), findsOneWidget);
    expect(_pageWidth(tester), 1440 - ShellLayout.railWidth);

    tester.view.physicalSize = const Size(960, 640);
    await tester.pump();
    expect(find.byType(QueuePanel), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('frames register themselves while on screen', (tester) async {
    final registry = PageFrameRegistry();
    addTearDown(registry.dispose);
    await _pump(tester, width: 1440, registry: registry);
    await tester.pump();
    expect(registry.value, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(registry.value, 0);
  });

  testWidgets('up next lists the queue and hides when there is none', (
    tester,
  ) async {
    final c = await _pump(
      tester,
      width: 1440,
      rail: const UpNextSection(limit: 2),
    );
    expect(find.text('Up next'), findsNothing);

    final player = c.read(playerControllerProvider.notifier);
    player.play(_track('1'), queue: [for (var i = 1; i < 5; i++) _track('$i')]);
    await tester.pump();
    expect(find.text('Up next'), findsOneWidget);
    expect(find.textContaining('Track 2'), findsOneWidget);
    expect(find.textContaining('Track 3'), findsOneWidget);
    expect(find.textContaining('Track 4'), findsNothing);
    expect(find.text('1:35'), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await tester.tap(find.textContaining('Track 3'));
    await tester.pump();
    expect(c.read(playerControllerProvider).track?.id, '3');
    expect(player.queueSnapshot, hasLength(4));

    await tester.tap(find.text('Clear'));
    await tester.pump();
    expect(player.upcomingTracks, isEmpty);
    expect(find.text('Up next'), findsNothing);
  });
}
