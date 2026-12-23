import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/features/recommendations/widgets/wave_track_slide.dart';
import 'package:waveform_app/shared/ui/ui.dart';

void main() {
  setUp(() => WaveInput.keyboard = false);

  Widget slide(String id, {bool reduced = false}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: Center(
        child: WaveTrackSlide(id: id, child: Text(id)),
      ),
    ),
  );

  double x(WidgetTester tester, String text) =>
      tester.getCenter(find.text(text)).dx;
  double opacity(WidgetTester tester, String text) => tester
      .widget<Opacity>(
        find.ancestor(of: find.text(text), matching: find.byType(Opacity)),
      )
      .opacity;
  const frame = Duration(milliseconds: 16);

  testWidgets('the old track goes left, the next one comes from the right', (
    tester,
  ) async {
    await tester.pumpWidget(slide('one'));
    final middle = x(tester, 'one');
    await tester.pumpWidget(slide('two'));
    await tester.pump(frame);
    await tester.pump(frame);
    expect(x(tester, 'one'), lessThan(middle));
    expect(x(tester, 'two'), greaterThan(middle));
    await tester.pumpAndSettle();
    expect(find.text('one'), findsNothing);
    expect(x(tester, 'two'), middle);
    expect(opacity(tester, 'two'), 1);
  });

  testWidgets('an interrupted arrival leaves from where it was', (
    tester,
  ) async {
    await tester.pumpWidget(slide('one'));
    await tester.pumpWidget(slide('two'));
    await tester.pump(frame);
    await tester.pump(frame * 2);
    final (at, seen) = (x(tester, 'two'), opacity(tester, 'two'));
    await tester.pumpWidget(slide('three'));
    expect(x(tester, 'two'), closeTo(at, .5));
    expect(opacity(tester, 'two'), closeTo(seen, .02));
    await tester.pump(frame);
    await tester.pump(frame);
    expect(x(tester, 'two'), lessThan(at));
    expect(opacity(tester, 'two'), lessThan(seen));
    await tester.pumpAndSettle();
    expect(find.text('two'), findsNothing);
    expect(find.text('three'), findsOneWidget);
  });

  testWidgets('reduced motion only fades', (tester) async {
    await tester.pumpWidget(slide('one', reduced: true));
    final middle = x(tester, 'one');
    await tester.pumpWidget(slide('two', reduced: true));
    await tester.pump(frame);
    await tester.pump(frame * 2);
    expect(x(tester, 'one'), middle);
    expect(x(tester, 'two'), middle);
    expect(opacity(tester, 'two'), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 121));
    await tester.pump();
    expect(find.text('one'), findsNothing);
    expect(opacity(tester, 'two'), 1);
  });

  testWidgets('a key press changes the track at once', (tester) async {
    await tester.pumpWidget(slide('one'));
    // Any pressable starts the watch; here the key itself is enough.
    WaveInput.watch();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpWidget(slide('two'));
    expect(find.text('one'), findsNothing);
    expect(opacity(tester, 'two'), 1);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('a long title leaves whole when a short one comes', (
    tester,
  ) async {
    await tester.pumpWidget(slide('a rather long title'));
    final width = tester.getSize(find.text('a rather long title')).width;
    await tester.pumpWidget(slide('b'));
    await tester.pump(frame);
    expect(tester.getSize(find.text('a rather long title')).width, width);
    await tester.pumpAndSettle();
  });

  testWidgets('leaves nothing behind when closed halfway', (tester) async {
    await tester.pumpWidget(slide('one'));
    await tester.pumpWidget(slide('two'));
    await tester.pump(frame);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
