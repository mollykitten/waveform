import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/core/api/listening_heatmap.dart';
import 'package:waveform_app/features/stats/listening_heatmap_view.dart';

import '../recommendations/visual_test_fonts.dart';

const _grid = ValueKey('listening-heatmap-grid');

// 2026-12-15 — вторник.
final _map = ListeningHeatmap.fromTimes([
  DateTime(2026, 12, 15, 21, 5),
  DateTime(2026, 12, 15, 21, 40),
  DateTime(2026, 12, 14, 9),
]);

Future<void> _pump(
  WidgetTester tester,
  ListeningHeatmap heatmap, {
  int sampled = 3,
  double width = 704,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: ListeningHeatmapView(heatmap: heatmap, sampled: sampled),
          ),
        ),
      ),
    ),
  );
}

Offset _cell(WidgetTester tester, int weekday, int hour) {
  final grid = tester.getRect(find.byKey(_grid));
  return grid.topLeft +
      Offset((hour + 0.5) * grid.width / 24, (weekday - 0.5) * grid.height / 7);
}

void main() {
  setUpAll(installVisualTestFonts);

  test('heat colour runs from surface to the accent', () {
    expect(heatColor(0, 9, WaveColors.dark), WaveColors.dark.surface);
    expect(heatColor(9, 9, WaveColors.dark), WaveColors.dark.accent);
    expect(heatColor(1, 100, WaveColors.dark), isNot(WaveColors.dark.surface));
  });

  testWidgets('paints the grid with day and hour labels', (tester) async {
    await _pump(tester, _map);

    // Пустые, чуть тёплые (1 из 2) и самая горячая ячейка.
    for (final color in [
      WaveColors.dark.surface,
      heatColor(1, 2, WaveColors.dark),
      WaveColors.dark.accent,
    ]) {
      expect(find.byKey(_grid), paints..something(_draws(color)));
    }
    for (final label in ['Mon', 'Sun', '0', '12', '21']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('hover shows day, hour and play count', (tester) async {
    await _pump(tester, _map);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    await mouse.moveTo(_cell(tester, DateTime.tuesday, 21));
    await tester.pump();
    expect(find.text('Tue 21:00, 2 plays'), findsOneWidget);

    await mouse.moveTo(_cell(tester, DateTime.sunday, 23));
    await tester.pump();
    expect(find.text('Sun 23:00, 0 plays'), findsOneWidget);

    await mouse.moveTo(const Offset(780, 580));
    await tester.pump();
    expect(find.textContaining(':00, '), findsNothing);
  });

  testWidgets('tooltip stays inside the widget at every edge', (tester) async {
    await _pump(tester, _map);
    final view = tester.getRect(find.byType(ListeningHeatmapView));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    for (final (day, hour) in [(1, 0), (1, 23), (7, 0), (7, 23)]) {
      await mouse.moveTo(_cell(tester, day, hour));
      await tester.pump();
      final tip = tester.getRect(find.textContaining(':00, '));
      expect(view.expandToInclude(tip), view, reason: '$day $hour');
    }
  });

  testWidgets('labels the map as a timestamped sample', (tester) async {
    await _pump(tester, _map, sampled: 5);

    expect(
      find.text('3 of these 5 plays have a time. Shown in your local time.'),
      findsOneWidget,
    );
  });

  testWidgets('describes itself to screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _map);

    expect(
      find.bySemanticsLabel(
        RegExp('Busiest: Tuesday 21:00, 2 plays.*Monday 1, Tuesday 2'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('empty map explains itself and draws no grid', (tester) async {
    await _pump(tester, const ListeningHeatmap.empty(), sampled: 4);

    expect(find.byKey(_grid), findsNothing);
    expect(
      find.text('SoundCloud gave no times for these plays.'),
      findsOneWidget,
    );
  });

  testWidgets('fits the narrowest content column', (tester) async {
    await _pump(tester, _map, width: 420);

    expect(tester.takeException(), isNull);
  });
}

PaintPatternPredicate _draws(Color color) =>
    (method, arguments) =>
        method == #drawRRect &&
        (arguments[1] as Paint).color.toARGB32() == color.toARGB32();
