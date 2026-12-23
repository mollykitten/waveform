import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/api/token_verifier.dart';
import 'package:waveform_app/core/storage/token_store.dart';
import 'package:waveform_app/features/auth/login_dialog.dart';

import '../support/fake_jwt.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('wf_identity_'));
  tearDown(() => dir.deleteSync(recursive: true));

  ProviderContainer containerWith(TokenStore store) {
    final container = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(store),
        webviewSessionClearerProvider.overrideWithValue(() async {}),
        webviewApiExecutorProvider.overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  TokenStore disk() => TokenStore(directory: () async => dir);

  test('a rotation keeps the API instance and the account', () async {
    final container = containerWith(disk());
    final auth = container.read(authControllerProvider.notifier);
    await auth.signIn('old', userId: '7');
    container.listen(soundcloudApiProvider, (_, _) {});
    final api = container.read(soundcloudApiProvider);
    final refresher = container.read(sessionRefresherProvider);
    final key = container.read(authControllerProvider).accountKey;

    auth.rotateToken(
      from: 'old',
      to: 'new',
      userId: '7',
      generation: auth.generation,
    );
    await pumpEventQueue();

    expect(container.read(authControllerProvider).accountKey, key);
    expect(container.read(soundcloudApiProvider), same(api));
    expect(container.read(sessionRefresherProvider), same(refresher));

    await auth.signIn('other', userId: '8');
    await pumpEventQueue();
    expect(container.read(soundcloudApiProvider), isNot(same(api)));
  });

  test('a restart keeps the account id next to the token', () async {
    await disk().write('tok', userId: '7');
    final container = containerWith(disk());
    // The token and the id are two reads of a real disk: wait for the answer,
    // not for a number of turns.
    final restored = Completer<String?>();
    container.listen(authControllerProvider, (_, auth) {
      if (auth.isAuthenticated && !restored.isCompleted) {
        restored.complete(auth.userId);
      }
    });
    container.read(authControllerProvider);
    expect(await restored.future.timeout(const Duration(seconds: 10)), '7');
  });

  test('the id never outlives its token', () async {
    final store = disk();
    await store.write('a', userId: '7');
    await store.write('b');
    expect(await store.readUserId(), isNull);
    await store.write('c', userId: '8');
    await store.delete();
    expect(await store.readUserId(), isNull);
  });

  group('pasting a token', () {
    Future<ProviderContainer> open(
      WidgetTester tester,
      TokenCheck Function(String) answer,
    ) async {
      final container = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(_NoStore()),
          tokenVerifierProvider.overrideWithValue(_Verifier(answer)),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            // The test font is far wider than ours; keep the dialog's rows
            // from overflowing for that reason alone.
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(0.6)),
              child: child!,
            ),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => showLoginDialog(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return container;
    }

    Future<void> paste(WidgetTester tester, String value) async {
      await tester.enterText(find.byType(TextField), value);
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
    }

    testWidgets('a refused token is not stored', (tester) async {
      final container = await open(tester, (_) => const TokenRejected());
      await paste(tester, '2-nope');
      expect(container.read(authControllerProvider).isAuthenticated, isFalse);
      expect(find.textContaining("didn't accept"), findsOneWidget);
    });

    testWidgets('the OAuth prefix is stripped', (tester) async {
      final container = await open(tester, (_) => const TokenValid('7'));
      await paste(tester, 'OAuth 2-yes');
      final auth = container.read(authControllerProvider);
      expect(auth.userToken, '2-yes');
      expect(auth.userId, '7');
    });

    testWidgets('a JWT says it cannot be renewed', (tester) async {
      await open(tester, (_) => const TokenValid('7'));
      await tester.enterText(find.byType(TextField), fakeJwt());
      await tester.pump();
      expect(find.textContaining('can’t be renewed'), findsOneWidget);
    });
  });
}

class _Verifier implements TokenVerifier {
  _Verifier(this.answer);
  final TokenCheck Function(String) answer;

  @override
  Future<TokenCheck> check(String token) async => answer(token);
}

class _NoStore extends TokenStore {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String token, {String? userId}) async {}
}
