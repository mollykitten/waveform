import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/cover_art.dart';
import 'package:waveform_app/shared/widgets/go_plus_badge.dart';
import 'package:waveform_app/shared/widgets/track_row.dart';
import 'package:waveform_app/shared/widgets/waveform_view.dart';

import '../ui/support.dart' show mouse, press, tab;
import 'support.dart';

final _long = 'Очень длинное название ' * 12;

Widget _at(double width, Widget row) => Align(
  alignment: Alignment.topLeft,
  child: Padding(
    padding: const EdgeInsets.all(24),
    child: SizedBox(width: width, child: row),
  ),
);

Color _fill(WidgetTester tester) =>
    (tester
                .widget<AnimatedContainer>(
                  find.byKey(const ValueKey('hover-row-fill')).first,
                )
                .decoration!
            as BoxDecoration)
        .color!;

void main() {
  for (final width in [360.0, 1100.0]) {
    testWidgets('fits $width px with a long title', (tester) async {
      await pumpStage(
        tester,
        _at(
          width,
          TrackRow(
            track: sample('1', title: _long, artist: _long, goPlus: true),
            index: 100,
            showPlays: true,
            trailing: '3 days ago',
            onRemove: () {},
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(TrackRow)).height, 48);
      final wide = width >= 760 ? findsOneWidget : findsNothing;
      expect(find.byType(WaveformView), wide);
      expect(find.text('129K'), wide);
      expect(find.byType(GoPlusBadge), findsOneWidget);
      expect(find.text('3:27'), findsOneWidget);
    });
  }

  testWidgets('plays and waveform can be left out', (tester) async {
    await pumpStage(
      tester,
      _at(1100, TrackRow(track: sample('1'), showWaveform: false)),
    );

    expect(find.byType(WaveformView), findsNothing);
    expect(find.text('129K'), findsNothing);
  });

  testWidgets('a set of hours keeps the duration column in line', (
    tester,
  ) async {
    await pumpStage(
      tester,
      _at(
        1100,
        Column(
          children: [
            TrackRow(track: sample('1')),
            TrackRow(track: sample('2', minutes: 95)),
          ],
        ),
      ),
    );

    double edge(String text) => tester.getTopRight(find.text(text)).dx;
    expect(edge('1:35:27'), edge('3:27'));
    expect(tester.getSize(find.text('3:27')).width, lessThan(56));
    double heart(int i) =>
        tester.getCenter(find.byType(WaveLikeButton).at(i)).dx;
    expect(heart(0), heart(1));
  });

  testWidgets('a click beside the text plays the row in its queue', (
    tester,
  ) async {
    final queue = [sample('1'), sample('2')];
    final stage = await pumpStage(
      tester,
      _at(1100, TrackRow(track: queue[1], queue: queue)),
    );
    final row = tester.getRect(find.byType(TrackRow));

    await tester.tapAt(Offset(row.left + 420, row.center.dy));
    await tester.pump();

    expect(stage.player.calls, ['play 2']);
    expect(stage.player.queue, queue);
    expect(stage.place, '/');
    await tester.pumpAndSettle();
  });

  testWidgets('title, artist and cover lead to their pages', (tester) async {
    final stage = await pumpStage(
      tester,
      _at(1100, TrackRow(track: sample('1'))),
    );
    for (final (finder, place) in [
      (find.text('Track 1'), '/track/1'),
      (find.text('Ines Okafor'), '/artist/Ines%20Okafor'),
      (find.byType(CoverArt), '/track/1'),
    ]) {
      await tester.tap(finder);
      await tester.pumpAndSettle();
      expect(Uri.decodeFull(stage.place), Uri.decodeFull(place));
      stage.router.pop();
      await tester.pumpAndSettle();
    }
    expect(stage.player.calls, isEmpty);
  });

  testWidgets('the number gives way to play under the pointer', (tester) async {
    await pumpStage(tester, _at(1100, TrackRow(track: sample('1'), index: 7)));
    double shown(Finder of) => tester
        .widget<AnimatedOpacity>(
          find.ancestor(of: of, matching: find.byType(AnimatedOpacity)).first,
        )
        .opacity;
    expect(shown(find.text('7')), 1);
    expect(shown(find.byType(WavePlayPauseIcon)), 0);

    final pointer = await mouse(tester);
    await pointer.moveTo(tester.getCenter(find.byType(TrackRow)));
    await tester.pumpAndSettle();

    expect(shown(find.text('7')), 0);
    expect(shown(find.byType(WavePlayPauseIcon)), 1);
  });

  testWidgets('the playing row is filled and shows an orange pause', (
    tester,
  ) async {
    final track = sample('1');
    final stage = await pumpStage(
      tester,
      _at(1100, TrackRow(track: track, index: 7)),
      player: PlayerState(track: track, isPlaying: true),
    );
    WavePlayPauseIcon icon() => tester.widget(find.byType(WavePlayPauseIcon));

    expect(_fill(tester), WaveColors.dark.surface);
    expect(icon().playing, isTrue);
    expect(icon().color, WaveColors.dark.accent);

    await tester.tap(find.byType(WavePlayPauseIcon));
    await tester.pumpAndSettle();
    expect(stage.player.calls, ['toggle']);
    expect(icon().playing, isFalse);
  });

  testWidgets('only the current row seeks', (tester) async {
    final track = sample('1');
    final stage = await pumpStage(
      tester,
      _at(
        1100,
        Column(
          children: [
            TrackRow(track: track),
            TrackRow(track: sample('2')),
          ],
        ),
      ),
      player: PlayerState(track: track, isPlaying: true),
    );

    await tester.tapAt(tester.getCenter(find.byType(WaveformView).first));
    await tester.pump();
    expect(stage.player.calls.single, startsWith('seek 0.5'));

    await tester.tapAt(tester.getCenter(find.byType(WaveformView).last));
    await tester.pump();
    expect(stage.player.calls.last, 'play 2');
    await tester.pumpAndSettle();
  });

  testWidgets('position ticks do not rebuild the row', (tester) async {
    final track = sample('1');
    final stage = await pumpStage(
      tester,
      _at(1100, TrackRow(track: track)),
      player: PlayerState(track: track, isPlaying: true),
    );
    final before = tester.widget(find.byType(HoverRow));

    stage.player.tick(const Duration(seconds: 60));
    await tester.pump();

    expect(tester.widget(find.byType(HoverRow)), same(before));
    expect(
      tester.widget<WaveformView>(find.byType(WaveformView)).progress,
      closeTo(60 / 207, 0.001),
    );
  });

  testWidgets('every button has one name for a screen reader', (tester) async {
    await pumpStage(
      tester,
      _at(1100, TrackRow(track: sample('1'), onRemove: () {})),
      liked: {'1'},
    );
    for (final label in [
      'Play Track 1',
      'Unlike Track 1',
      'Remove Track 1',
      'Track 1',
      'Ines Okafor',
    ]) {
      expect(find.semantics.byLabel(label), findsOne, reason: label);
      expect(
        find.semantics.byLabel(label).evaluate().single,
        isSemantics(isButton: true, hasTapAction: true, label: label),
      );
    }
  });

  testWidgets('remove shows on hover and on keyboard focus', (tester) async {
    var removed = 0;
    await pumpStage(
      tester,
      _at(1100, TrackRow(track: sample('1'), onRemove: () => removed++)),
    );
    final button = find.byTooltip('Remove');
    double opacity() => tester
        .widget<AnimatedOpacity>(
          find
              .ancestor(
                of: find.byKey(const ValueKey('row-remove')),
                matching: find.byType(AnimatedOpacity),
              )
              .first,
        )
        .opacity;
    expect(button, findsNothing);
    expect(opacity(), 0);

    await tab(tester);
    expect(opacity(), 1);
    // Play, title, artist, like, remove.
    for (var i = 0; i < 4; i++) {
      await tab(tester);
    }
    await press(tester, LogicalKeyboardKey.enter);
    expect(removed, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('right click and the menu key open the track menu', (
    tester,
  ) async {
    final stage = await pumpStage(
      tester,
      _at(1100, TrackRow(track: sample('1'))),
    );
    await tester.tap(find.byType(TrackRow), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play next'));
    await tester.pumpAndSettle();
    expect(stage.player.calls, ['next 1']);

    await tab(tester);
    await press(tester, LogicalKeyboardKey.contextMenu);
    await tester.pumpAndSettle();
    expect(find.text('Play next'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  });

  testWidgets('the menu still works when its row has left the list', (
    tester,
  ) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    final stage = await pumpStage(
      tester,
      _at(
        1100,
        ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, value, _) =>
              value ? TrackRow(track: sample('1')) : const SizedBox(height: 40),
        ),
      ),
    );
    Future<void> pick(String label) async {
      shown.value = true;
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TrackRow), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      shown.value = false;
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await pick('Play next');
    expect(stage.player.calls, ['next 1']);
    await pick('Open track page');
    expect(stage.place, '/track/1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the fill reaches 8 px past the content on both sides', (
    tester,
  ) async {
    await pumpStage(tester, _at(1100, TrackRow(track: sample('1'))));

    final fill = tester.getRect(find.byKey(const ValueKey('hover-row-fill')));
    final row = tester.getRect(find.byType(TrackRow));
    expect(fill.left, row.left - 8);
    expect(fill.right, row.right + 8);
  });
}
