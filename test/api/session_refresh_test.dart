import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/core/api/client_id_resolver.dart';
import 'package:waveform_app/core/api/http_soundcloud_api.dart';
import 'package:waveform_app/core/api/oauth_token.dart';
import 'package:waveform_app/core/api/session_refresher.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/api/token_verifier.dart';
import 'package:waveform_app/core/api/webview_executor.dart';
import 'package:waveform_app/core/storage/token_store.dart';

import '../support/fake_js_runner.dart';
import '../support/fake_jwt.dart';

void main() {
  late Directory dir;
  late ProviderContainer container;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('wf_session_');
    container = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(
          TokenStore(directory: () async => dir),
        ),
        webviewSessionClearerProvider.overrideWithValue(() async {}),
      ],
    );
  });
  tearDown(() async {
    container.dispose();
    dir.deleteSync(recursive: true);
  });

  AuthController auth() => container.read(authControllerProvider.notifier);
  SoundcloudAuth state() => container.read(authControllerProvider);
  TokenStore store() => TokenStore(directory: () async => dir);

  /// Server side: which tokens `/me` accepts, and as whom.
  final users = <String, String>{};
  var online = true;
  setUp(() {
    users.clear();
    online = true;
  });
  Future<TokenCheck> check(String token) async {
    if (!online) return const TokenUnreachable();
    final id = users[token];
    return id == null ? const TokenRejected() : TokenValid(id);
  }

  var exchanges = 0;
  setUp(() => exchanges = 0);

  SessionRefresher refresher(
    Future<TokenExchange> Function(String) exchange, {
    DateTime Function()? now,
    Talker? log,
  }) => SessionRefresher(
    currentToken: () => state().userToken,
    isExpired: () => state().sessionExpired,
    check: check,
    exchange: (current) {
      exchanges++;
      return exchange(current);
    },
    beginRotation: () {
      final generation = auth().generation;
      final from = state().userToken!;
      return (token, userId) => auth().rotateToken(
        from: from,
        to: token,
        userId: userId,
        generation: generation,
      );
    },
    markExpired: auth().markExpired,
    log: log ?? Talker(),
    now: now ?? DateTime.now,
  );

  TokenExchange renewed(String userId) {
    users['new'] = userId;
    return ExchangedToken('new', userId);
  }

  group('recover', () {
    test('rotates once for parallel 401s and keeps the account', () async {
      await auth().signIn('old', userId: '7');
      final key = state().accountKey;
      final gate = Completer<TokenExchange>();
      final r = refresher((_) => gate.future);

      final first = r.recover('old');
      final second = r.recover('old');
      gate.complete(renewed('7'));

      expect(await first, Recovery.rotated);
      expect(await second, Recovery.rotated);
      expect(exchanges, 1);
      expect(state().userToken, 'new');
      expect(state().accountKey, key);
      await pumpEventQueue();
      expect(await store().read(), 'new');
      expect(await store().readUserId(), '7');
    });

    test('a late 401 for the previous token needs no exchange', () async {
      await auth().signIn('new', userId: '7');
      final r = refresher((_) async => renewed('7'));
      expect(await r.recover('old'), Recovery.rotated);
      expect(exchanges, 0);
    });

    test('a token /me still accepts is left alone', () async {
      await auth().signIn('old', userId: '7');
      users['old'] = '7';
      final r = refresher((_) async => renewed('7'));
      expect(await r.recover('old'), Recovery.stillValid);
      expect(exchanges, 0);
    });

    test('a refused exchange marks the session expired, once', () async {
      await auth().signIn('old', userId: '7');
      final r = refresher((_) async => const ExchangeRejected());

      expect(await r.recover('old'), Recovery.expired);
      expect(await r.recover('old'), Recovery.expired);

      expect(exchanges, 1);
      expect(state().sessionExpired, isTrue);
      expect(state().isAuthenticated, isTrue);
    });

    test('a network failure changes nothing and is not hammered', () async {
      await auth().signIn('old', userId: '7');
      final r = refresher((_) async => const ExchangeUnavailable());

      expect(await r.recover('old'), Recovery.unavailable);
      expect(await r.recover('old'), Recovery.unavailable);

      expect(exchanges, 1);
      expect(state().sessionExpired, isFalse);
      expect(state().userToken, 'old');
    });

    test('offline: nothing is exchanged or expired', () async {
      await auth().signIn('old', userId: '7');
      online = false;
      final r = refresher((_) async => const ExchangeRejected());
      expect(await r.recover('old'), Recovery.unavailable);
      expect(state().sessionExpired, isFalse);
    });

    test('a signOut during the exchange wins', () async {
      await auth().signIn('old', userId: '7');
      final gate = Completer<TokenExchange>();
      final r = refresher((_) => gate.future);

      final pending = r.recover('old');
      await pumpEventQueue();
      final out = auth().signOut();
      gate.complete(renewed('7'));
      await pending;
      await out;
      await pumpEventQueue();

      expect(state().isAuthenticated, isFalse);
      expect(await store().read(), isNull);
    });

    test('sign-out clears the webview only after the exchange', () async {
      var cleared = false;
      container.dispose();
      container = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(
            TokenStore(directory: () async => dir),
          ),
          webviewSessionClearerProvider.overrideWithValue(() async {
            cleared = true;
          }),
        ],
      );
      await auth().signIn('old', userId: '7');
      final gate = Completer<void>();
      unawaited(container.read(pendingExchangesProvider).track(gate.future));

      final out = auth().signOut();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(cleared, isFalse);
      gate.complete();
      await out;
      expect(cleared, isTrue);
    });

    test('a signIn during the exchange wins', () async {
      await auth().signIn('old', userId: '7');
      final gate = Completer<TokenExchange>();
      final r = refresher((_) => gate.future);

      final pending = r.recover('old');
      await pumpEventQueue();
      await auth().signIn('other', userId: '8');
      gate.complete(renewed('7'));

      expect(await pending, Recovery.unavailable);
      expect(state().userToken, 'other');
      expect(await store().read(), 'other');
    });

    test('a token of another account is never applied', () async {
      await auth().signIn('old', userId: '7');
      final applied = auth().rotateToken(
        from: 'old',
        to: 'theirs',
        userId: '8',
        generation: auth().generation,
      );
      expect(applied, isFalse);
      expect(state().userToken, 'old');
    });

    test('an unknown account id makes the rotation a new sign-in', () async {
      await auth().signIn('old');
      final key = state().accountKey;
      final r = refresher((_) async => renewed('7'));
      expect(await r.recover('old'), Recovery.rotated);
      expect(state().userId, '7');
      expect(state().accountKey, isNot(key));
    });
  });

  group('ahead of exp', () {
    // TokenStore chains writes on a static future; one created inside
    // fakeAsync would never complete for later tests.
    setUp(() {
      container.dispose();
      container = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(_MemoryStore()),
          webviewSessionClearerProvider.overrideWithValue(() async {}),
        ],
      );
    });

    test('renews before expiry and plans the next one', () {
      fakeAsync((clock) {
        final start = DateTime.utc(2030);
        DateTime now() => start.add(clock.elapsed);
        final first = fakeJwt(exp: start.add(const Duration(minutes: 10)));
        final second = fakeJwt(
          exp: start.add(const Duration(minutes: 20)),
          tag: 'b',
        );
        unawaited(auth().signIn(first, userId: '7'));
        users[second] = '7';
        final r = refresher((_) async => ExchangedToken(second, '7'), now: now)
          ..arm();

        clock.elapse(const Duration(minutes: 7));
        expect(exchanges, 0);
        clock.elapse(const Duration(minutes: 2));
        expect(exchanges, 1);
        expect(state().userToken, second);
        clock.elapse(const Duration(minutes: 8));
        expect(exchanges, 1);
        clock.elapse(const Duration(minutes: 2));
        expect(exchanges, 2);
        r.dispose();
      });
    });

    test('a computer that slept renews soon after waking', () {
      fakeAsync((clock) {
        final start = DateTime.utc(2030);
        var slept = Duration.zero;
        DateTime now() => start.add(clock.elapsed + slept);
        unawaited(
          auth().signIn(
            fakeJwt(exp: start.add(const Duration(hours: 1))),
            userId: '7',
          ),
        );
        final r = refresher((_) async => const ExchangeUnavailable(), now: now)
          ..arm();

        clock.elapse(const Duration(minutes: 1));
        expect(exchanges, 0);
        // The timer saw none of this time.
        slept = const Duration(hours: 2);
        clock.elapse(SessionRefresher.tick);
        expect(exchanges, 1);
        r.dispose();
      });
    });

    test('a failed exchange is retried before the token runs out', () {
      fakeAsync((clock) {
        final start = DateTime.utc(2030);
        final token = fakeJwt(exp: start.add(const Duration(minutes: 10)));
        unawaited(auth().signIn(token, userId: '7'));
        users[token] = '7';
        final r = refresher(
          (_) async => const ExchangeUnavailable(),
          now: () => start.add(clock.elapsed),
        )..arm();

        clock.elapse(const Duration(minutes: 8));
        expect(exchanges, 1);
        clock.elapse(SessionRefresher.cooldown);
        expect(exchanges, 2);
        r.dispose();
      });
    });

    test('logs say what happened and never the token', () {
      fakeAsync((clock) {
        final start = DateTime.utc(2030);
        final old = fakeJwt(exp: start, tag: 'secret-old');
        final log = Talker();
        unawaited(auth().signIn(old, userId: '7'));
        final r = refresher(
          (_) async => const ExchangeRejected(),
          now: () => start.add(clock.elapsed),
          log: log,
        )..arm();
        clock.elapse(Duration.zero);

        final text = log.history.map((e) => e.message).join('\n');
        expect(text, contains('reason: expired token, JWT, expires in 0s'));
        expect(text, contains('renewal finished: expired'));
        expect(text, isNot(contains(old.split('.')[1])));
        r.dispose();
      });
    });

    test('an already expired token renews at once', () {
      fakeAsync((clock) {
        final start = DateTime.utc(2030);
        final dead = fakeJwt(exp: start.subtract(const Duration(hours: 1)));
        unawaited(auth().signIn(dead, userId: '7'));
        final r = refresher(
          (_) async => const ExchangeRejected(),
          now: () => start.add(clock.elapsed),
        )..arm();

        clock.elapse(Duration.zero);
        expect(state().sessionExpired, isTrue);
        clock.elapse(const Duration(hours: 1));
        expect(exchanges, 1);
        r.dispose();
      });
    });

    test('an unrenewable token stays until the server refuses it', () {
      fakeAsync((clock) {
        final start = DateTime.utc(2030);
        final token = fakeJwt(exp: start.add(const Duration(minutes: 10)));
        unawaited(auth().signIn(token, userId: '7'));
        users[token] = '7';
        final r = refresher(
          (_) async => const ExchangeRejected(),
          now: () => start.add(clock.elapsed),
        )..arm();

        clock.elapse(const Duration(minutes: 9));
        expect(state().sessionExpired, isFalse);
        users.clear();
        clock.elapse(const Duration(minutes: 2));
        expect(state().sessionExpired, isTrue);
        r.dispose();
      });
    });

    test('a legacy token is never touched', () {
      fakeAsync((clock) {
        unawaited(auth().signIn('2-legacy', userId: '7'));
        final r = refresher((_) async => const ExchangeRejected())..arm();
        clock.elapse(const Duration(days: 30));
        expect(exchanges, 0);
        r.dispose();
      });
    });
  });

  group('executor exchange', () {
    WebviewApiExecutor executor(FakeJsRunner runner) => WebviewApiExecutor(
      createRunner: () async => runner,
      tokenGetter: () async => 'old',
      clientIdGetter: () async => 'cid',
      log: Talker(),
      pollInterval: Duration.zero,
      maxPolls: 4,
      warmAttempts: 3,
      warmSettle: Duration.zero,
      warmRetryDelay: Duration.zero,
    );

    Future<TokenExchange> run(FakeJsRunner runner, {String? userId = '7'}) =>
        executor(
          runner,
        ).exchangeToken(current: 'old', expectedUserId: userId, check: check);

    test('posts refresh-token and reads the new cookie', () async {
      users['new'] = '7';
      // warm-up probe answers 401: the dead token must not stop the warm-up.
      final runner = FakeJsRunner([401, 200])..tokens = ['old'];
      runner.onRefresh = () => runner.tokens = ['old', 'new'];

      final result = await run(runner);

      expect(result, isA<ExchangedToken>());
      expect((result as ExchangedToken).token, 'new');
      expect(runner.injected.last, contains('/n/api/refresh-token'));
      expect(runner.injected.last, contains('"POST"'));
    });

    test('takes a cookie the page already renewed without a POST', () async {
      users['new'] = '7';
      final runner = FakeJsRunner([401])..tokens = ['new'];
      expect(await run(runner), isA<ExchangedToken>());
      expect(runner.injected, hasLength(1));
    });

    test('a 403 reloads the page and asks once more', () async {
      users['new'] = '7';
      final runner = FakeJsRunner([401, 403, 401, 200]);
      var posts = 0;
      runner.onRefresh = () {
        if (++posts == 2) runner.tokens = ['new'];
      };

      expect(await run(runner), isA<ExchangedToken>());
      expect(runner.launchCount, 2);
    });

    test('a webview that fails is replaced on the next call', () async {
      users['new'] = '7';
      final broken = _BrokenRunner();
      final fine = FakeJsRunner([401])..tokens = ['new'];
      final runners = [broken, fine];
      final ex = WebviewApiExecutor(
        createRunner: () async => runners.removeAt(0),
        tokenGetter: () async => 'old',
        clientIdGetter: () async => 'cid',
        log: Talker(),
        pollInterval: Duration.zero,
        warmAttempts: 1,
        warmSettle: Duration.zero,
        warmRetryDelay: Duration.zero,
      );
      Future<TokenExchange> exchange() =>
          ex.exchangeToken(current: 'old', expectedUserId: '7', check: check);

      expect(await exchange(), isA<ExchangeUnavailable>());
      expect(await exchange(), isA<ExchangedToken>());
      expect(broken.closeCount, 1);
    });

    test('401 from refresh-token is a refusal', () async {
      final runner = FakeJsRunner([401, 401]);
      expect(await run(runner), isA<ExchangeRejected>());
    });

    test('no answer from refresh-token is only unavailable', () async {
      for (final status in [0, 429, 502]) {
        final runner = FakeJsRunner([401, status, 401, status]);
        expect(
          await run(runner),
          isA<ExchangeUnavailable>(),
          reason: '$status',
        );
      }
    });

    test('403 before and after a reload is reported as forbidden', () async {
      final runner = FakeJsRunner([401, 403, 401, 403])..tokens = ['old'];
      expect(await run(runner), isA<ExchangeForbidden>());
      expect(runner.launchCount, 2);
    });

    test('a single 403 is only unavailable', () async {
      final runner = FakeJsRunner([401, 0, 401, 403]);
      expect(await run(runner), isA<ExchangeUnavailable>());
    });

    group('refresh-token answering 403', () {
      Future<Recovery> recoverWith(List<int> statuses) async {
        await auth().signIn('old', userId: '7');
        final runner = FakeJsRunner(statuses)..tokens = ['old'];
        var posts = 0;
        runner.onRefresh = () {
          if (++posts == 2 && statuses.last == 200) {
            users['new'] = '7';
            runner.tokens = ['new'];
          }
        };
        final ex = executor(runner);
        return refresher(
          (current) => ex.exchangeToken(
            current: current,
            expectedUserId: '7',
            check: check,
          ),
        ).recover('old');
      }

      test('expires a session whose token /me refuses', () async {
        expect(await recoverWith([401, 403, 401, 403]), Recovery.expired);
        expect(state().sessionExpired, isTrue);
      });

      test('keeps a token /me still accepts', () async {
        // Due for renewal at once, but not dead yet.
        final live = fakeJwt(
          exp: DateTime.now().add(const Duration(minutes: 1)),
        );
        await auth().signIn(live, userId: '7');
        users[live] = '7';
        final runner = FakeJsRunner([401, 403, 401, 403])..tokens = [live];
        final ex = executor(runner);
        final done = Completer<TokenExchange>();
        final r = refresher((current) async {
          final result = await ex.exchangeToken(
            current: current,
            expectedUserId: '7',
            check: check,
          );
          done.complete(result);
          return result;
        })..arm();
        addTearDown(r.dispose);

        expect(await done.future, isA<ExchangeForbidden>());
        await pumpEventQueue();
        expect(await r.recover(live), Recovery.stillValid);
        expect(state().sessionExpired, isFalse);
        expect(state().userToken, live);
      });

      test('rotates when the reload helps', () async {
        expect(await recoverWith([401, 403, 401, 200]), Recovery.rotated);
        expect(state().userToken, 'new');
        expect(state().sessionExpired, isFalse);
      });

      test('expires nothing while /me gives no answer', () async {
        await auth().signIn('old', userId: '7');
        var asked = 0;
        final r = refresher((_) async {
          online = false;
          asked++;
          return const ExchangeForbidden();
        });
        expect(await r.recover('old'), Recovery.unavailable);
        expect(asked, 1);
        expect(state().sessionExpired, isFalse);
      });
    });

    test('a renewed or new sign-in clears the expired state', () async {
      await auth().signIn('old', userId: '7');
      auth().markExpired('old');
      expect(
        auth().rotateToken(
          from: 'old',
          to: 'new',
          userId: '7',
          generation: auth().generation,
        ),
        isTrue,
      );
      expect(state().sessionExpired, isFalse);

      auth().markExpired('new');
      await auth().signIn('again', userId: '7');
      expect(state().sessionExpired, isFalse);
    });

    test('another account in the webview is refused', () async {
      users['theirs'] = '8';
      final runner = FakeJsRunner([401, 200])..tokens = ['theirs'];
      expect(await run(runner), isA<ExchangeRejected>());
    });
  });

  group('api', () {
    late List<(String, String?)> seen;
    late _Ids ids;
    setUp(() {
      seen = [];
      ids = _Ids();
    });

    /// Accepts only [good]; anything else is a 401.
    Dio dio(String good) => Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final header = options.headers['Authorization'] as String?;
            seen.add((
              options.queryParameters['client_id'] as String? ??
                  options.uri.queryParameters['client_id']!,
              header,
            ));
            final ok = header == 'OAuth $good';
            final response = Response<dynamic>(
              requestOptions: options,
              statusCode: ok ? 200 : 401,
              data: <String, dynamic>{'collection': <dynamic>[]},
            );
            ok
                ? handler.resolve(response)
                : handler.reject(
                    DioException(requestOptions: options, response: response),
                  );
          },
        ),
      );

    HttpSoundcloudApi api(
      Dio client,
      Future<Recovery> Function(String)? recover, {
      WebviewApiExecutor? executor,
    }) => HttpSoundcloudApi(
      client,
      ids,
      auth: state(),
      authReader: state,
      recover: recover,
      executor: executor,
      talker: Talker(),
    );

    test('a 401 is retried once with the rotated token and its id', () async {
      final fresh = fakeJwt(clientId: 'ClientOfTheToken', tag: 'b');
      await auth().signIn('old', userId: '7');
      users[fresh] = '7';
      final r = refresher((_) async => ExchangedToken(fresh, '7'));

      await api(dio(fresh), r.recover).streamTracks();

      expect(seen, [
        ('cid', 'OAuth old'),
        ('ClientOfTheToken', 'OAuth $fresh'),
      ]);
    });

    /// api-v2 that takes the token [good] only with the scraped client_id.
    Dio bundleOnly(String good, {int refusal = 401}) => Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final cid = options.queryParameters['client_id'] as String;
            seen.add((cid, options.headers['Authorization'] as String?));
            final ok =
                cid == 'cid' &&
                options.headers['Authorization'] == 'OAuth $good';
            final response = Response<dynamic>(
              requestOptions: options,
              statusCode: ok ? 200 : refusal,
              data: <String, dynamic>{'id': 7, 'collection': <dynamic>[]},
            );
            ok
                ? handler.resolve(response)
                : handler.reject(
                    DioException(requestOptions: options, response: response),
                  );
          },
        ),
      );

    test('a refused payload client_id falls back to the scraped one', () async {
      final token = fakeJwt(clientId: 'ClientOfTheToken');
      final verifier = HttpTokenVerifier(bundleOnly(token), ids);

      expect(await verifier.check(token), isA<TokenValid>());

      expect(seen.map((e) => e.$1), ['ClientOfTheToken', 'cid']);
      expect(await ids.forToken(token), 'cid');
    });

    test('a token is refused only when both client ids refuse it', () async {
      final token = fakeJwt(clientId: 'ClientOfTheToken');
      final verifier = HttpTokenVerifier(bundleOnly('other'), ids);

      expect(await verifier.check(token), isA<TokenRejected>());
      expect(ids.payloadFor(token), 'ClientOfTheToken');
    });

    test('a failed scrape still accepts a token the old id takes', () async {
      final token = fakeJwt(clientId: 'ClientOfTheToken');
      final verifier = HttpTokenVerifier(bundleOnly(token), _NoScrape());
      expect(await verifier.check(token), isA<TokenValid>());
    });

    test('a failed scrape never proves a token dead', () async {
      final token = fakeJwt(clientId: 'ClientOfTheToken');
      final verifier = HttpTokenVerifier(bundleOnly('other'), _NoScrape());
      expect(await verifier.check(token), isA<TokenUnreachable>());
    });

    test('a request refused for its client_id is sent again', () async {
      final token = fakeJwt(clientId: 'ClientOfTheToken');
      await auth().signIn(token, userId: '7');
      final client = bundleOnly(token);
      final verifier = HttpTokenVerifier(client, ids);
      final r = SessionRefresher(
        currentToken: () => state().userToken,
        isExpired: () => state().sessionExpired,
        check: verifier.check,
        exchange: (_) async => const ExchangeRejected(),
        beginRotation: () =>
            (_, _) => false,
        markExpired: auth().markExpired,
        log: Talker(),
      );

      await api(client, r.recover).streamTracks();

      expect(seen.map((e) => e.$1), [
        'ClientOfTheToken',
        'ClientOfTheToken',
        'cid',
        'cid',
      ]);
      expect(state().sessionExpired, isFalse);
    });

    test('a 400 for the payload client_id falls back as well', () async {
      final token = fakeJwt(clientId: 'ClientOfTheToken');
      await auth().signIn(token, userId: '7');
      final client = bundleOnly(token, refusal: 400);
      final verifier = HttpTokenVerifier(client, ids);
      final r = SessionRefresher(
        currentToken: () => state().userToken,
        isExpired: () => state().sessionExpired,
        check: verifier.check,
        exchange: (_) async => const ExchangeRejected(),
        beginRotation: () =>
            (_, _) => false,
        markExpired: auth().markExpired,
        log: Talker(),
      );

      await api(client, r.recover).streamTracks();

      expect(seen.last.$1, 'cid');
      expect(state().sessionExpired, isFalse);
    });

    test('a failed likes request is thrown, not an empty page', () async {
      await auth().signIn('old', userId: '7');
      await expectLater(api(dio('nobody'), null).likesPage(), throwsStateError);
    });

    test('an expired session never returns an empty likes page', () async {
      await auth().signIn('old', userId: '7');
      auth().markExpired('old');
      await expectLater(
        api(dio('old'), null).likesPage(),
        throwsA(isA<SessionExpiredException>()),
      );
    });

    test('an expired session never returns an empty history', () async {
      await auth().signIn('old', userId: '7');
      auth().markExpired('old');
      await expectLater(
        api(dio('old'), null).historyPageWithTime(),
        throwsA(isA<SessionExpiredException>()),
      );
    });

    test('a second 401 is not retried again', () async {
      await auth().signIn('old', userId: '7');
      final r = refresher((_) async => renewed('7'));
      await expectLater(
        api(dio('nobody'), r.recover).streamTracks(),
        throwsA(isA<DioException>()),
      );
      expect(seen, hasLength(2));
      expect(exchanges, 1);
    });

    test('an expired session sends no personal request', () async {
      await auth().signIn('old', userId: '7');
      auth().markExpired('old');
      final client = api(dio('old'), null);

      await expectLater(
        client.streamTracks(),
        throwsA(isA<SessionExpiredException>()),
      );
      expect(await client.writeOutcome('PUT', '/x'), LikeOutcome.expired);
      expect(seen, isEmpty);
    });

    test('a write that cannot be renewed reports expired', () async {
      await auth().signIn('old', userId: '7');
      final r = refresher((_) async => const ExchangeRejected());
      final outcome = await api(
        dio('nobody'),
        r.recover,
      ).writeOutcome('PUT', '/users/7/track_likes/1');
      expect(outcome, LikeOutcome.expired);
    });

    test('a write is not called a captcha when offline', () async {
      await auth().signIn('old', userId: '7');
      online = false;
      final r = refresher((_) async => const ExchangeRejected());
      final outcome = await api(
        dio('nobody'),
        r.recover,
      ).writeOutcome('PUT', '/users/7/track_likes/1');
      expect(outcome, LikeOutcome.failed);
    });

    test('a legacy 401 on a valid token stays blocked', () async {
      await auth().signIn('2-legacy', userId: '7');
      users['2-legacy'] = '7';
      final r = refresher((_) async => const ExchangeRejected());
      final outcome = await api(
        dio('nobody'),
        r.recover,
      ).writeOutcome('PUT', '/users/7/track_likes/1');
      expect(outcome, LikeOutcome.blocked);
      expect(state().sessionExpired, isFalse);
      expect(seen, [('cid', 'OAuth 2-legacy')]);
    });

    test('the webview write is repeated once after a rotation', () async {
      await auth().signIn('old', userId: '7');
      final runner = FakeJsRunner([200, 401, 201]);
      final ex = WebviewApiExecutor(
        createRunner: () async => runner,
        tokenGetter: () async => state().userToken,
        clientIdGetter: () async => 'cid',
        log: Talker(),
        pollInterval: Duration.zero,
        warmSettle: Duration.zero,
        warmRetryDelay: Duration.zero,
      );
      final r = refresher((_) async => renewed('7'));

      final outcome = await api(
        dio('new'),
        r.recover,
        executor: ex,
      ).writeOutcome('PUT', '/users/7/track_likes/1');

      expect(outcome, LikeOutcome.ok);
      expect(runner.injected.last, contains('OAuth new'));
      expect(runner.injected, hasLength(3));
    });
  });

  test('the token shape check is what the dialog relies on', () {
    expect(OauthToken.looksPasteable(fakeJwt()), isTrue);
  });
}

class _Ids extends ClientIdResolver {
  _Ids() : super(Dio());

  @override
  Future<String> get() async => 'cid';

  @override
  Future<String> refresh() async => 'cid';
}

/// Holds an id from earlier but cannot scrape a new one.
class _NoScrape extends _Ids {
  @override
  Future<String> refresh() async => throw StateError('no page');
}

class _MemoryStore extends TokenStore {
  @override
  Future<String?> read() async => null;

  @override
  Future<String?> readUserId() async => null;

  @override
  Future<void> write(String token, {String? userId}) async {}

  @override
  Future<void> writeUserId(String userId) async {}

  @override
  Future<void> delete() async {}
}

class _BrokenRunner extends FakeJsRunner {
  _BrokenRunner() : super([]);

  @override
  Future<String?> eval(String javaScript) async => throw StateError('closed');
}
