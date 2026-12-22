import 'dart:async';

import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../log/talker.dart';
import '../storage/token_store.dart';
import 'oauth_token.dart';

/// Состояние авторизации SoundCloud.
///
/// [clientId] — ключ приложения (нужен на каждом запросе, один на всех,
/// НЕ идентифицирует юзера). [userToken] — персональный OAuth Bearer,
/// появляется после входа (личный stream/library/likes/posting).
///
/// Вход — через настоящую страницу логина SoundCloud в embedded WebView
/// (см. webview_login.dart); сырые пароли мы не храним.
class SoundcloudAuth {
  const SoundcloudAuth({
    this.clientId,
    this.userToken,
    this.sessionKey,
    this.userId,
    this.sessionExpired = false,
  });

  final String? clientId;
  final String? userToken;

  /// Set on every sign-in and kept across token rotations.
  final String? sessionKey;

  /// SoundCloud user id, once `/me` has told it.
  final String? userId;

  /// The token is dead and could not be renewed. The account stays signed in
  /// locally until the user signs in again or out.
  final bool sessionExpired;

  /// What "the same account session" means: compare this, never the token,
  /// which rotates.
  String? get accountKey => isAuthenticated ? sessionKey ?? userToken : null;

  bool get hasClientId => clientId != null && clientId!.isNotEmpty;
  bool get isAuthenticated => userToken != null && userToken!.isNotEmpty;

  SoundcloudAuth copyWith({
    String? clientId,
    String? userToken,
    String? sessionKey,
    String? userId,
    bool? sessionExpired,
  }) => SoundcloudAuth(
    clientId: clientId ?? this.clientId,
    userToken: userToken ?? this.userToken,
    sessionKey: sessionKey ?? this.sessionKey,
    userId: userId ?? this.userId,
    sessionExpired: sessionExpired ?? this.sessionExpired,
  );

  SoundcloudAuth signedOut() => SoundcloudAuth(clientId: clientId);
}

/// Хранилище пользовательского токена; тесты подменяют его на временный каталог.
final tokenStoreProvider = Provider<TokenStore>((ref) => const TokenStore());

/// Сбрасывает cookie/сторадж webview (сессия входа SoundCloud). Без этого после
/// sign out окно входа открывается с живой сессией и молча логинит обратно.
/// На macOS чистит `WKWebsiteDataStore.default()` (cookies + localStorage);
/// на Windows/Linux нативный `clearAll` закрывает все окна плагина и сносит
/// данные (Windows — ещё папку WebView2). Тесты подменяют провайдер.
final webviewSessionClearerProvider = Provider<Future<void> Function()>(
  (ref) =>
      () => WebviewWindow.clearAll(),
);

/// Token exchanges running in the webview. Sign-out waits for them: a late
/// `Set-Cookie` would otherwise bring the cleared web session back.
class PendingExchanges {
  final _running = <Future<void>>{};

  Future<T> track<T>(Future<T> exchange) {
    final done = exchange.then<void>((_) {}, onError: (_) {});
    _running.add(done);
    unawaited(done.whenComplete(() => _running.remove(done)));
    return exchange;
  }

  /// Gives up after a while: sign-out must not hang on a stuck webview.
  Future<void> settled() async {
    if (_running.isEmpty) return;
    await Future.wait([
      ..._running,
    ]).timeout(const Duration(seconds: 20), onTimeout: () => const []);
  }
}

final pendingExchangesProvider = Provider<PendingExchanges>(
  (ref) => PendingExchanges(),
);

class AuthController extends Notifier<SoundcloudAuth> {
  TokenStore get _store => ref.read(tokenStoreProvider);

  /// Операции хранилища идут одной цепочкой: write/delete/restore не
  /// обгоняют друг друга.
  Future<void> _tail = Future<void>.value();

  /// Растёт при каждом signIn/signOut. `_restore` игнорирует результат чтения
  /// диска, если за время чтения состояние уже менял пользователь.
  int _generation = 0;

  @override
  SoundcloudAuth build() {
    unawaited(_restore());
    return const SoundcloudAuth();
  }

  Future<void> _enqueue(Future<void> Function() op) {
    final run = _tail.then((_) => _safe(op));
    _tail = run;
    return run;
  }

  /// Подтягиваем сохранённый токен при старте (best-effort; в тестах плагина
  /// path_provider нет — глушим).
  Future<void> _restore() async {
    final generation = _generation;
    await _enqueue(() async {
      final token = await _store.read();
      final userId = token == null ? null : await _store.readUserId();
      // Провайдер могли уничтожить, пока читали диск (закрытие контейнера).
      if (!ref.mounted) return;
      if (generation != _generation) {
        ref.read(talkerProvider).info('auth: restore skipped (state changed)');
        return;
      }
      if (token != null && token.isNotEmpty) {
        state = state.copyWith(
          userToken: token,
          sessionKey: 'session-$generation',
          userId: userId,
        );
        ref.read(talkerProvider).info('auth: restored ${_describe(token)}');
      } else {
        ref.read(talkerProvider).info('auth: no stored token');
      }
    });
  }

  // В логи — только тип, срок и длину: ни префикс, ни хвост токена не светим.
  String _describe(String t) =>
      '${OauthToken.describe(t, DateTime.now())} (len ${t.length})';

  /// client_id добывается автоматически из веб-бандла (как в yt-dlp/FetchClientID).
  void setClientId(String id) => state = state.copyWith(clientId: id);

  /// Сохраняем токен после входа. Состояние ставим сразу; запись на диск —
  /// в очереди (не блокируем UI/тесты, где плагина path_provider нет).
  /// Возвращаемый Future завершается, когда токен записан.
  Future<void> signIn(String userToken, {String? userId}) {
    _generation++;
    state = SoundcloudAuth(
      clientId: state.clientId,
      userToken: userToken,
      sessionKey: 'session-$_generation',
      userId: userId,
    );
    ref.read(talkerProvider).info('auth: signIn ${_describe(userToken)}');
    return _enqueue(() => _store.write(userToken, userId: userId));
  }

  /// Current state for objects that outlive a single read.
  SoundcloudAuth get current => state;

  /// Bumped by [signIn] and [signOut], not by [rotateToken].
  int get generation => _generation;

  /// Replaces the token of the running session with a renewed one. Refused
  /// when the user signed in or out since [generation], or when the token
  /// belongs to someone else. An account whose id was never learned is treated
  /// as a new sign-in, so nothing is attributed to the wrong user.
  bool rotateToken({
    required String from,
    required String to,
    required String userId,
    required int generation,
  }) {
    if (!ref.mounted || generation != _generation) return false;
    if (state.userToken != from) return false;
    final known = state.userId;
    if (known == null) {
      unawaited(signIn(to, userId: userId));
      return true;
    }
    if (known != userId) return false;
    state = state.copyWith(userToken: to, sessionExpired: false);
    ref.read(talkerProvider).info('auth: rotated ${_describe(to)}');
    unawaited(
      _enqueue(() async {
        if (generation != _generation) return;
        await _store.write(to, userId: userId);
      }),
    );
    return true;
  }

  /// Remembers who [token] belongs to.
  void noteUserId(String token, String userId) {
    if (!ref.mounted || state.userToken != token || state.userId != null) {
      return;
    }
    final generation = _generation;
    state = state.copyWith(userId: userId);
    unawaited(
      _enqueue(() async {
        if (generation != _generation) return;
        await _store.writeUserId(userId);
      }),
    );
  }

  /// [token] is dead and cannot be renewed.
  void markExpired(String token) {
    if (!ref.mounted || state.userToken != token || state.sessionExpired) {
      return;
    }
    ref.read(talkerProvider).warning('auth: session expired');
    state = state.copyWith(sessionExpired: true);
  }

  /// Выход: токен из состояния и с диска, затем сброс сессии webview, чтобы
  /// окно входа не залогинило обратно. Sync-webview (executor) пересоздаётся
  /// провайдером сам: он следит за `isAuthenticated`.
  Future<void> signOut() {
    _generation++;
    ref.read(talkerProvider).info('auth: signOut');
    state = state.signedOut();
    final clear = ref.read(webviewSessionClearerProvider);
    final exchanges = ref.read(pendingExchangesProvider);
    final generation = _generation;
    return _enqueue(() async {
      try {
        await _store.delete();
      } catch (e, st) {
        // Не глотаем молча: токен мог остаться на диске (TokenStore ставит
        // маркер выхода, чтобы следующий старт не залогинил обратно).
        ref.read(talkerProvider).warning('auth: token delete failed', e, st);
      }
      await exchanges.settled();
      // Пользователь уже вошёл заново — сброс снёс бы свежую сессию.
      if (generation != _generation) {
        ref
            .read(talkerProvider)
            .info('auth: webview clear skipped (re-signed)');
        return;
      }
      await clear();
    });
  }

  /// Операция из очереди может дойти до исполнения уже после dispose
  /// провайдера — тогда `ref` недоступен, и операцию просто пропускаем.
  Future<void> _safe(Future<void> Function() op) async {
    if (!ref.mounted) return;
    try {
      await op();
    } catch (e, st) {
      if (!ref.mounted) return;
      ref.read(talkerProvider).warning('auth: storage op failed', e, st);
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, SoundcloudAuth>(
  AuthController.new,
);
