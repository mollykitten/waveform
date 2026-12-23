import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/collection_card.dart';
import 'package:waveform_app/shared/widgets/collection_row.dart';
import 'package:waveform_app/shared/widgets/cover_art.dart';

import '../ui/support.dart' show mouse, press, tab;
import 'support.dart';

Collection _item({
  String id = '7',
  CollectionTarget target = CollectionTarget.playlist,
  String title = 'Drums only',
}) => Collection(
  id: id,
  title: title,
  subtitle: '18 tracks',
  kind: CollectionKind.playlist,
  target: target,
);

double _opacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find
          .ancestor(
            of: find.byType(WavePlayButton),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

double _scale(WidgetTester tester) => tester
    .widget<ScaleTransition>(
      find
          .ancestor(
            of: find.byType(WavePlayButton),
            matching: find.byType(ScaleTransition),
          )
          .first,
    )
    .scale
    .value;

void main() {
  testWidgets('fills a grid cell and stays 150 where the width is free', (
    tester,
  ) async {
    await pumpStage(
      tester,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CoverGrid(
            children: [
              for (var i = 0; i < 6; i++)
                CollectionCard(
                  item: _item(id: '$i', title: 'Long title ' * 9),
                ),
            ],
          ),
          Wrap(
            children: [CollectionCard(item: _item(id: '9'))],
          ),
        ],
      ),
      size: const Size(700, 800),
    );

    expect(tester.takeException(), isNull);
    final covers = find.byType(CoverArt);
    // (700 - 3 gaps) / 4 columns.
    expect(tester.getSize(covers.first), const Size(163, 163));
    expect(tester.getSize(covers.last), const Size(150, 150));
  });

  for (final reduced in [false, true]) {
    testWidgets('play appears under the pointer, reduced=$reduced', (
      tester,
    ) async {
      await pumpStage(
        tester,
        Center(child: CollectionCard(item: _item())),
        reduced: reduced,
      );
      expect(_opacity(tester), 0);

      final pointer = await mouse(tester);
      await pointer.moveTo(tester.getCenter(find.byType(CoverArt)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final half = _opacity(tester);
      expect(half, inExclusiveRange(0, 1));
      expect(_scale(tester), reduced ? 1 : inExclusiveRange(0.9, 1));

      // Leaving half way goes back from there.
      await pointer.moveTo(Offset.zero);
      await tester.pump();
      expect(_opacity(tester), closeTo(half, 0.05));
      await tester.pumpAndSettle();
      expect(_opacity(tester), 0);
    });
  }

  testWidgets('play plays the whole playlist and stays on the page', (
    tester,
  ) async {
    final stage = await pumpStage(
      tester,
      Center(child: CollectionCard(item: _item())),
    );
    final pointer = await mouse(tester);
    await pointer.moveTo(tester.getCenter(find.byType(CoverArt)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(WavePlayButton));
    await tester.pumpAndSettle();

    expect(stage.api.asked, ['playlist 7']);
    expect(stage.player.calls, ['play s1']);
    expect(stage.player.queue, hasLength(2));
    expect(stage.place, '/');
  });

  testWidgets('play on a track tile plays that track', (tester) async {
    final stage = await pumpStage(
      tester,
      Center(
        child: CollectionCard(item: _item(target: CollectionTarget.track)),
      ),
    );
    await tab(tester);
    await tab(tester);
    expect(_opacity(tester), 1, reason: 'no animation for the keyboard');
    await press(tester, LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(stage.api.asked, ['tracks 7']);
    expect(stage.player.calls, ['play 7']);
  });

  testWidgets('a failed play says so', (tester) async {
    final stage = await pumpStage(
      tester,
      Center(child: CollectionCard(item: _item())),
    );
    stage.api.set = [];
    await tab(tester);
    await tab(tester);
    await press(tester, LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text("Couldn't play Drums only"), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('an artist is round and has nothing to play', (tester) async {
    final stage = await pumpStage(
      tester,
      Center(
        child: CollectionCard(item: _item(target: CollectionTarget.artist)),
      ),
    );
    expect(find.byType(WavePlayButton), findsNothing);
    expect(tester.widget<CoverArt>(find.byType(CoverArt)).circular, isTrue);

    await tester.tap(find.byType(CoverArt));
    await tester.pumpAndSettle();
    expect(stage.place, startsWith('/artist/'));
  });

  testWidgets('a screen reader hears the tile and its play button', (
    tester,
  ) async {
    await pumpStage(tester, Center(child: CollectionCard(item: _item())));

    for (final label in ['Drums only, 18 tracks', 'Play Drums only']) {
      expect(
        find.semantics.byLabel(label).evaluate().single,
        isSemantics(label: label, isButton: true, hasTapAction: true),
      );
    }
  });

  for (final row in [false, true]) {
    testWidgets('loading keeps the keyboard on play, row=$row', (tester) async {
      final stage = await pumpStage(
        tester,
        Center(
          child: row
              ? CollectionRow(item: _item())
              : CollectionCard(item: _item()),
        ),
      );
      final answer = Completer<List<Track>>();
      stage.api.pending = answer.future;
      await tab(tester);
      if (!row) await tab(tester);
      final focus = FocusManager.instance.primaryFocus;
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.byType(WaveSpinner), findsOneWidget);
      expect(FocusManager.instance.primaryFocus, focus);

      await press(tester, LogicalKeyboardKey.enter);
      answer.complete([sample('s1')]);
      await tester.pumpAndSettle();
      expect(stage.api.asked, ['playlist 7']);
      expect(stage.player.calls, ['play s1']);
      expect(FocusManager.instance.primaryFocus, focus);
    });
  }
}
