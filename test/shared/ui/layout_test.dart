import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_icons.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import 'support.dart';

void main() {
  double opacityOf(WidgetTester tester, String text) => tester
      .widget<Opacity>(
        find
            .ancestor(of: find.text(text), matching: find.byType(Opacity))
            .first,
      )
      .opacity;

  testWidgets('WaveSkeleton appears only after 150 ms and then rests', (
    tester,
  ) async {
    await pumpKit(tester, const WaveSkeleton(width: 80));
    AnimatedOpacity fade() =>
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));

    await tester.pump(const Duration(milliseconds: 100));
    expect(fade().opacity, 0);
    await tester.pump(const Duration(milliseconds: 60));
    expect(fade().opacity, 1);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  group('WaveReveal', () {
    Widget underTest({required bool visible, VoidCallback? onHidden}) =>
        WaveReveal(
          visible: visible,
          style: WaveRevealStyle.collapse,
          onHidden: onHidden,
          child: const SizedBox(height: 48, width: 200, child: Text('Row')),
        );

    testWidgets('folds away, and unfolds again from midway', (tester) async {
      var gone = 0;
      await pumpKit(tester, underTest(visible: true));
      await pumpKit(tester, underTest(visible: false, onHidden: () => gone++));
      await tester.pump(const Duration(milliseconds: 40));
      final midway = tester.getSize(find.byType(WaveReveal)).height;
      expect(midway, inExclusiveRange(0, 48));

      await pumpKit(tester, underTest(visible: true, onHidden: () => gone++));
      expect(tester.getSize(find.byType(WaveReveal)).height, midway);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(WaveReveal)).height, 48);

      await pumpKit(tester, underTest(visible: false, onHidden: () => gone++));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(WaveReveal)).height, 0);
      expect(gone, 1);
    });

    testWidgets('keeps its height while fading when reduced', (tester) async {
      await pumpKit(tester, underTest(visible: true), reduced: true);
      await pumpKit(tester, underTest(visible: false), reduced: true);
      await tester.pump(const Duration(milliseconds: 40));

      expect(tester.getSize(find.byType(WaveReveal)).height, 48);
      expect(opacityOf(tester, 'Row'), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(WaveReveal)).height, 0);
    });
  });

  testWidgets('WaveSwap cross-fades and lets go of the old content', (
    tester,
  ) async {
    var taps = 0;
    Widget page(int id) => WaveSwap(
      id: id,
      child: GestureDetector(
        onTap: () => taps = id,
        child: SizedBox(width: 100, height: 40, child: Text('Page $id')),
      ),
    );
    await pumpKit(tester, page(1));
    await pumpKit(tester, page(2));
    await tester.pump(const Duration(milliseconds: 60));

    expect(find.text('Page 1'), findsOneWidget);
    await tester.tap(find.text('Page 2'));
    expect(taps, 2);
    await tester.pumpAndSettle();
    expect(find.text('Page 1'), findsNothing);
  });

  testWidgets('HoverRow and WaveCard tell their content about hover', (
    tester,
  ) async {
    await pumpKit(
      tester,
      SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            HoverRow(
              onTap: () {},
              builder: (_, hovered) => Text('row $hovered'),
            ),
            WaveCard(
              onTap: () {},
              builder: (_, hovered) => Text('card $hovered'),
            ),
          ],
        ),
      ),
    );
    final pointer = await mouse(tester);

    await pointer.moveTo(tester.getCenter(find.text('row false')));
    await tester.pump();
    expect(find.text('row true'), findsOneWidget);
    await pointer.moveTo(tester.getCenter(find.text('card false')));
    await tester.pump();
    expect(find.text('card true'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('CoverGrid fits as many tiles as the width allows', (
    tester,
  ) async {
    await pumpKit(
      tester,
      SizedBox(
        width: 500,
        child: CoverGrid(
          minTile: 150,
          children: [
            for (var i = 0; i < 4; i++) SizedBox(key: ValueKey(i), height: 20),
          ],
        ),
      ),
    );

    final first = tester.getRect(find.byKey(const ValueKey(0)));
    final fourth = tester.getRect(find.byKey(const ValueKey(3)));
    expect(first.width, 156);
    expect(fourth.top, greaterThan(first.top));
  });

  testWidgets('SectionHeader and EmptyState offer their action', (
    tester,
  ) async {
    var taps = 0;
    await pumpKit(
      tester,
      SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SectionHeader(
              title: 'Recently played',
              actionLabel: 'See all',
              onAction: () => taps++,
            ),
            EmptyState(
              icon: WaveIcons.heart,
              title: 'No likes yet',
              subtitle: 'Press the heart on a track',
              actionLabel: 'Open Home',
              onAction: () => taps++,
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.text('See all'));
    await tester.tap(find.text('Open Home'));
    await tester.pumpAndSettle();

    expect(taps, 2);
  });
}
