import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/features/shortcuts/shortcut_list.dart';
import 'package:waveform_app/features/shortcuts/shortcuts_overlay.dart';

import '../support/package_fonts.dart';

void main() {
  setUpAll(loadGeologica);

  Future<ProviderContainer> open(
    WidgetTester tester, {
    Size size = const Size(960, 640),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(shortcutsOverlayOpenProvider), isFalse);
    container.read(shortcutsOverlayOpenProvider.notifier).open();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            // Holds the focus the way the shell does.
            body: Focus(
              autofocus: true,
              child: Consumer(
                builder: (_, ref, _) => ref.watch(shortcutsOverlayOpenProvider)
                    ? const ShortcutsOverlay()
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return container;
  }

  testWidgets('lists every shortcut', (tester) async {
    await open(tester);
    expect(find.text('Keyboard shortcuts'), findsOneWidget);
    for (final group in shortcutGroups(isMac: true)) {
      expect(find.text(group.title), findsOneWidget);
      for (final row in group.rows) {
        expect(find.text(row.label), findsWidgets, reason: row.label);
      }
    }
  });

  for (final key in [LogicalKeyboardKey.escape, LogicalKeyboardKey.keyH]) {
    testWidgets('${key.keyLabel} closes it', (tester) async {
      final container = await open(tester);
      await tester.sendKeyEvent(key);
      await tester.pump();
      expect(container.read(shortcutsOverlayOpenProvider), isFalse);
      expect(find.byType(ShortcutsOverlay), findsNothing);
    });
  }

  testWidgets('holding H does not close it', (tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyH);
    final container = await open(tester);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyH);
    await tester.pump();
    expect(container.read(shortcutsOverlayOpenProvider), isTrue);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyH);
  });

  testWidgets('a click outside closes it, a click inside does not', (
    tester,
  ) async {
    final container = await open(tester);
    await tester.tap(find.text('Keyboard shortcuts'));
    await tester.pump();
    expect(container.read(shortcutsOverlayOpenProvider), isTrue);
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    expect(container.read(shortcutsOverlayOpenProvider), isFalse);
  });

  testWidgets('arrows and page keys scroll in a small window', (tester) async {
    await open(tester, size: const Size(500, 400));
    double offset() =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    final line = offset();
    expect(line, greaterThan(0));
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(offset(), greaterThan(line));
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(offset(), 0);
  });

  testWidgets('Tab stays on the overlay', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final context = FocusManager.instance.primaryFocus!.context!;
    expect(
      context.findAncestorWidgetOfExactType<ShortcutsOverlay>(),
      isNotNull,
    );
  });
}
