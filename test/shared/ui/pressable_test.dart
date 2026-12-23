import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_icons.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import 'support.dart';

void main() {
  final button = find.byType(WaveButton);

  bool ringShown(WidgetTester tester) => tester
      .widget<WaveFocusRing>(
        find.descendant(of: button, matching: find.byType(WaveFocusRing)),
      )
      .visible;

  testWidgets('shrinks on pointer down, before the finger lifts', (
    tester,
  ) async {
    var taps = 0;
    await pumpKit(tester, WaveButton(label: 'Play', onTap: () => taps++));

    final gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(pressScale(tester, button), closeTo(0.97, 0.001));
    expect(taps, 0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(pressScale(tester, button), closeTo(1, 0.001));
  });

  testWidgets('releasing halfway springs back from where it is', (
    tester,
  ) async {
    await pumpKit(tester, WaveButton(label: 'Play', onTap: () {}));

    final gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final held = pressScale(tester, button);
    await gesture.cancel();
    await tester.pump(const Duration(milliseconds: 1));

    expect(pressScale(tester, button), closeTo(held, 0.005));
    await tester.pumpAndSettle();
    expect(pressScale(tester, button), closeTo(1, 0.001));
  });

  testWidgets('does not move when motion is reduced', (tester) async {
    await pumpKit(
      tester,
      WaveButton(label: 'Play', onTap: () {}),
      reduced: true,
    );

    final gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 120));

    expect(pressScale(tester, button), 1);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('Tab focuses with a frame, Enter and Space press', (
    tester,
  ) async {
    var taps = 0;
    await pumpKit(tester, WaveButton(label: 'Play', onTap: () => taps++));
    expect(ringShown(tester), isFalse);

    await tab(tester);
    expect(ringShown(tester), isTrue);
    await press(tester, LogicalKeyboardKey.enter);
    await press(tester, LogicalKeyboardKey.space);

    expect(taps, 2);
    await tester.pumpAndSettle();
  });

  testWidgets('a disabled button is skipped and does nothing', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpKit(tester, const WaveButton(label: 'Play'));

    await tab(tester);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(ringShown(tester), isFalse);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Play')),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
    );
    handle.dispose();
  });

  testWidgets('a button inside a card takes the press alone', (tester) async {
    var card = 0;
    var inner = 0;
    await pumpKit(
      tester,
      SizedBox(
        width: 300,
        child: WaveCard(
          onTap: () => card++,
          child: Align(
            alignment: Alignment.centerLeft,
            child: WaveButton(label: 'Play', onTap: () => inner++),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(pressScale(tester, find.byType(WaveCard)), closeTo(1, 0.001));
    await gesture.up();
    await tester.pumpAndSettle();

    expect((card, inner), (0, 1));
  });

  testWidgets('every icon button names itself to a screen reader', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpKit(
      tester,
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          WaveIconButton(
            icon: WaveIcons.shuffle,
            label: 'Shuffle',
            selected: true,
            onTap: () {},
          ),
          WavePlayButton(playing: false, onTap: () {}),
          WaveLikeButton(liked: true, onTap: () {}),
        ],
      ),
    );

    for (final label in ['Shuffle', 'Play', 'Unlike']) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    handle.dispose();
  });

  testWidgets('right click and Shift+F10 ask for the secondary action', (
    tester,
  ) async {
    final asked = <Offset>[];
    var taps = 0;
    await pumpKit(
      tester,
      SizedBox(
        width: 300,
        child: HoverRow(
          onTap: () => taps++,
          onSecondaryTap: asked.add,
          child: const Text('Row'),
        ),
      ),
    );

    final at = tester.getCenter(find.text('Row'));
    await tester.tapAt(at, buttons: kSecondaryButton);
    await tab(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await press(tester, LogicalKeyboardKey.f10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();

    expect(asked, hasLength(2));
    expect(asked.first, at);
    expect(taps, 0);
  });
}
