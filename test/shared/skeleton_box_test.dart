import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/shared/widgets/skeleton_box.dart';

import 'ui/support.dart';

void main() {
  for (final circular in [false, true]) {
    testWidgets('keeps its geometry and rests, circular=$circular', (
      tester,
    ) async {
      await pumpKit(
        tester,
        SkeletonBox(width: 24, height: 24, circular: circular),
      );
      await tester.pump(const Duration(milliseconds: 160));
      await tester.pumpAndSettle();
      final box = find.descendant(
        of: find.byType(SkeletonBox),
        matching: find.byType(Container),
      );
      final decoration =
          tester.widget<Container>(box).decoration! as BoxDecoration;
      expect(tester.getSize(box), const Size(24, 24));
      expect(
        decoration.shape,
        circular ? BoxShape.circle : BoxShape.rectangle,
      );
      expect(tester.binding.transientCallbackCount, 0);
    });
  }
}
