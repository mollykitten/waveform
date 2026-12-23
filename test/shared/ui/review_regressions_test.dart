import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import 'support.dart';

class _Skip extends Intent {
  const _Skip();
}

/// The window's Shift+arrow shortcuts, as `shortcut_bindings.dart` has them.
Widget _underShiftShortcuts(List<int> reached, Widget child) => Shortcuts(
  shortcuts: const {
    SingleActivator(LogicalKeyboardKey.arrowRight, shift: true): _Skip(),
    SingleActivator(LogicalKeyboardKey.arrowUp, shift: true): _Skip(),
  },
  child: Actions(
    actions: {_Skip: CallbackAction<_Skip>(onInvoke: (_) => reached.add(1))},
    child: child,
  ),
);

void main() {
  testWidgets('Shift+arrows reach the window from any kit control', (
    tester,
  ) async {
    final controls = <String, (Widget, LogicalKeyboardKey)>{
      'slider': (
        SizedBox(
          width: 200,
          child: WaveSlider(
            label: 'v',
            value: 0.5,
            onChanged: (_) => fail('v'),
          ),
        ),
        LogicalKeyboardKey.arrowRight,
      ),
      'tabs': (
        SizedBox(
          width: 300,
          child: WaveTabs(
            tabs: const ['A', 'B'],
            current: 0,
            onSelect: (_) => fail('tabs'),
          ),
        ),
        LogicalKeyboardKey.arrowRight,
      ),
      'choice': (
        WaveChoice(
          options: const ['A', 'B'],
          selected: 0,
          onSelect: (_) => fail('choice'),
        ),
        LogicalKeyboardKey.arrowUp,
      ),
    };
    for (final MapEntry(key: name, value: (control, key)) in controls.entries) {
      final reached = <int>[];
      await pumpKit(
        tester,
        KeyedSubtree(
          key: ValueKey(name),
          child: _underShiftShortcuts(reached, control),
        ),
      );
      await tab(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await press(tester, key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      expect(reached, hasLength(1), reason: name);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a key pressed anywhere stops motion, a click brings it back', (
    tester,
  ) async {
    await pumpKit(
      tester,
      const WavePlayPauseIcon(playing: false, color: Colors.red),
    );
    WaveInput.keyboard = false;

    await press(tester, LogicalKeyboardKey.keyL);
    expect(WaveInput.keyboard, isTrue);
    await pumpKit(
      tester,
      const WavePlayPauseIcon(playing: false, color: Colors.red),
    );
    await press(tester, LogicalKeyboardKey.space);
    await tester.pumpWidget(const SizedBox());

    await pumpKit(tester, const SizedBox(width: 50, height: 50));
    WaveInput.keyboard = true;
    await tester.tapAt(const Offset(5, 5));
    expect(WaveInput.keyboard, isFalse);
  });

  testWidgets('play/pause does not morph after a key press', (tester) async {
    Widget icon(bool playing) =>
        WavePlayPauseIcon(playing: playing, color: Colors.red);
    await pumpKit(tester, icon(false));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    final keyboard = WaveInput.keyboard;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Center(child: icon(true))),
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Center(child: icon(false))),
      ),
    );

    expect(keyboard, isTrue);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a tooltip is not warm after a long pause without frames', (
    tester,
  ) async {
    await pumpKit(
      tester,
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final name in ['one', 'two'])
            WaveTooltip(
              message: 'About $name',
              child: SizedBox(width: 60, height: 30, child: Text(name)),
            ),
        ],
      ),
    );
    final pointer = await mouse(tester);
    await pointer.moveTo(tester.getCenter(find.text('one')));
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pumpAndSettle();
    await pointer.moveTo(Offset.zero);
    await tester.pumpAndSettle();

    // The clock runs on while nothing is drawn.
    await tester.binding.delayed(const Duration(minutes: 1));
    await pointer.moveTo(tester.getCenter(find.text('two')));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('About two'), findsNothing);
    await pointer.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('right click on a button inside a row opens the row menu', (
    tester,
  ) async {
    var asked = 0;
    await pumpKit(
      tester,
      SizedBox(
        width: 300,
        child: HoverRow(
          onSecondaryTap: (_) => asked++,
          child: Row(
            children: [
              WaveLikeButton(liked: false, onTap: () {}),
              const WaveIconButton(icon: Icons.add, label: 'Off'),
            ],
          ),
        ),
      ),
    );

    for (final target in [WaveLikeButton, WaveIconButton]) {
      await tester.tap(find.byType(target), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
    }

    expect(asked, 2);
  });

  testWidgets('a row shows its hover buttons to the keyboard too', (
    tester,
  ) async {
    var liked = 0;
    await pumpKit(
      tester,
      SizedBox(
        width: 300,
        child: HoverRow(
          onTap: () {},
          builder: (_, active) => Row(
            children: [
              if (active) WaveLikeButton(liked: false, onTap: () => liked++),
            ],
          ),
        ),
      ),
    );

    await tab(tester);
    await tab(tester);
    await press(tester, LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(liked, 1);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('arrows scroll a long menu to the highlighted item', (
    tester,
  ) async {
    await pumpKit(
      tester,
      Builder(
        builder: (context) => WaveButton(
          label: 'Menu',
          onTap: () => showWaveMenu<int>(
            context,
            entries: [
              for (var i = 0; i < 40; i++)
                WaveMenuItem(value: i, label: 'Item $i'),
            ],
          ),
        ),
      ),
    );
    await tab(tester);
    await press(tester, LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final window = tester.view.physicalSize / tester.view.devicePixelRatio;

    for (final (key, label) in [
      (LogicalKeyboardKey.end, 'Item 39'),
      (LogicalKeyboardKey.arrowDown, 'Item 0'),
    ]) {
      await press(tester, key);
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.text(label));
      expect(rect.top, greaterThanOrEqualTo(0), reason: label);
      expect(rect.bottom, lessThanOrEqualTo(window.height), reason: label);
    }
  });

  testWidgets('a toast action runs once, however fast the clicks', (
    tester,
  ) async {
    var ran = 0;
    await pumpKit(
      tester,
      Builder(
        builder: (context) => WaveButton(
          label: 'Say',
          onTap: () => showToast(
            context,
            'Added',
            action: (label: 'Undo', onTap: () => ran++),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Say'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.text('Undo'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(ran, 1);
  });
}
