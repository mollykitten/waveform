import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/shared/ui/ui.dart';

/// Pumps [child] in the middle of a themed window.
Future<void> pumpKit(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.dark,
  bool reduced = false,
}) async {
  // Static state of the kit; a test must not inherit it from the one before.
  WaveInput.keyboard = false;
  final colors = brightness == Brightness.dark
      ? WaveColors.dark
      : WaveColors.light;
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness, extensions: [colors]),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
        child: app!,
      ),
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

/// A pointer that rests where it is put.
Future<TestGesture> mouse(WidgetTester tester) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  return gesture;
}

Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

/// Moves the keyboard focus to the next element.
Future<void> tab(WidgetTester tester) => press(tester, LogicalKeyboardKey.tab);

/// The current size factor of the first pressable inside [of].
double pressScale(WidgetTester tester, Finder of) => tester
    .widget<Transform>(
      find.descendant(of: of, matching: find.byType(Transform)).first,
    )
    .transform
    .storage[0];
