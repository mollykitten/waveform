import 'dart:async';

import 'package:desktop_webview_window/desktop_webview_window.dart';

import 'token_verifier.dart';

/// Точное сравнение домена cookie: `soundcloud.com` и его поддомены, без
/// ведущей точки. `soundcloud.evil.com` не проходит.
bool isSoundcloudDomain(String domain) {
  final d = domain.toLowerCase().replaceFirst(RegExp(r'^\.+'), '');
  return d == 'soundcloud.com' || d.endsWith('.soundcloud.com');
}

/// The parts of a cookie the token search needs.
typedef SessionCookie = ({String name, String value, String domain});

Future<List<SessionCookie>> readSessionCookies(Webview webview) async => [
  for (final c in await webview.getAllCookies())
    (name: c.name, value: c.value, domain: c.domain),
];

/// Values of every `oauth_token` cookie of soundcloud.com: there can be
/// several (guest and user, different domain/path). Percent-decoded, without
/// duplicates.
List<String> oauthTokenCandidates(Iterable<SessionCookie> cookies) {
  // WebView2 has handed over strings with a trailing NUL.
  String clean(String s) => s.replaceAll('\u0000', '');
  final found = <String>{};
  for (final c in cookies) {
    if (clean(c.name) != 'oauth_token') continue;
    if (!isSoundcloudDomain(clean(c.domain))) continue;
    var value = clean(c.value);
    if (value.contains('%')) {
      try {
        value = Uri.decodeComponent(value);
      } catch (_) {}
    }
    if (value.isNotEmpty) found.add(value);
  }
  return found.toList();
}

/// A token the sign-in window produced, already confirmed by `/me`.
typedef SignedIn = ({String token, String userId});

/// One poll of the sign-in window: checks every new cookie candidate.
/// Overlapping polls are dropped. A token is written off only when SoundCloud
/// refuses it; a network failure is asked again on the next poll.
class TokenCapture {
  TokenCapture({
    required Future<List<SessionCookie>> Function() cookies,
    required Future<TokenCheck> Function(String token) check,
    void Function(int cookies, int candidates)? onCounts,
    Duration cookieTimeout = const Duration(seconds: 5),
  }) : _cookies = cookies,
       _check = check,
       _onCounts = onCounts,
       _cookieTimeout = cookieTimeout;

  final Future<List<SessionCookie>> Function() _cookies;
  final Future<TokenCheck> Function(String) _check;
  final void Function(int, int)? _onCounts;
  final Duration _cookieTimeout;
  final _rejected = <String>{};
  (int, int)? _reported;
  bool _busy = false;

  Future<SignedIn?> poll() async {
    if (_busy) return null;
    _busy = true;
    try {
      final cookies = await _cookies().timeout(_cookieTimeout);
      final candidates = oauthTokenCandidates(cookies);
      final counts = (cookies.length, candidates.length);
      if (counts != _reported) {
        _reported = counts;
        _onCounts?.call(counts.$1, counts.$2);
      }
      for (final token in candidates) {
        if (_rejected.contains(token)) continue;
        final result = await _check(token);
        if (result is TokenValid) {
          return (token: token, userId: result.userId);
        }
        if (result is TokenRejected) _rejected.add(token);
      }
      return null;
    } finally {
      _busy = false;
    }
  }
}

/// Вход через настоящую страницу логина SoundCloud в embedded WebView.
/// Пароль вводится на сайте SC — мы его не видим; после входа вытаскиваем
/// `oauth_token` из cookie сессии (poll).
///
/// Ключевой момент: SoundCloud ставит `oauth_token` ещё ДО логина (гостевой),
/// поэтому каждый кандидат проверяется через [check] (запрос `/me`). Окно
/// закрываем только когда токен реально опознан как пользовательский.
///
/// Реальный popup/opener не означает поддержку Google sign-in: Google
/// запрещает OAuth в embedded user-agent под контролем приложения. Не
/// подменяем User-Agent и не обходим отказ провайдера; см. docs/research/
/// google-sign-in-verification.md для ограничений и разрешённого пути.
abstract final class WebviewLogin {
  static Future<bool> available() => WebviewWindow.isWebviewAvailable();

  /// Открывает soundcloud.com в webview, чтобы пользователь прошёл проверку
  /// (капча/анти-абуз — часто всплывает под VPN при действиях вроде лайка).
  /// Завершается при закрытии окна. Best-effort: токеновые запросы api-v2 не
  /// делят cookie-jar webview, но проверка может снять блокировку аккаунта.
  static Future<void> openVerification() async {
    if (!await available()) return;
    final webview = await WebviewWindow.create(
      configuration: const CreateConfiguration(
        title: 'Verify on SoundCloud',
        windowWidth: 980,
        windowHeight: 760,
      ),
    );
    webview.launch('https://soundcloud.com', triggerOnUrlRequestEvent: false);
    await webview.onClose;
  }

  static Future<SignedIn?> signIn({
    required Future<TokenCheck> Function(String token) check,
    void Function(int cookies, int candidates)? onCounts,
  }) async {
    final webview = await WebviewWindow.create(
      configuration: const CreateConfiguration(
        title: 'Sign in to SoundCloud',
        windowWidth: 980,
        windowHeight: 760,
      ),
    );

    final completer = Completer<SignedIn?>();
    final capture = TokenCapture(
      cookies: () => readSessionCookies(webview),
      check: check,
      onCounts: onCounts,
    );
    Timer? poll;

    Future<void> tick() async {
      if (completer.isCompleted) return;
      try {
        final found = await capture.poll();
        if (found == null || completer.isCompleted) return;
        completer.complete(found);
        poll?.cancel();
        webview.close();
      } catch (_) {
        // окно могло закрыться между проверками — игнорируем
      }
    }

    // Токен ловим только поллингом cookie. Раньше тут ещё висел
    // setOnUrlRequestCallback — на Windows он заставляет плагин отменять
    // каждую навигацию и перезапускать её после round-trip'а в Dart
    // (лаги + POST-формы уходили как GET). Навигации больше не перехватываем.
    poll = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    webview.onClose.then((_) {
      poll?.cancel();
      if (!completer.isCompleted) completer.complete(null);
    });

    webview.launch(
      'https://soundcloud.com/signin',
      triggerOnUrlRequestEvent: false,
    );
    return completer.future;
  }
}
