import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/api/token_verifier.dart';
import 'package:waveform_app/core/api/webview_login.dart';
import 'package:waveform_app/core/storage/token_store.dart';
import 'package:waveform_app/features/auth/login_dialog.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import '../../support/package_fonts.dart';

void main() {
  setUpAll(loadGeologica);

  Future<void> open(
    WidgetTester tester, {
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = const Size(960, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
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

  group('the sign-in window', () {
    late Completer<bool> available;
    late Completer<SignedIn?> window;
    late int opened;

    // The completers live in the fake time of the test, so not in setUp.

    Future<ProviderContainer> start(
      WidgetTester tester, {
      bool slow = false,
    }) async {
      available = Completer();
      if (!slow) available.complete(true);
      window = Completer();
      opened = 0;
      await open(
        tester,
        overrides: [
          tokenStoreProvider.overrideWithValue(_NoStore()),
          webviewAvailableProvider.overrideWithValue(() => available.future),
          webviewSignInProvider.overrideWithValue(({
            required Future<TokenCheck> Function(String token) check,
            void Function(int cookies, int candidates)? onCounts,
          }) {
            opened++;
            return window.future;
          }),
        ],
      );
      final container = ProviderScope.containerOf(
        tester.element(button('Continue with SoundCloud')),
      );
      await tester.tap(button('Continue with SoundCloud'));
      await tester.pump();
      return container;
    }

    Future<void> cancel(WidgetTester tester) async {
      await tester.tap(button('Cancel'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Sign in'), findsNothing);
    }

    const found = (token: '2-abc-123-xyz', userId: '7');

    testWidgets('signs in and closes the dialog', (tester) async {
      final container = await start(tester);
      window.complete(found);
      await tester.pumpAndSettle();
      expect(container.read(authControllerProvider).userId, '7');
      expect(find.text('Sign in'), findsNothing);
      expect(button('Open'), findsOneWidget);
    });

    testWidgets('signs in after the dialog was cancelled', (tester) async {
      final container = await start(tester);
      await cancel(tester);
      window.complete(found);
      await tester.pumpAndSettle();
      final auth = container.read(authControllerProvider);
      expect(auth.userToken, '2-abc-123-xyz');
      expect(auth.userId, '7');
      expect(button('Open'), findsOneWidget);
    });

    testWidgets('a dialog on its way out takes no page with it', (
      tester,
    ) async {
      final container = await start(tester);
      await tester.tap(button('Cancel'));
      await tester.pump();
      window.complete(found);
      await tester.pumpAndSettle();
      expect(container.read(authControllerProvider).userId, '7');
      expect(button('Open'), findsOneWidget);
    });

    testWidgets('a failure after Cancel stays silent', (tester) async {
      final container = await start(tester);
      await cancel(tester);
      window.completeError(StateError('window lost'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('failed'), findsNothing);
      expect(container.read(authControllerProvider).userToken, isNull);
    });

    testWidgets('closed without signing in after Cancel: nothing happens', (
      tester,
    ) async {
      final container = await start(tester);
      await cancel(tester);
      window.complete(null);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(container.read(authControllerProvider).userToken, isNull);
    });

    testWidgets('does not open once the dialog was cancelled', (tester) async {
      await start(tester, slow: true);
      await cancel(tester);
      available.complete(true);
      await tester.pumpAndSettle();
      expect(opened, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no window here and the dialog is gone: no error', (
      tester,
    ) async {
      await start(tester, slow: true);
      await cancel(tester);
      available.complete(false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

class _NoStore extends TokenStore {
  @override
  Future<String?> read() async => null;

  @override
  Future<String?> readUserId() async => null;

  @override
  Future<void> write(String token, {String? userId}) async {}
}
