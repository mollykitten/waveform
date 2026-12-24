import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/features/lyrics/lyrics_clock.dart';

void main() {
  const ms = Duration(milliseconds: 1);

  Future<LyricsClock> start(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    final clock = LyricsClock(tester, position: ms * 1000);
    clock.report(ms * 1000, playing: true);
    await tester.pump();
    return clock;
  }

  testWidgets('runs on between two reports', (tester) async {
    final clock = await start(tester);
    await tester.pump(ms * 100);
    expect(clock.value, ms * 1100);
    clock.dispose();
  });

  testWidgets('works off a small lead without stepping back', (tester) async {
    final clock = await start(tester);
    await tester.pump(ms * 200);
    clock.report(ms * 1150, playing: true);
    var last = clock.value;
    for (var i = 0; i < 30; i++) {
      await tester.pump(ms * 16);
      expect(clock.value, greaterThanOrEqualTo(last));
      last = clock.value;
    }
    expect((clock.value - ms * (1150 + 480)).abs(), lessThan(ms * 15));
    clock.dispose();
  });

  testWidgets('jumps on a seek and stands still when paused', (tester) async {
    final clock = await start(tester);
    clock.report(ms * 60000, playing: true);
    expect(clock.value, ms * 60000);
    clock.report(ms * 60050, playing: false);
    await tester.pump(ms * 500);
    expect(clock.value, ms * 60050);
    clock.dispose();
  });

  testWidgets('waits for a source that has gone silent', (tester) async {
    final clock = await start(tester);
    for (var i = 0; i < 300; i++) {
      await tester.pump(ms * 16);
    }
    expect(clock.value, lessThanOrEqualTo(ms * 2000));
    clock.dispose();
  });
}
