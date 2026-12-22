import 'dart:convert';

/// What the app needs to know about a SoundCloud user token. Two kinds are in
/// the wild: non-expiring legacy `2-…` tokens and short-lived JWTs.
///
/// Parsing never throws: a broken token is just an opaque one.
class OauthToken {
  const OauthToken._({required this.isJwt, this.expiresAt, this.clientId});

  factory OauthToken.parse(String? raw) {
    final parts = (raw ?? '').split('.');
    if (parts.length != 3 || !parts.first.startsWith('eyJ')) {
      return const OauthToken._(isJwt: false);
    }
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map) return const OauthToken._(isJwt: true);
      final exp = payload['exp'];
      final cid = payload['client_id'];
      return OauthToken._(
        isJwt: true,
        expiresAt: exp is num && exp > 0 && exp < 1e11
            ? DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000)
            : null,
        // Goes into a URL, so only a plain id is accepted.
        clientId: cid is String && _clientIdShape.hasMatch(cid) ? cid : null,
      );
    } catch (_) {
      return const OauthToken._(isJwt: true);
    }
  }

  static final _clientIdShape = RegExp(r'^[0-9A-Za-z_-]{8,128}$');
  static final _prefix = RegExp(r'^oauth\s+', caseSensitive: false);

  final bool isJwt;

  /// What a log may say about [raw]: its kind and time left, never a part of
  /// the value.
  static String describe(String? raw, DateTime now) {
    final token = OauthToken.parse(raw);
    if (!token.isJwt) {
      return (raw ?? '').startsWith('2-') ? 'legacy token' : 'unknown token';
    }
    final expiresAt = token.expiresAt;
    return expiresAt == null
        ? 'JWT without exp'
        : 'JWT, expires in ${expiresAt.difference(now).inSeconds}s';
  }

  /// Only used to plan a refresh; the server alone says a token is dead.
  final DateTime? expiresAt;

  /// The app id the token was issued to; personal requests must use it.
  final String? clientId;

  /// Cleans up a hand-pasted value.
  static String normalizePasted(String input) =>
      input.trim().replaceFirst(_prefix, '').trim();

  /// Whether a pasted value has the shape of a user token.
  static bool looksPasteable(String token) =>
      token.startsWith('2-') || token.startsWith('eyJ');
}

/// A personal request was not sent because the session is known to be dead.
class SessionExpiredException implements Exception {
  const SessionExpiredException();

  @override
  String toString() => 'SoundCloud session expired';
}
