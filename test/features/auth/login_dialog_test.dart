import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/features/auth/login_dialog.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import '../../support/package_fonts.dart';

void main() {
  setUpAll(loadGeologica);

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(960, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Builder(
              builder: (context) => WaveButton(
                label: 'Open',
                onTap: () => showLoginDialog(context),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
  }

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is WaveButton && w.label == label);

  testWidgets('offers the window, a pasted token and help', (tester) async {
    await open(tester);
    expect(button('Continue with SoundCloud'), findsOneWidget);
    expect(button('Open soundcloud.com'), findsOneWidget);
    expect(tester.widget<WaveButton>(button('Save')).onTap, isNull);
    await tester.tap(button('Token help'));
    await tester.pump();
    expect(find.textContaining('oauth_token'), findsOneWidget);
    await tester.tap(button('Hide help'));
    await tester.pump();
    expect(find.textContaining('oauth_token'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('says what is wrong with a value that is no token', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    await tester.tap(button('Save'));
    await tester.pump();
    expect(find.textContaining('Not a token'), findsOneWidget);
  });

  testWidgets('Esc and Cancel close it and give the focus back', (
    tester,
  ) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsNothing);
    // Enter reopens it only if the button has the focus again.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    await tester.tap(button('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsNothing);
  });
}
