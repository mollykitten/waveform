import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/shared/ui/sliding_row.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import 'support.dart';

/// Holds the value of a controlled element.
class _Hold<T> extends StatefulWidget {
  const _Hold(this.initial, this.builder);

  final T initial;
  final Widget Function(T value, ValueChanged<T> set) builder;

  @override
  State<_Hold<T>> createState() => _HoldState<T>();
}

class _HoldState<T> extends State<_Hold<T>> {
  late T _value = widget.initial;

  @override
  Widget build(BuildContext context) =>
      widget.builder(_value, (v) => setState(() => _value = v));
}

class _Count extends Intent {
  const _Count();
}

/// The window's own shortcuts, as `AppShell` has them: a kit element that
/// handles a key must not let it through.
Widget _underShortcuts(List<int> leaked, Widget child) => Shortcuts(
  shortcuts: const {
    SingleActivator(LogicalKeyboardKey.space): _Count(),
    SingleActivator(LogicalKeyboardKey.arrowLeft): _Count(),
    SingleActivator(LogicalKeyboardKey.arrowRight): _Count(),
    SingleActivator(LogicalKeyboardKey.arrowUp): _Count(),
    SingleActivator(LogicalKeyboardKey.arrowDown): _Count(),
  },
  child: Actions(
    actions: {_Count: CallbackAction<_Count>(onInvoke: (_) => leaked.add(1))},
    child: child,
  ),
);

RenderSlidingRow _row(WidgetTester tester) =>
    tester.renderObject<RenderSlidingRow>(find.byType(SlidingRow));

const _tabs = ['Likes', 'Playlists', 'Albums'];

Widget _tabsUnderTest() => _Hold<int>(
  0,
  (current, set) => SizedBox(
    width: 500,
    child: WaveTabs(tabs: _tabs, current: current, onSelect: set),
  ),
);

void main() {
  group('WaveTabs', () {
    testWidgets('the underline travels and turns round midway', (tester) async {
      await pumpKit(tester, _tabsUnderTest());
      final start = _row(tester).indicatorRect.left;

      await tester.tap(find.bySemanticsLabel('Albums').hitTestable().first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final midway = _row(tester).indicatorRect.left;
      expect(midway, greaterThan(start));

      await tester.tap(find.bySemanticsLabel('Likes').hitTestable().first);
      await tester.pump();

      expect(_row(tester).indicatorRect.left, closeTo(midway, 1));
      await tester.pumpAndSettle();
      expect(_row(tester).indicatorRect.left, closeTo(start, 0.01));
    });

    testWidgets('arrows move between tabs at once and keep the key', (
      tester,
    ) async {
      final leaked = <int>[];
      await pumpKit(tester, _underShortcuts(leaked, _tabsUnderTest()));
      final start = _row(tester).indicatorRect.left;

      await tab(tester);
      await press(tester, LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(_row(tester).indicatorRect.left, greaterThan(start));
      expect(tester.hasRunningAnimations, isFalse);
      await press(tester, LogicalKeyboardKey.end);
      await press(tester, LogicalKeyboardKey.space);
      expect(
        tester.widget<WaveTabs>(find.byType(WaveTabs)).current,
        _tabs.length - 1,
      );
      expect(leaked, isEmpty);
    });

    testWidgets('the underline jumps when motion is reduced', (tester) async {
      await pumpKit(tester, _tabsUnderTest(), reduced: true);
      final start = _row(tester).indicatorRect.left;

      await tester.tap(find.bySemanticsLabel('Albums').hitTestable().first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));

      expect(_row(tester).indicatorRect.left, greaterThan(start + 100));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('WaveChoice: tap and arrows choose, keys stay inside', (
    tester,
  ) async {
    final leaked = <int>[];
    var chosen = 0;
    await pumpKit(
      tester,
      _underShortcuts(
        leaked,
        _Hold<int>(0, (value, set) {
          chosen = value;
          return WaveChoice(
            options: const ['Tiles', 'List'],
            selected: value,
            onSelect: set,
          );
        }),
      ),
    );

    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    expect(chosen, 1);
    await tab(tester);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();

    expect(chosen, 0);
    expect(leaked, isEmpty);
  });

  group('WaveSwitch', () {
    final knob = find.byKey(const ValueKey('wave-switch-knob'));

    Widget underTest() => _Hold<bool>(
      false,
      (value, set) =>
          WaveSwitch(label: 'Crossfade', value: value, onChanged: set),
    );

    testWidgets('the knob slides and turns round from where it is', (
      tester,
    ) async {
      await pumpKit(tester, underTest());
      final off = tester.getCenter(knob).dx;

      await tester.tap(find.byType(WaveSwitch));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final midway = tester.getCenter(knob).dx;
      expect(midway, inExclusiveRange(off, off + 18));
      await tester.tap(find.byType(WaveSwitch));
      await tester.pump();

      expect(tester.getCenter(knob).dx, closeTo(midway, 1));
      await tester.pumpAndSettle();
      expect(tester.getCenter(knob).dx, closeTo(off, 0.01));
    });

    testWidgets('says whether it is on, and Space flips it', (tester) async {
      final handle = tester.ensureSemantics();
      final leaked = <int>[];
      await pumpKit(tester, _underShortcuts(leaked, underTest()));

      await tab(tester);
      await press(tester, LogicalKeyboardKey.space);
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(find.bySemanticsLabel('Crossfade')),
        isSemantics(hasToggledState: true, isToggled: true),
      );
      expect(leaked, isEmpty);
      handle.dispose();
    });
  });

  group('WaveSlider', () {
    late double value;
    late List<double> ended;

    Widget underTest() {
      ended = [];
      return _Hold<double>(0.5, (v, set) {
        value = v;
        return SizedBox(
          width: 214,
          child: WaveSlider(
            label: 'Volume',
            value: v,
            onChanged: set,
            onChangeEnd: ended.add,
          ),
        );
      });
    }

    testWidgets('follows the pointer one to one and reports the end', (
      tester,
    ) async {
      await pumpKit(tester, underTest());
      final left = tester.getTopLeft(find.byType(WaveSlider));
      final gesture = await tester.startGesture(left + const Offset(7, 14));
      await gesture.moveTo(left + const Offset(57, 14));
      await gesture.moveTo(left + const Offset(157, 14));
      await tester.pump();

      expect(value, closeTo(0.75, 0.001));
      expect(ended, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(ended.single, closeTo(0.75, 0.001));
    });

    testWidgets('arrows, Home, End and the wheel move it', (tester) async {
      final leaked = <int>[];
      await pumpKit(tester, _underShortcuts(leaked, underTest()));

      await tab(tester);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(value, closeTo(0.55, 0.001));
      await press(tester, LogicalKeyboardKey.home);
      expect(value, 0);
      await press(tester, LogicalKeyboardKey.end);
      expect(value, 1);
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(find.byType(WaveSlider)),
          scrollDelta: const Offset(0, 20),
        ),
      );
      await tester.pump();

      expect(value, closeTo(0.95, 0.001));
      expect(leaked, isEmpty);
      await tester.pumpAndSettle();
    });

    testWidgets('reads its value as percent', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpKit(tester, underTest());

      expect(
        tester.getSemantics(find.bySemanticsLabel('Volume')),
        isSemantics(isSlider: true, value: '50%', increasedValue: '55%'),
      );
      handle.dispose();
    });
  });

  group('WaveLikeButton', () {
    double heart(WidgetTester tester) => tester
        .widget<ScaleTransition>(
          find
              .descendant(
                of: find.byType(WaveLikeButton),
                matching: find.byType(ScaleTransition),
              )
              .first,
        )
        .scale
        .value;

    Widget underTest() => _Hold<bool>(
      false,
      (liked, set) => WaveLikeButton(liked: liked, onTap: () => set(!liked)),
    );

    testWidgets('pops once when liked', (tester) async {
      await pumpKit(tester, underTest());

      await tester.tap(find.byType(WaveLikeButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      expect(heart(tester), greaterThan(1.1));
      await tester.pumpAndSettle();

      expect(heart(tester), closeTo(1, 0.001));
    });

    testWidgets('unliking midway settles from the current size', (
      tester,
    ) async {
      await pumpKit(tester, underTest());
      await tester.tap(find.byType(WaveLikeButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final midway = heart(tester);

      await tester.tap(find.byType(WaveLikeButton));
      await tester.pump();

      expect(heart(tester), closeTo(midway, 0.02));
      await tester.pumpAndSettle();
      expect(heart(tester), closeTo(1, 0.001));
    });

    testWidgets('keeps still from the keyboard and when reduced', (
      tester,
    ) async {
      for (final reduced in [false, true]) {
        await pumpKit(
          tester,
          KeyedSubtree(key: ValueKey(reduced), child: underTest()),
          reduced: reduced,
        );
        if (reduced) {
          await tester.tap(find.byType(WaveLikeButton));
        } else {
          await tab(tester);
          await press(tester, LogicalKeyboardKey.enter);
        }
        await tester.pump(const Duration(milliseconds: 60));
        expect(heart(tester), 1, reason: 'reduced: $reduced');
        await tester.pumpAndSettle();
      }
    });
  });

  testWidgets('WaveField: hint, typing, submit and clear', (tester) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    final changes = <String>[];
    String? submitted;
    await pumpKit(
      tester,
      SizedBox(
        width: 260,
        child: WaveField(
          controller: text,
          hint: 'Filter likes',
          onChanged: changes.add,
          onSubmitted: (v) => submitted = v,
        ),
      ),
    );
    expect(find.text('Filter likes'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'дом');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(submitted, 'дом');
    await tester.tap(find.byType(WaveIconButton));
    await tester.pumpAndSettle();

    expect(text.text, isEmpty);
    expect(changes, ['дом', '']);
  });

  testWidgets('WavePlayButton and WaveChip: tap, loading and selected', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpKit(
      tester,
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          WavePlayButton(playing: true, onTap: () => taps++),
          WaveChip(label: 'Recent', selected: true, onTap: () => taps++),
        ],
      ),
    );

    await tester.tap(find.bySemanticsLabel('Pause'));
    await tester.tap(find.bySemanticsLabel('Recent'));
    await tester.pumpAndSettle();

    expect(taps, 2);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Recent')),
      isSemantics(isSelected: true),
    );
    handle.dispose();
  });
}
