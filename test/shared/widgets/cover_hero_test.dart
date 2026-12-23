import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/shared/widgets/cover_art.dart';
import 'package:waveform_app/shared/widgets/cover_hero.dart';
import 'package:waveform_app/shared/widgets/track_row.dart';

import '../ui/support.dart' show press, tab;
import 'support.dart';

Widget _twice() => Padding(
  padding: const EdgeInsets.all(24),
  child: Column(
    children: [
      TrackRow(track: sample('1')),
      const SizedBox(height: 200),
      TrackRow(track: sample('1')),
    ],
  ),
);

Widget _page(String id) => Scaffold(
  body: Align(
    alignment: Alignment.bottomRight,
    child: CoverHero(
      tag: 'cover-track-$id',
      page: true,
      child: CoverArt(seed: id, size: 288),
    ),
  ),
);

/// The cover on its way: the one that is as large as neither end.
Iterable<Size> _flying(WidgetTester tester) => tester
    .renderObjectList<RenderBox>(find.byType(CoverArt))
    .map((box) => box.size)
    .where((size) => size.width > 37 && size.width < 287);

void main() {
  testWidgets('the clicked cover flies, also when the track is on the page '
      'twice', (tester) async {
    final stage = await pumpStage(tester, _twice(), trackPage: _page);

    await tester.tap(find.text('Track 1').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    expect(_flying(tester), hasLength(1));
    final radius = tester
        .widgetList<CoverArt>(find.byType(CoverArt))
        .firstWhere((cover) => cover.size == null)
        .radius!;
    expect(radius, inExclusiveRange(3, 5));

    await tester.pumpAndSettle();
    stage.router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_flying(tester), hasLength(1));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('nothing flies when the page was opened from the keyboard', (
    tester,
  ) async {
    final stage = await pumpStage(tester, _twice(), trackPage: _page);
    await tab(tester);
    await tab(tester);
    await press(tester, LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 100));

    expect(stage.place, '/track/1');
    expect(_flying(tester), isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('nothing flies with reduced motion', (tester) async {
    await pumpStage(tester, _twice(), trackPage: _page, reduced: true);
    await tester.tap(find.text('Track 1').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(_flying(tester), isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('a row that got another track gives up the old one', (
    tester,
  ) async {
    final reused = GlobalKey<CoverHeroState>();
    final other = GlobalKey<CoverHeroState>();
    Future<void> show(String tag) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Column(
          children: [
            CoverHero(
              key: reused,
              tag: tag,
              child: const CoverArt(seed: 'a', size: 36),
            ),
            CoverHero(
              key: other,
              tag: 'cover-track-1',
              child: const CoverArt(seed: 'b', size: 36),
            ),
          ],
        ),
      ),
    );
    bool travels(GlobalKey key) => tester
        .widget<HeroMode>(
          find
              .descendant(of: find.byKey(key), matching: find.byType(HeroMode))
              .first,
        )
        .enabled;

    WaveInput.keyboard = false;
    await show('cover-track-1');
    reused.currentState!.depart();
    await show('cover-track-2');
    reused.currentState!.depart();
    other.currentState!.depart();
    await tester.pump();

    expect(travels(reused), isTrue);
    expect(travels(other), isTrue);
  });
}
