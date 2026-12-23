import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/shared/widgets/toast.dart';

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
      expect(
        tester.getRect(text).bottom,
        lessThan(600 - AppTheme.playerHeight),
      );

      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(text, findsNothing);
    });
  }
}
