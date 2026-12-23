import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/waveform_view.dart';

import '../ui/support.dart';

void main() {
  Finder wave() => find.byType(WaveformView);
  List<double> heights(WidgetTester tester) =>
      tester.state<WaveformViewState>(wave()).heights;

  Future<void> show(
    WidgetTester tester, {
    List<double> bars = const [],
    double progress = 0,
    double buffered = 0,
    ValueChanged<double>? onSeek,
    Duration? duration,
    bool mirrored = false,
    double height = 64,
    List<WaveformComment> comments = const [],
    bool reduced = false,
  }) => pumpKit(
    tester,
    reduced: reduced,
    SizedBox(
      width: 400,
      child: WaveformView(
        bars: bars,
        progress: progress,
        buffered: buffered,
        onSeek: onSeek,
        duration: duration,
        mirrored: mirrored,
        height: height,
        comments: comments,
      ),
    ),
  );

  final full = List.filled(40, 1.0);

  testWidgets('bars grow once, from left to right, when the shape arrives', (
    tester,
  ) async {
    await show(tester);
    expect(heights(tester), everyElement(0));

    await show(tester, bars: full);
    await tester.pump(const Duration(milliseconds: 90));
    expect(heights(tester).first, greaterThan(heights(tester).last));
    expect(heights(tester).first, inExclusiveRange(0, 1));

    await tester.pump(const Duration(milliseconds: 220));
    expect(heights(tester), everyElement(1));
    expect(tester.binding.transientCallbackCount, 0);

    await show(tester, bars: List.of(full), progress: 0.5);
    await tester.pump();
    expect(heights(tester), everyElement(1));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('a shape that is there from the start does not grow', (
    tester,
  ) async {
    await show(tester, bars: full);
    expect(heights(tester), everyElement(1));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('another shape goes on from where the bars are', (tester) async {
    await show(tester);
    await show(tester, bars: full);
    await tester.pump(const Duration(milliseconds: 120));
    final before = heights(tester);
    await show(tester, bars: List.filled(40, 0.5));
    final after = heights(tester);
    for (var i = 0; i < before.length; i++) {
      expect(after[i], closeTo(before[i], 0.001));
    }
    await tester.pumpAndSettle();
    expect(heights(tester), everyElement(0.5));
  });

  testWidgets('reduced motion shows the shape at once', (tester) async {
    await show(tester, reduced: true);
    await show(tester, bars: full, reduced: true);
    expect(heights(tester), everyElement(1));
  });

  testWidgets('played, loaded and the rest have their own colours', (
    tester,
  ) async {
    await show(tester, bars: [1, 1, 1], progress: 0.33, buffered: 0.66);
    expect(
      wave(),
      paints
        ..rect(color: WaveColors.dark.accent)
        ..rect(color: WaveColors.dark.wave)
        ..rect(color: WaveColors.dark.waveLow),
    );
  });

  testWidgets('the time under the pointer', (tester) async {
    final seeks = <double>[];
    await show(
      tester,
      bars: full,
      onSeek: seeks.add,
      duration: const Duration(minutes: 4),
    );
    double opacity() => tester
        .widget<AnimatedOpacity>(find.byKey(const ValueKey('waveform-time')))
        .opacity;
    expect(opacity(), 0);

    final pointer = await mouse(tester);
    final box = tester.getRect(wave());
    await pointer.moveTo(box.centerLeft + const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(find.text('1:00'), findsOneWidget);
    expect(opacity(), 1);
    expect(tester.getCenter(find.text('1:00')).dx, closeTo(box.left + 100, 1));

    await pointer.moveTo(box.centerLeft + const Offset(2, 0));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('0:01')).left,
      greaterThanOrEqualTo(box.left),
    );

    await pointer.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(opacity(), 0);
    expect(seeks, isEmpty);
  });

  testWidgets('arrows and a screen reader move by five seconds', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final seeks = <double>[];
    await show(
      tester,
      bars: full,
      progress: 0.5,
      onSeek: seeks.add,
      duration: const Duration(seconds: 100),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Position')),
      isSemantics(
        isSlider: true,
        value: '0:50 of 1:40',
        increasedValue: '0:55 of 1:40',
        decreasedValue: '0:45 of 1:40',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    await tab(tester);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(seeks, [closeTo(0.55, 0.001), closeTo(0.45, 0.001)]);
    semantics.dispose();
  });

  testWidgets('without a duration the caller keeps the keyboard', (
    tester,
  ) async {
    await show(tester, bars: full, onSeek: (_) {});
    await tab(tester);
    expect(
      tester.widget<WaveFocusRing>(find.byType(WaveFocusRing)).visible,
      isFalse,
    );
  });

  testWidgets('a picture of a waveform is silent and takes no focus', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await show(tester, bars: full, duration: const Duration(minutes: 1));
    expect(find.bySemanticsLabel('Position'), findsNothing);
    await tab(tester);
    expect(
      find.descendant(of: wave(), matching: find.byType(WaveFocusRing)),
      findsNothing,
    );
    semantics.dispose();
  });

  testWidgets('the large waveform has a reflection and commenters on it', (
    tester,
  ) async {
    final opened = <String>[];
    final seeks = <double>[];
    WaveformComment by(String name, double at) => WaveformComment(
      fraction: at,
      name: name,
      onTap: () => opened.add(name),
    );
    await show(
      tester,
      bars: full,
      onSeek: seeks.add,
      mirrored: true,
      height: 136,
      duration: const Duration(minutes: 4),
      comments: [by('Marta', 0), by('Jon', 0.5), by('Late', 0.505)],
    );
    final box = tester.getRect(wave());
    final avatars = find.byType(WaveAvatar);
    // The third would cover the second one.
    expect(avatars, findsNWidgets(2));
    expect(tester.getRect(avatars.first).left, box.left);
    expect(tester.getCenter(avatars.last).dx, closeTo(box.center.dx, 0.5));
    expect(tester.getRect(avatars.last).bottom, lessThanOrEqualTo(box.bottom));

    await tester.tap(avatars.last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(opened, ['Jon']);
    expect(seeks, isEmpty);
  });

  testWidgets('the large waveform is as dense and bright as designed', (
    tester,
  ) async {
    await show(
      tester,
      bars: List.filled(1800, 1),
      progress: 0.5,
      mirrored: true,
      height: 100,
    );
    // Narrow bars, a line at 68 % and a paler reflection under it.
    final paint = find.descendant(
      of: wave(),
      matching: find.byType(CustomPaint),
    );
    final accent = WaveColors.dark.accent;
    final drawn = <(Rect, Color)>[];
    expect(
      paint,
      paints..everything((method, arguments) {
        if (method == #drawRect) {
          drawn.add((arguments[0] as Rect, (arguments[1] as Paint).color));
        }
        return true;
      }),
    );
    final [(bar, played), (reflection, pale), ...] = drawn;
    expect(bar, rectMoreOrLessEquals(const Rect.fromLTRB(0, 0, 2.24, 68)));
    expect(reflection.top, 71);
    expect(reflection.height, closeTo(68 * 0.42, 0.01));
    expect(played, isSameColorAs(accent));
    expect(pale, isSameColorAs(accent.withValues(alpha: 0.5)));
    expect(drawn[drawn.length - 2].$2, isSameColorAs(WaveColors.dark.textMid));
  });

  testWidgets('a commenter tells what was said and seeks there', (
    tester,
  ) async {
    final seeks = <double>[];
    await show(
      tester,
      bars: full,
      onSeek: seeks.add,
      mirrored: true,
      height: 136,
      duration: const Duration(minutes: 4),
      comments: [
        WaveformComment(fraction: 0.5, name: 'Jon', text: 'that drop ' * 60),
      ],
    );
    final pointer = await mouse(tester);
    await pointer.moveTo(tester.getCenter(find.byType(WaveAvatar)));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 300));
    final said = find.textContaining('that drop');
    expect(said, findsOneWidget);
    expect(find.textContaining('Jon, 2:00'), findsOneWidget);
    expect(tester.getSize(said).width, lessThanOrEqualTo(280));
    expect(tester.getSize(said).height, lessThan(100));

    await tester.tap(find.byType(WaveAvatar));
    await tester.pumpAndSettle();
    expect(seeks, [0.5]);
  });

  testWidgets('nothing of the pointer stays when the track stops playing', (
    tester,
  ) async {
    double? drawn() => tester.state<WaveformViewState>(wave()).pointer;
    await show(tester, bars: full, onSeek: (_) {});
    final pointer = await mouse(tester);
    await pointer.moveTo(tester.getCenter(wave()));
    await tester.pump();
    expect(drawn(), closeTo(0.5, 0.01));

    await show(tester, bars: full);
    expect(drawn(), isNull);
  });
}
