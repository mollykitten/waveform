import 'dart:async';
import 'dart:io' show Platform;

import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:talker_dio_logger/talker_dio_logger.dart';

import '../log/talker.dart';
import 'client_id_resolver.dart';
import 'http_soundcloud_api.dart';
import 'js_runner.dart';
import 'mock_soundcloud_api.dart';
import 'session_refresher.dart';
import 'soundcloud_api.dart';
import 'soundcloud_auth.dart';
import 'token_verifier.dart';
import 'webview_executor.dart';

final _dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );
  // Логируем все запросы/ответы/ошибки api-v2. Заголовки НЕ печатаем —
  // чтобы не светить OAuth-токен в логах.
  dio.interceptors.add(
    TalkerDioLogger(
      talker: ref.watch(talkerProvider),
      settings: const TalkerDioLoggerSettings(
        // Тела ответов api-v2 огромны (списки треков) — НЕ логируем их целиком,
        // иначе история раздувается до мегабайт. Достаточно строки запроса +
        // статуса; для ошибок оставляем тело (оно короткое и полезно).
        printRequestHeaders: false,
        printResponseHeaders: false,
        printRequestData: false,
        printResponseData: false,
        printResponseMessage: false,
        printErrorData: true,
        printErrorMessage: true,
      ),
    ),
  );
  return dio;
});

final clientIdResolverProvider = Provider<ClientIdResolver>(
  (ref) => ClientIdResolver(ref.read(_dioProvider)),
);

final tokenVerifierProvider = Provider<TokenVerifier>((ref) {
  const mock = bool.fromEnvironment('MOCK');
  if (mock) return const MockTokenVerifier();
  return HttpTokenVerifier(
    ref.watch(_dioProvider),
    ref.watch(clientIdResolverProvider),
    log: ref.watch(talkerProvider).info,
  );
});

/// How long the sync webview may sit idle before it is closed; null keeps it.
///
/// Idle closing is macOS only: there the cookies, session ones included,
/// outlive the last webview. On Windows the WebView2 browser process ends with
/// its last controller, and on Linux cookies are kept in memory only; neither
/// is known to keep the session.
final webviewIdleTimeoutProvider = Provider<Duration?>(
  (ref) => Platform.isMacOS ? WebviewApiExecutor.defaultIdleTimeout : null,
);

/// Webview-executor для write-запросов (обход DataDome-403). Существует только
/// когда пользователь залогинен и платформа десктопная; при MOCK — null.
/// Само окно webview появляется с первой операцией, а там, где оно не
/// закрывается, для JWT — сразу (см. [WebviewApiExecutor.holdSession]).
/// Пересоздаётся при смене аккаунта (не при ротации токена) → свежая
/// webview-сессия на аккаунт.
final webviewApiExecutorProvider = Provider<WebviewApiExecutor?>((ref) {
  const mock = bool.fromEnvironment('MOCK');
  final account = ref.watch(authControllerProvider.select((a) => a.accountKey));
  final supported = Platform.isMacOS || Platform.isLinux || Platform.isWindows;
  if (mock || account == null || !supported) return null;

  final ids = ref.watch(clientIdResolverProvider);
  final ex = WebviewApiExecutor(
    createRunner: () async {
      // hidden:true → окно создаётся невидимым (macOS-патч вендоренного
      // плагина: прозрачное on-screen окно). На macOS флага достаточно.
      // Windows: натив-часть флаг не читает, но реализует
      // setWebviewWindowVisibility — прячем им. Linux: этого метода НЕТ (вызов
      // бросит, перехватываем) → окно там пока остаётся видимым (Linux и так
      // деградирован, см. бэклог). На macOS метод не реализован — туда не зовём.
      final wv = await WebviewWindow.create(
        configuration: const CreateConfiguration(
          title: 'Waveform sync',
          windowWidth: 480,
          windowHeight: 360,
          hidden: true,
        ),
      );
      if (!Platform.isMacOS) {
        try {
          await wv.setWebviewWindowVisibility(false);
        } catch (_) {}
      }
      return WebviewJsRunner(wv);
    },
    tokenGetter: () async => ref.read(authControllerProvider).userToken,
    clientIdGetter: () => ids.get(),
    clientIdFor: ids.forToken,
    log: ref.watch(talkerProvider),
    idleTimeout: ref.watch(webviewIdleTimeoutProvider),
  );
  ref.onDispose(ex.dispose);
  // Read, not watched: a rotated token must not rebuild the executor.
  unawaited(ex.holdSession(ref.read(authControllerProvider).userToken));
  return ex;
});

/// Renews a short-lived token. One per account session; it survives rotations
/// and plans the next renewal itself.
final sessionRefresherProvider = Provider<SessionRefresher?>((ref) {
  const mock = bool.fromEnvironment('MOCK');
  final account = ref.watch(authControllerProvider.select((a) => a.accountKey));
  if (mock || account == null) return null;

  final auth = ref.read(authControllerProvider.notifier);
  final verifier = ref.watch(tokenVerifierProvider);
  final executor = ref.watch(webviewApiExecutorProvider);
  final pending = ref.watch(pendingExchangesProvider);
  bool same() => auth.current.accountKey == account;

  final refresher = SessionRefresher(
    currentToken: () => same() ? auth.current.userToken : null,
    isExpired: () => same() && auth.current.sessionExpired,
    check: verifier.check,
    exchange: (current) async => executor == null
        ? const ExchangeRejected()
        : await pending.track(
            executor.exchangeToken(
              current: current,
              expectedUserId: auth.current.userId,
              check: verifier.check,
            ),
          ),
    beginRotation: () {
      final generation = auth.generation;
      final from = auth.current.userToken ?? '';
      return (token, userId) => auth.rotateToken(
        from: from,
        to: token,
        userId: userId,
        generation: generation,
      );
    },
    markExpired: auth.markExpired,
    log: ref.watch(talkerProvider),
  );
  ref.onDispose(refresher.dispose);
  refresher.arm();
  return refresher;
});

/// Единая точка доступа к API. По умолчанию — живой api-v2 (client_id + OAuth):
/// приложение показывает реальные данные SoundCloud, без моков.
/// Сборка с `--dart-define=MOCK=true` поднимает моки (offline-разработка);
/// тесты переопределяют провайдер напрямую через [MockSoundcloudApi].
///
/// Пересоздаётся при смене аккаунта; ротацию токена переживает.
final soundcloudApiProvider = Provider<SoundcloudApi>((ref) {
  const mock = bool.fromEnvironment('MOCK');
  if (mock) return const MockSoundcloudApi();
  final account = ref.watch(authControllerProvider.select((a) => a.accountKey));
  final auth = ref.read(authControllerProvider.notifier);
  final initial = auth.current;
  final refresher = ref.watch(sessionRefresherProvider);
  return HttpSoundcloudApi(
    ref.watch(_dioProvider),
    ref.watch(clientIdResolverProvider),
    auth: initial,
    // An instance that outlives its account never picks up the next token.
    authReader: () =>
        auth.current.accountKey == account ? auth.current : initial,
    recover: refresher?.recover,
    onUserId: auth.noteUserId,
    executor: ref.watch(webviewApiExecutorProvider),
    talker: ref.watch(talkerProvider),
  );
});
