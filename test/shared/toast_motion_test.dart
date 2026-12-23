import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import 'ui/support.dart';

void main() {
  for (final reduced in [true, false]) {
    testWidgets('toast entrance and exit, reduced=$reduced', (tester) async {
      late BuildContext at;
      await pumpKit(
        tester,
        reduced: reduced,
        Builder(
          builder: (context) {
            at = context;
            return const SizedBox();
          },
        ),
      );
      showToast(at, 'saved', duration: const Duration(seconds: 1));
      final text = find.text('saved');
      double opacity() => tester
          .widget<Opacity>(
            find.ancestor(of: text, matching: find.byType(Opacity)).first,
          )
          .opacity;

      await tester.pump();
      expect(opacity(), 0);
      await tester.pump(const Duration(milliseconds: 40));
      expect(opacity(), inExclusiveRange(0, 1));
      final early = tester.getCenter(text).dy;
      await tester.pump(const Duration(milliseconds: 300));
      expect(opacity(), 1);
      final settled = tester.getCenter(text).dy;
      expect(early, reduced ? settled : greaterThan(settled));

      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(text, findsNothing);
    });
  }

  group('Tab and the action of a toast', () {
    late BuildContext at;
    Future<void> pump(WidgetTester tester, {bool button = true}) => pumpKit(
      tester,
      Builder(
        builder: (context) {
          at = context;
          return Row(
            children: [
              if (button) WaveButton(label: 'First', onTap: () {}),
              WaveButton(label: 'Second', onTap: () {}),
            ],
          );
        },
      ),
    );
    void toast(String message, String action) =>
        showToast(at, message, action: (label: action, onTap: () {}));
    bool within(WidgetTester tester, String label) => find
        .descendant(
          of: find.byWidgetPredicate(
            (w) => w is WaveButton && w.label == label,
          ),
          matching: find.byElementPredicate(
            (e) => e == FocusManager.instance.primaryFocus?.context,
          ),
        )
        .evaluate()
        .isNotEmpty;
    Future<void> end(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
    }

    testWidgets('leaves also when what had the focus is gone', (tester) async {
      await pump(tester);
      await tab(tester);
      expect(within(tester, 'First'), isTrue);
      toast('removed', 'Undo');
      await tester.pumpAndSettle();
      await tab(tester);
      final inToast = FocusManager.instance.primaryFocus;
      expect(within(tester, 'First'), isFalse);

      await pump(tester, button: false);
      await tab(tester);
      expect(FocusManager.instance.primaryFocus, isNot(inToast));
      await end(tester);
      expect(find.text('removed'), findsNothing);
    });

    testWidgets('visits two toasts one at a time', (tester) async {
      await pump(tester);
      await tab(tester);
      final before = FocusManager.instance.primaryFocus;
      toast('one', 'Undo one');
      toast('two', 'Undo two');
      await tester.pumpAndSettle();

      await tab(tester);
      final first = FocusManager.instance.primaryFocus;
      expect(first, isNot(before));
      await tab(tester);
      expect(FocusManager.instance.primaryFocus, before);
      await tab(tester);
      final second = FocusManager.instance.primaryFocus;
      expect(second, isNot(anyOf(before, first)));
      await tab(tester);
      expect(FocusManager.instance.primaryFocus, before);
      await end(tester);
    });
  });
}
