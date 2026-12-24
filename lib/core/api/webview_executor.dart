import 'dart:async';
import 'dart:convert';

import 'package:talker_flutter/talker_flutter.dart';

import 'js_runner.dart';
import 'oauth_token.dart';
import 'session_refresher.dart';
import 'token_verifier.dart';

/// Выполняет write-запросы api-v2 изнутри настоящего браузера (webview), чтобы
/// пройти DataDome (TLS/JA3 как у браузера + живая datadome-cookie). Подробности
/// — в spec 2026-06-10-account-reliability-webview-writes.
///
/// The webview is created by the first [send] or [exchangeToken] and, when
/// [idleTimeout] is set, closed after that long without work. Without an idle
/// timeout a short-lived token also gets it at once, see [holdSession].
class WebviewApiExecutor {
  WebviewApiExecutor({
    required Future<JsRunner> Function() createRunner,
    required Future<String?> Function() tokenGetter,
    required Future<String> Function() clientIdGetter,
    Future<String> Function(String token)? clientIdFor,
    required Talker log,
    Duration pollInterval = const Duration(milliseconds: 150),
    int maxPolls = 60,
    int warmAttempts = 12,
    Duration warmSettle = const Duration(seconds: 3),
    Duration warmRetryDelay = const Duration(milliseconds: 1500),
    String warmUrl = 'https://soundcloud.com',
    Duration? idleTimeout = defaultIdleTimeout,
  }) : _createRunner = createRunner,
       _tokenGetter = tokenGetter,
       _clientIdGetter = clientIdGetter,
       _clientIdFor = clientIdFor,
       _log = log,
       _pollInterval = pollInterval,
       _maxPolls = maxPolls,
       _warmAttempts = warmAttempts,
       _warmSettle = warmSettle,
       _warmRetryDelay = warmRetryDelay,
       _warmUrl = warmUrl,
       _idleTimeout = idleTimeout;

  static const defaultIdleTimeout = Duration(minutes: 2);

  final Future<JsRunner> Function() _createRunner;
  final Future<String?> Function() _tokenGetter;
  final Future<String> Function() _clientIdGetter;
  final Future<String> Function(String)? _clientIdFor;
  final Talker _log;
  final Duration _pollInterval;
  final int _maxPolls;
  final int _warmAttempts;
  final Duration _warmSettle;
  final Duration _warmRetryDelay;
  final String _warmUrl;

  /// Null keeps the webview open until [dispose]: needed where closing it may
  /// lose the web session.
  final Duration? _idleTimeout;

  static const _readExpr = 'window.__wfRes';

  JsRunner? _runner;
  bool _warm = false;
  bool _disposed = false;
  Future<void> _tail = Future<void>.value();
  int _queued = 0;
  Timer? _idle;

  /// Opens the webview right away when [token] is a JWT and this webview is
  /// never closed (Windows, Linux). Its refresh cookie may have no expiry, and
  /// then it only lives as long as some webview does: the sign-in window has
  /// just closed. Does nothing otherwise, and never throws.
  Future<void> holdSession(String? token) async {
    if (_idleTimeout != null || !OauthToken.parse(token).isJwt) return;
    try {
      await _serialize(() async {
        if (_disposed) return;
        try {
          await _ensureWarm();
        } catch (e) {
          // A page that answered but was refused stays: the window is what
          // holds the session, and the next operation navigates it again.
          // A dead or hung webview is replaced.
          if (e is! _PageRefused) await _dropRunner();
          rethrow;
        }
      });
    } catch (e) {
      _log.warning('[executor] early open failed: ${e.runtimeType}');
    }
  }

  /// Выполнить write; вернуть HTTP-статус. Запросы сериализуются.
  Future<int> send({required String method, required String path}) =>
      _serialize(() async {
        try {
          return await _sendInner(method, path);
        } catch (_) {
          await _dropRunner();
          rethrow;
        }
      });

  Future<int> _sendInner(String method, String path) async {
    if (_disposed) throw StateError('executor disposed');
    await _ensureWarm();
    var status = await _execFetch(method, path);
    if (status == 403) {
      _log.info('[executor] 403 → re-warm + retry');
      _warm = false;
      await _ensureWarm();
      status = await _execFetch(method, path);
    }
    return status;
  }

  /// Renews the token inside the web session: `refresh-token` is called from
  /// soundcloud.com, which holds the refresh cookie; only the resulting
  /// `oauth_token` is read back.
  Future<TokenExchange> exchangeToken({
    required String current,
    required String? expectedUserId,
    required Future<TokenCheck> Function(String token) check,
  }) => _serialize(() async {
    if (_disposed) return const ExchangeUnavailable();
    Future<TokenExchange?> pick() => _pick(current, expectedUserId, check);
    try {
      await _ensureWarm();
      // The page may have renewed the cookie by itself already.
      final ready = await pick();
      if (ready is ExchangedToken) return ready;
      var status = await _execRefresh();
      _log.info('[executor] refresh-token → $status');
      var forbidden = false;
      if (status == 0 || status == 403) {
        // A stale page or DataDome cookie: reload and ask once more.
        _warm = false;
        await _ensureWarm();
        final renewed = await pick();
        if (renewed is ExchangedToken) return renewed;
        final first = status;
        status = await _execRefresh();
        _log.info('[executor] refresh-token after reload → $status');
        // A candidate that could not be checked may still be the new token.
        forbidden = first == 403 && status == 403 && renewed == null;
      }
      if (status >= 200 && status < 300) return await _pickRotated(pick);
      if (forbidden) return const ExchangeForbidden();
      final transient =
          status == 0 || status == 403 || status == 429 || status >= 500;
      return transient ? const ExchangeUnavailable() : const ExchangeRejected();
    } catch (e) {
      _log.warning('[executor] token exchange failed: ${e.runtimeType}');
      await _dropRunner();
      return const ExchangeUnavailable();
    }
  });

  /// The new cookie may land a moment after the response.
  Future<TokenExchange> _pickRotated(
    Future<TokenExchange?> Function() pick,
  ) async {
    for (var attempt = 1; ; attempt++) {
      final found = await pick();
      if (found != null) return found;
      if (attempt >= 3) return const ExchangeRejected();
      await Future<void>.delayed(_warmRetryDelay);
    }
  }

  /// The first cookie token that is a verified one of this account; null when
  /// there is nothing new.
  Future<TokenExchange?> _pick(
    String current,
    String? expectedUserId,
    Future<TokenCheck> Function(String) check,
  ) async {
    final found = await _runner!.oauthTokens().timeout(_cookieTimeout);
    _log.info(
      '[executor] ${found.length} oauth_token cookie(s), '
      'new value: ${found.any((t) => t != current)}',
    );
    TokenExchange? outcome;
    for (final token in found) {
      if (token == current) continue;
      final result = await check(token);
      if (result is TokenValid &&
          (expectedUserId == null || result.userId == expectedUserId)) {
        return ExchangedToken(token, result.userId);
      }
      if (result is TokenUnreachable) outcome = const ExchangeUnavailable();
    }
    return outcome;
  }

  Future<int> _execRefresh() async {
    await _eval(_refreshScript);
    return _awaitStatus('window.__wfRefresh', 'refresh-token');
  }

  static const _cookieTimeout = Duration(seconds: 5);

  static const _refreshScript = '''
window.__wfRefresh = null;
(async () => {
  try {
    const r = await fetch("https://soundcloud.com/n/api/refresh-token", { method: "POST", credentials: "include" });
    window.__wfRefresh = JSON.stringify({ status: r.status });
  } catch (e) { window.__wfRefresh = JSON.stringify({ status: 0 }); }
})();
0;
''';

  /// A webview that failed or stopped answering (closed window, hung web
  /// process) is replaced on the next call.
  Future<void> _dropRunner() async {
    final runner = _runner;
    _runner = null;
    _warm = false;
    try {
      await runner?.close().timeout(_nativeTimeout);
    } catch (_) {}
  }

  Future<String?> _eval(String javaScript) =>
      _runner!.eval(javaScript).timeout(_nativeTimeout);

  static const _nativeTimeout = Duration(seconds: 10);

  Future<void> _ensureRunner() async {
    // Видимостью окна управляет фабрика runner'а (флаг hidden при создании);
    // здесь только лениво создаём его, пока нет живого.
    if (_runner != null) return;
    _runner = await _createRunner();
    _log.info('[executor] webview opened');
  }

  Future<void> _ensureWarm() async {
    if (_warm) return;
    await _ensureRunner();
    // (re-)navigate to warmUrl so DataDome issues/refreshes a cookie for this
    // browser session (also used on re-warm after a 403).
    await _runner!.launch(_warmUrl).timeout(_nativeTimeout);
    // Дать странице загрузиться и DataDome-challenge поставить cookie — без этой
    // паузы пробы летят раньше, чем сессия готова (спайк ждал ~7с).
    await Future<void>.delayed(_warmSettle);
    var answered = false;
    for (var i = 0; i < _warmAttempts; i++) {
      // Signed out meanwhile: give up, so the webview goes away at once.
      if (_disposed) throw StateError('executor disposed');
      var s = -1; // -1 = проба бросила (окно/сеть не готовы)
      Object? err;
      try {
        s = await _execFetch('GET', '/me');
        answered = true;
        // status 0 = JS fetch threw (network/CORS/about:blank) — not warm yet.
        // 403 = DataDome ещё не пропускает. Всё прочее (200/401/…) = сессия жива.
        if (s != 403 && s != 0) {
          _log.info('[executor] warm ok after ${i + 1} probe(s) (status $s)');
          _warm = true;
          return;
        }
      } catch (e) {
        err = e; // окно ещё грузится — повторим, но залогируем причину
      }
      _log.info(
        '[executor] warm probe ${i + 1}/$_warmAttempts → $s'
        '${err != null ? ' ($err)' : ''}',
      );
      await Future<void>.delayed(_warmRetryDelay);
    }
    const failure = 'webview warm-up failed (DataDome)';
    throw answered ? _PageRefused(failure) : StateError(failure);
  }

  Future<int> _execFetch(String method, String path) async {
    final token = await _tokenGetter();
    if (token == null || token.isEmpty) {
      throw StateError('executor: no oauth token');
    }
    final cid =
        await _clientIdFor?.call(token) ??
        OauthToken.parse(token).clientId ??
        await _clientIdGetter();
    await _eval(_script(method, path, token, cid));
    return _awaitStatus(_readExpr, '$method $path');
  }

  Future<int> _awaitStatus(String expression, String what) async {
    for (var i = 0; i < _maxPolls; i++) {
      await Future<void>.delayed(_pollInterval);
      final r = await _eval(expression);
      if (r != null && r != 'null' && r.isNotEmpty) {
        // Часть движков (WebView2) отдаёт строковый JS-результат как
        // JSON-строку (`"\"{...}\""`) → jsonDecode даёт String; декодируем ещё
        // раз, чтобы получить Map.
        dynamic decoded = jsonDecode(r);
        if (decoded is String) decoded = jsonDecode(decoded);
        final m = decoded as Map<String, dynamic>;
        return (m['status'] as num).toInt();
      }
    }
    throw TimeoutException('webview fetch timed out: $what');
  }

  /// Строим JS-инъекцию fetch. Все интерполируемые значения проходят через
  /// jsonEncode → корректное экранирование в JS-строковых литералах.
  ///
  /// ВАЖНО: последний оператор — примитив (`0;`), а не выражение-IIFE. Иначе
  /// результатом eval становится Promise, который WKWebView/WebView2 не умеют
  /// сериализовать → evaluateJavaScript бросает ошибку. Async-IIFE всё равно
  /// исполняется в фоне и кладёт результат в window.__wfRes, который мы поллим.
  String _script(String method, String path, String token, String cid) {
    final sep = path.contains('?') ? '&' : '?';
    final url = 'https://api-v2.soundcloud.com$path${sep}client_id=$cid';
    final urlJs = jsonEncode(url);
    final methodJs = jsonEncode(method);
    final authJs = jsonEncode('OAuth $token');
    return '''
window.__wfRes = null;
(async () => {
  try {
    const r = await fetch($urlJs, { method: $methodJs, headers: { Authorization: $authJs }, credentials: "include" });
    window.__wfRes = JSON.stringify({ status: r.status });
  } catch (e) { window.__wfRes = JSON.stringify({ status: 0, err: String(e) }); }
})();
0;
''';
  }

  Future<T> _serialize<T>(Future<T> Function() op) {
    _idle?.cancel();
    _queued++;
    final run = _tail.then((_) => op());
    _tail = run.then((_) {}, onError: (_) {}).whenComplete(_armIdle);
    return run;
  }

  /// Starts the idle countdown once the queue has drained.
  void _armIdle() {
    _queued--;
    final timeout = _idleTimeout;
    if (timeout == null || _disposed || _queued > 0 || _runner == null) return;
    _idle = Timer(timeout, () => unawaited(_serialize(_closeIdle)));
  }

  /// Runs in the queue, so it never cuts an operation off; one that arrives
  /// meanwhile waits and opens a new webview.
  Future<void> _closeIdle() async {
    // Something was queued behind this close: keep the webview for it.
    if (_runner == null || _queued > 1) return;
    _log.info('[executor] idle → closing webview');
    await _dropRunner();
  }

  Future<void> dispose() {
    _disposed = true;
    return _serialize(_dropRunner);
  }
}

/// The warm-up ran in a working webview, but the page did not let it through.
class _PageRefused extends StateError {
  _PageRefused(super.message);
}
