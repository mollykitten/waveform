import 'package:dio/dio.dart';

import 'client_id_resolver.dart';
import 'dto/json.dart';
import 'oauth_token.dart';

/// Outcome of asking `/me` about a token.
sealed class TokenCheck {
  const TokenCheck();
}

class TokenValid extends TokenCheck {
  const TokenValid(this.userId);
  final String userId;
}

/// SoundCloud says this is not a signed-in user.
class TokenRejected extends TokenCheck {
  const TokenRejected();
}

/// No answer about the token (network, DataDome, 5xx): try again later.
class TokenUnreachable extends TokenCheck {
  const TokenUnreachable();
}

abstract interface class TokenVerifier {
  Future<TokenCheck> check(String token);
}

/// Accepts any non-empty token (`MOCK` builds).
class MockTokenVerifier implements TokenVerifier {
  const MockTokenVerifier();

  @override
  Future<TokenCheck> check(String token) async =>
      token.isEmpty ? const TokenRejected() : const TokenValid('1');
}

class HttpTokenVerifier implements TokenVerifier {
  const HttpTokenVerifier(this._dio, this._ids, {this.log});

  final Dio _dio;
  final ClientIdResolver _ids;
  final void Function(String message)? log;

  /// A JWT is asked about with its own client_id first and the scraped one
  /// second: neither is documented to work, so a token is refused only when
  /// both refuse it. Which one worked is remembered for later requests.
  @override
  Future<TokenCheck> check(String token) async {
    final own = _ids.payloadFor(token);
    var result = await _ask(token, own);
    if (result is TokenRejected) {
      // The scraped client_id may simply be stale, which also answers 401.
      var fresh = true;
      try {
        await _ids.refresh();
      } catch (_) {
        fresh = false;
      }
      result = await _ask(token, null);
      // An old id can still prove a token good, but not dead.
      if (!fresh && result is TokenRejected) result = const TokenUnreachable();
      if (own != null && result is TokenValid) _ids.refuse(own);
    }
    if (OauthToken.parse(token).isJwt) {
      final source = _ids.payloadFor(token) == null ? 'bundle' : 'payload';
      log?.call('[auth] /me → ${result.runtimeType} (client_id from $source)');
    }
    return result;
  }

  Future<TokenCheck> _ask(String token, String? clientId) async {
    try {
      final res = await _dio.get(
        'https://api-v2.soundcloud.com/me',
        queryParameters: {'client_id': clientId ?? await _ids.get()},
        options: Options(headers: {'Authorization': 'OAuth $token'}),
      );
      final id = asMap(res.data)['id'];
      return id == null ? const TokenRejected() : TokenValid('$id');
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      return code == 400 || code == 401
          ? const TokenRejected()
          : const TokenUnreachable();
    } catch (_) {
      return const TokenUnreachable();
    }
  }
}
