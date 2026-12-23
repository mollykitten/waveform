import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/ui/wave_anchored.dart';

import 'support.dart';

const _entries = <WaveMenuEntry<String>>[
  WaveMenuItem(value: 'play', label: 'Play'),
  WaveMenuItem(value: 'off', label: 'Unavailable', enabled: false),
  WaveMenuDivider(),
  WaveMenuItem(value: 'queue', label: 'Add to queue'),
];

void main() {
  group('showWaveMenu', () {
    String? chosen;
    late bool closed;

    Widget underTest() {
      chosen = null;
      closed = false;
      return Builder(
        builder: (context) => WaveButton(
          label: 'Menu',
          onTap: () async {
            chosen = await showWaveMenu<String>(context, entries: _entries);
            closed = true;
          },
        ),
      );
    }

    final panel = find.byType(WaveMenuPanel<String>);

    testWidgets('grows from its button and picks on click', (tester) async {
      await pumpKit(tester, underTest());

      await tester.tap(find.byType(WaveButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final opacity = tester
          .widget<FadeTransition>(
            find
                .ancestor(of: panel, matching: find.byType(FadeTransition))
                .first,
          )
          .opacity
          .value;
      expect(opacity, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      final button = tester.getRect(find.byType(WaveButton));
      expect(tester.getRect(panel).top, closeTo(button.bottom + 6, 0.01));

      await tester.tap(find.text('Add to queue'));
      await tester.pumpAndSettle();
      expect(chosen, 'queue');
      expect(panel, findsNothing);
    });

    testWidgets('Esc and a click outside close it', (tester) async {
      await pumpKit(tester, underTest());

      await tester.tap(find.byType(WaveButton));
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(closed, isTrue);
      expect(chosen, isNull);

      await tester.tap(find.byType(WaveButton));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
    });

    testWidgets('from the keyboard: no motion, arrows skip disabled, '
        'the focus comes back', (tester) async {
      await pumpKit(tester, underTest());
      await tab(tester);
      final opener = FocusManager.instance.primaryFocus;

      await press(tester, LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'Play');
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'Add to queue');
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'Play');
      await press(tester, LogicalKeyboardKey.arrowUp);
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(chosen, 'queue');
      expect(FocusManager.instance.primaryFocus, opener);
    });

    testWidgets('stays inside the window', (tester) async {
      await pumpKit(
        tester,
        Align(
          alignment: Alignment.bottomRight,
          child: Builder(
            builder: (context) => WaveButton(
              label: 'Menu',
              onTap: () => showWaveMenu<String>(context, entries: _entries),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(WaveButton));
      await tester.pumpAndSettle();

      final rect = tester.getRect(panel);
      final window = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(rect.right, lessThanOrEqualTo(window.width - 8));
      expect(
        rect.bottom,
        lessThan(tester.getRect(find.byType(WaveButton)).top),
      );
    });

    testWidgets('only fades when motion is reduced', (tester) async {
      await pumpKit(tester, underTest(), reduced: true);

      await tester.tap(find.byType(WaveButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      expect(
        find.ancestor(of: panel, matching: find.byType(Transform)),
        findsNothing,
      );
      await tester.pumpAndSettle();
    });
  });

  test('AnchorLayout flips and clamps', () {
    const layout = AnchorLayout(Rect.fromLTWH(380, 280, 20, 20));

    final at = layout.getPositionForChild(
      const Size(400, 300),
      const Size(150, 100),
    );

    expect(at, const Offset(242, 174));
  });

  testWidgets('WavePopover opens by its button and closes on Esc', (
    tester,
  ) async {
    await pumpKit(
      tester,
      WavePopover(
        anchor: (context, open) =>
            WaveIconButton(icon: Icons.volume_up, label: 'Volume', onTap: open),
        content: (context) => const Text('Loud'),
      ),
    );

    await tester.tap(find.byType(WaveIconButton));
    await tester.pumpAndSettle();
    expect(find.text('Loud'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('Loud'), findsNothing);
  });

  group('WaveTooltip', () {
    Widget two() => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final name in ['one', 'two'])
          WaveTooltip(
            message: 'About $name',
            child: SizedBox(width: 60, height: 30, child: Text(name)),
          ),
      ],
    );

    testWidgets('waits, then a neighbour answers at once', (tester) async {
      await pumpKit(tester, two());
      final pointer = await mouse(tester);

      await pointer.moveTo(tester.getCenter(find.text('one')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('About one'), findsNothing);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('About one'), findsOneWidget);

      await pointer.moveTo(tester.getCenter(find.text('two')));
      await tester.pump(const Duration(milliseconds: 90));
      await tester.pump();
      expect(find.text('About two'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('About two'), findsNothing);
    });

    testWidgets('a tooltip that never showed leaves cleanly', (tester) async {
      await pumpKit(tester, two());
      await pumpKit(tester, const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });

  group('showToast', () {
    Widget underTest({ToastAction? action}) => Builder(
      builder: (context) => WaveButton(
        label: 'Say',
        onTap: () => showToast(context, 'Added to queue', action: action),
      ),
    );

    final toast = find.text('Added to queue');

    testWidgets('rises, waits and leaves by itself', (tester) async {
      await pumpKit(tester, underTest());

      await tester.tap(find.byType(WaveButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final rising = tester.getTopLeft(toast).dy;
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(toast).dy, lessThan(rising));

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(toast, findsNothing);
    });

    testWidgets('dismissed midway it goes back from where it is', (
      tester,
    ) async {
      await pumpKit(tester, underTest());
      await tester.tap(find.byType(WaveButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final midway = tester.getTopLeft(toast).dy;

      await tester.tapAt(tester.getCenter(toast));
      await tester.pump();

      expect(tester.getTopLeft(toast).dy, closeTo(midway, 1));
      await tester.pumpAndSettle();
      expect(toast, findsNothing);
    });

    testWidgets('stays while hovered and runs its action', (tester) async {
      var ran = 0;
      await pumpKit(
        tester,
        underTest(action: (label: 'Undo', onTap: () => ran++)),
      );
      await tester.tap(find.byType(WaveButton));
      await tester.pumpAndSettle();
      final pointer = await mouse(tester);
      await pointer.moveTo(tester.getCenter(toast));
      await tester.pump(const Duration(seconds: 10));
      expect(toast, findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(ran, 1);
      expect(toast, findsNothing);
    });
  });

  testWidgets('showWaveDialog returns the action, or null on Esc', (
    tester,
  ) async {
    final results = <bool?>[];
    await pumpKit(
      tester,
      Builder(
        builder: (context) => WaveButton(
          label: 'Ask',
          onTap: () async => results.add(
            await showWaveDialog<bool>(
              context,
              title: 'Clear covers?',
              actions: const [WaveDialogAction(label: 'Clear', value: true)],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(results, [true, null]);
    expect(find.text('Clear covers?'), findsNothing);
  });
}
