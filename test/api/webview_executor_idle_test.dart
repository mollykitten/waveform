import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/core/api/session_refresher.dart';
import 'package:waveform_app/core/api/token_verifier.dart';
import 'package:waveform_app/core/api/webview_executor.dart';

import '../support/fake_js_runner.dart';
import '../support/fake_jwt.dart';

const _idle = Duration(minutes: 2);
const _like = '/users/1/track_likes/9';

/// Hands out a new [_Runner] per webview the executor opens.
class _Webviews {
  final opened = <_Runner>[];

  /// Fetch statuses of the webviews yet to be opened, one list each.
  final scripts = <List<int>>[];

  /// The next webview opened is already dead.
  bool nextIsDead = false;

  /// How many of the next creations throw.
  int failures = 0;

  Future<_Runner> create() async {
    if (failures-- > 0) throw Exception('no webview');
    final statuses = scripts.isEmpty
        ? List.filled(20, 200)
        : scripts.removeAt(0);
    final runner = _Runner(statuses)..dead = nextIsDead;
    nextIsDead = false;
    opened.add(runner);
    return runner;
  }
}

class _Runner extends FakeJsRunner {
  _Runner(super.statuses);

  /// While set, [close] does not finish.
  Completer<void>? closing;

  /// While set, [eval] does not answer.
  Completer<void>? stalled;

  /// A closed or crashed webview: every [eval] throws.
  bool dead = false;

  @override
  Future<void> close() async {
    await super.close();
    await closing?.future;
  }

  @override
  Future<String?> eval(String javaScript) async {
    await stalled?.future;
    if (dead) throw Exception('webview is gone');
    return super.eval(javaScript);
  }
}

WebviewApiExecutor _build(
  _Webviews views, {
  Duration? idleTimeout = _idle,
  Duration warmRetryDelay = Duration.zero,
}) => WebviewApiExecutor(
  createRunner: views.create,
  tokenGetter: () async => 'tok',
  clientIdGetter: () async => 'cid',
  log: TalkerFlutter.init(),
  pollInterval: Duration.zero,
  maxPolls: 4,
  warmAttempts: 3,
  warmSettle: Duration.zero,
  warmRetryDelay: warmRetryDelay,
  idleTimeout: idleTimeout,
);

/// Sends a like and lets it finish.
int? _send(FakeAsync async, WebviewApiExecutor ex) {
  int? status;
  ex.send(method: 'PUT', path: _like).then((s) => status = s);
  async.elapse(const Duration(seconds: 1));
  return status;
}

void main() {
  test('no webview is opened until there is work', () {
    fakeAsync((async) {
      final views = _Webviews();
      _build(views);

      async.elapse(_idle * 3);

      expect(views.opened, isEmpty);
    });
  });

  test('operations in a row share one webview', () {
    fakeAsync((async) {
      final views = _Webviews();
      final ex = _build(views);

      expect(_send(async, ex), 200);
      expect(_send(async, ex), 200);

      expect(views.opened, hasLength(1));
      expect(views.opened.single.launchCount, 1);
      expect(views.opened.single.closeCount, 0);
    });
  });

  test('an idle webview is closed once', () {
    fakeAsync((async) {
      final views = _Webviews();
      final ex = _build(views);
      _send(async, ex);

      async.elapse(_idle * 3);

      expect(views.opened.single.closeCount, 1);
    });
  });

  test('a new operation restarts the countdown', () {
    fakeAsync((async) {
      final views = _Webviews();
      final ex = _build(views);
      _send(async, ex);
      async.elapse(_idle - const Duration(seconds: 10));
      _send(async, ex);

      async.elapse(_idle - const Duration(seconds: 10));
      expect(views.opened.single.closeCount, 0);

      async.elapse(const Duration(seconds: 10));
      expect(views.opened.single.closeCount, 1);
    });
  });

  test('an operation after the close opens a new, warmed webview', () {
    fakeAsync((async) {
      final views = _Webviews();
      final ex = _build(views);
      _send(async, ex);
      async.elapse(_idle);

      expect(_send(async, ex), 200);

      expect(views.opened, hasLength(2));
      expect(views.opened.last.launchCount, 1);
      expect(views.opened.last.closeCount, 0);
    });
  });

  test('a running operation is not cut off by the countdown', () {
    fakeAsync((async) {
      final views = _Webviews();
      final ex = _build(views);
      _send(async, ex);
      async.elapse(_idle - const Duration(seconds: 2));
      final runner = views.opened.single..stalled = Completer<void>();
      int? status;
      ex.send(method: 'PUT', path: _like).then((s) => status = s);

      // Longer than the countdown left, shorter than the native timeout.
      async.elapse(const Duration(seconds: 5));
      expect(runner.closeCount, 0);

      runner.stalled!.complete();
      async.elapse(const Duration(seconds: 1));
      expect(status, 200);
      expect(runner.closeCount, 0);
      async.elapse(_idle);
      expect(runner.closeCount, 1);
    });
  });

  test('an operation that arrives during the close gets a new webview', () {
    fakeAsync((async) {
      final views = _Webviews();
      final ex = _build(views);
      _send(async, ex);
      final first = views.opened.single..closing = Completer<void>();
      async.elapse(_idle);
      expect(first.closeCount, 1);

      int? status;
      ex.send(method: 'PUT', path: _like).then((s) => status = s);
      async.elapse(const Duration(seconds: 1));
      first.closing!.complete();
      async.elapse(const Duration(seconds: 1));

      expect(status, 200);
      expect(views.opened, hasLength(2));
      expect(first.closeCount, 1);
      expect(views.opened.last.closeCount, 0);
    });
  });

  test('dispose closes the webview and cancels the countdown', () {
    fakeAsync((async) {
      final views = _Webviews();
      final ex = _build(views);
      _send(async, ex);

      ex.dispose();
      async.elapse(const Duration(seconds: 1));

      expect(views.opened.single.closeCount, 1);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('a failed warm-up leaves no webview behind', () {
    fakeAsync((async) {
      final views = _Webviews()..scripts.add([403, 403, 403]);
      final ex = _build(views);
      Object? error;
      ex
          .send(method: 'PUT', path: _like)
          .then(
            (_) {},
            onError: (Object e) {
              error = e;
            },
          );

      async.elapse(const Duration(seconds: 1));

      expect(error, isA<StateError>());
      expect(views.opened.single.closeCount, 1);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('without an idle timeout the webview stays open', () {
    fakeAsync((async) {
      final views = _Webviews();
      final ex = _build(views, idleTimeout: null);
      _send(async, ex);

      async.elapse(const Duration(hours: 1));
      _send(async, ex);

      expect(views.opened, hasLength(1));
      expect(views.opened.single.closeCount, 0);
    });
  });

  test('a token is renewed after the webview was closed', () {
    fakeAsync((async) {
      final views = _Webviews();
      final ex = _build(views);
      _send(async, ex);
      async.elapse(_idle);
      // /me probe, then refresh-token, which brings the new cookie.
      views.scripts.add([200, 200]);
      TokenExchange? result;
      ex
          .exchangeToken(
            current: 'old',
            expectedUserId: '7',
            check: (_) async => const TokenValid('7'),
          )
          .then((r) => result = r);
      async.flushMicrotasks();
      final renewed = views.opened.last;
      renewed.onRefresh = () => renewed.tokens = ['new'];
      async.elapse(const Duration(seconds: 1));

      expect(views.opened, hasLength(2));
      expect(renewed.injected.last, contains('refresh-token'));
      expect(
        result,
        isA<ExchangedToken>().having((t) => t.token, 'token', 'new'),
      );
      async.elapse(_idle);
      expect(renewed.closeCount, 1);
    });
  });

  test('dispose waits for the running operation and drops the queued', () {
    fakeAsync((async) {
      final views = _Webviews();
      final ex = _build(views);
      _send(async, ex);
      final runner = views.opened.single..stalled = Completer<void>();
      int? running;
      Object? queued;
      ex.send(method: 'PUT', path: _like).then((s) => running = s);
      ex
          .send(method: 'PUT', path: _like)
          .then(
            (_) {},
            onError: (Object e) {
              queued = e;
            },
          );
      async.flushMicrotasks();

      ex.dispose();
      expect(runner.closeCount, 0);
      runner.stalled!.complete();
      async.elapse(const Duration(seconds: 1));

      expect(running, 200);
      expect(queued, isA<StateError>());
      expect(views.opened, hasLength(1));
      expect(runner.closeCount, 1);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('dispose during a cold warm-up closes the webview at once', () {
    fakeAsync((async) {
      final views = _Webviews()..scripts.add(List.filled(3, 403));
      const delay = Duration(seconds: 5);
      final ex = _build(views, warmRetryDelay: delay);
      ex.send(method: 'PUT', path: _like).then((_) {}, onError: (_) {});
      async.elapse(const Duration(seconds: 1));

      ex.dispose();
      async.elapse(delay);

      expect(views.opened.single.closeCount, 1);
      expect(views.opened.single.injected, hasLength(1));
    });
  });

  group('holdSession', () {
    test('without idle closing, a JWT gets the webview at once', () {
      fakeAsync((async) {
        final views = _Webviews();
        final ex = _build(views, idleTimeout: null);

        ex.holdSession(fakeJwt());
        async.elapse(const Duration(hours: 1));
        _send(async, ex);

        expect(views.opened, hasLength(1));
        expect(views.opened.single.launchCount, 1);
        expect(views.opened.single.closeCount, 0);
      });
    });

    test('a legacy token waits for the first operation', () {
      fakeAsync((async) {
        final views = _Webviews();
        final ex = _build(views, idleTimeout: null);

        ex.holdSession('2-123-456-abc');
        async.elapse(const Duration(minutes: 1));
        expect(views.opened, isEmpty);

        _send(async, ex);
        expect(views.opened, hasLength(1));
      });
    });

    test('with idle closing, a JWT waits for the first operation', () {
      fakeAsync((async) {
        final views = _Webviews();
        final ex = _build(views);

        ex.holdSession(fakeJwt());
        async.elapse(const Duration(minutes: 1));

        expect(views.opened, isEmpty);
      });
    });

    test('a failed warm-up keeps the window for the next operation', () {
      fakeAsync((async) {
        final views = _Webviews()..scripts.add([403, 403, 403, 200, 201]);
        final ex = _build(views, idleTimeout: null);

        ex.holdSession(fakeJwt());
        async.elapse(const Duration(seconds: 1));
        expect(views.opened.single.closeCount, 0);

        expect(_send(async, ex), 201);
        expect(views.opened, hasLength(1));
      });
    });

    test('a dead webview is not kept for the next operation', () {
      fakeAsync((async) {
        final views = _Webviews()..nextIsDead = true;
        final ex = _build(views, idleTimeout: null);

        ex.holdSession(fakeJwt());
        async.elapse(const Duration(seconds: 1));
        expect(views.opened.single.closeCount, 1);

        expect(_send(async, ex), 200);
        expect(views.opened, hasLength(2));
      });
    });

    test('dispose during the early warm-up closes the webview', () {
      fakeAsync((async) {
        final views = _Webviews()..scripts.add(List.filled(3, 403));
        const delay = Duration(seconds: 5);
        final ex = _build(views, idleTimeout: null, warmRetryDelay: delay);

        ex.holdSession(fakeJwt());
        async.elapse(const Duration(seconds: 1));
        ex.dispose();
        async.elapse(delay);

        expect(views.opened.single.closeCount, 1);
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('a webview that could not be created does not break the next', () {
      fakeAsync((async) {
        final views = _Webviews()..failures = 1;
        final ex = _build(views, idleTimeout: null);
        var done = false;

        ex.holdSession(fakeJwt()).then((_) => done = true);
        async.elapse(const Duration(seconds: 1));

        expect(done, isTrue);
        expect(_send(async, ex), 200);
        expect(views.opened, hasLength(1));
      });
    });
  });
}
