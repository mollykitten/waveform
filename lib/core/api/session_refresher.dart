import 'dart:async';

import 'package:talker_flutter/talker_flutter.dart';

import 'oauth_token.dart';
import 'token_verifier.dart';

/// Outcome of asking the web session for a new token.
sealed class TokenExchange {
  const TokenExchange();
}

/// A new token, already confirmed by `/me`.
class ExchangedToken extends TokenExchange {
  const ExchangedToken(this.token, this.userId);
  final String token;
  final String userId;
}

/// The web session cannot give this account a new token.
class ExchangeRejected extends TokenExchange {
  const ExchangeRejected();
}

/// `refresh-token` answered 403 even after the page was reloaded. That is what
/// a web session without a refresh cookie may get, and also what a bot filter
/// gets, so it expires the session only when `/me` refuses the old token too.
class ExchangeForbidden extends TokenExchange {
  const ExchangeForbidden();
}

/// Could not find out (network, DataDome, webview): the session stays.
class ExchangeUnavailable extends TokenExchange {
  const ExchangeUnavailable();
}

/// What became of the session after a 401.
enum Recovery {
  /// The token is different now: repeat the request once.
  rotated,

  /// The token itself is fine; the 401 was about that one request.
  stillValid,

  /// Dead and cannot be renewed: the user has to sign in again.
  expired,

  /// Could not tell; nothing changes and a later request may try again.
  unavailable,
}

/// Stores the token from an exchange; false when it may not be applied.
typedef RotationCommit = bool Function(String token, String userId);

/// Keeps a short-lived token alive: ahead of `exp`, and after a 401. All
/// callers share one run at a time, and nothing here loops on a failure.
class SessionRefresher {
  SessionRefresher({
    required String? Function() currentToken,
    required bool Function() isExpired,
    required Future<TokenCheck> Function(String token) check,
    required Future<TokenExchange> Function(String current) exchange,
    required RotationCommit Function() beginRotation,
    required void Function(String token) markExpired,
    required Talker log,
    DateTime Function() now = DateTime.now,
  }) : _currentToken = currentToken,
       _isExpired = isExpired,
       _check = check,
       _exchange = exchange,
       _beginRotation = beginRotation,
       _markExpired = markExpired,
       _log = log,
       _now = now;

  /// How long before `exp` the token is renewed.
  static const lead = Duration(minutes: 2);

  /// Shortest pause between two attempts that did not come from the start.
  static const cooldown = Duration(seconds: 30);

  /// A Dart timer stands still while the computer sleeps, so a long wait is
  /// split and the wall clock is looked at again after each piece.
  static const tick = Duration(seconds: 30);
  static const _maxBackoff = Duration(minutes: 10);
  static const _staleAfterRotation = Duration(minutes: 5);

  final String? Function() _currentToken;
  final bool Function() _isExpired;
  final Future<TokenCheck> Function(String) _check;
  final Future<TokenExchange> Function(String) _exchange;
  final RotationCommit Function() _beginRotation;
  final void Function(String) _markExpired;
  final Talker _log;
  final DateTime Function() _now;

  Future<Recovery>? _running;
  Timer? _timer;
  DateTime? _dueAt;
  Duration _backoff = cooldown;
  DateTime? _blockedUntil;
  Recovery? _blockedWith;

  /// The last run could not reach a new token, though it may exist.
  bool _exchangeFailed = false;
  bool _disposed = false;

  /// Called after a personal request sent with [usedToken] got a 401.
  Future<Recovery> recover(String usedToken) async {
    if (_disposed) return Recovery.unavailable;
    if (_isExpired()) return Recovery.expired;
    final current = _currentToken();
    if (current == null) return Recovery.unavailable;
    if (current != usedToken) return Recovery.rotated;
    return _join(confirmFirst: true, reason: '401');
  }

  /// Plans the next renewal; a token without `exp` needs none.
  void arm({bool afterRotation = false}) {
    _timer?.cancel();
    if (_disposed || _isExpired()) return;
    final token = _currentToken();
    final expiresAt = OauthToken.parse(token).expiresAt;
    if (expiresAt == null) {
      _log.info(
        '[session] ${OauthToken.describe(token, _now())}: no renewal planned',
      );
      return;
    }
    var wait = expiresAt.difference(_now()) - lead;
    if (!afterRotation) {
      if (wait.isNegative) wait = Duration.zero;
    } else if (wait <= Duration.zero) {
      // A brand-new token that already looks stale means the local clock is
      // off; do not renew in a tight loop, a 401 still covers real expiry.
      wait = _staleAfterRotation;
    } else if (wait < cooldown) {
      wait = cooldown;
    }
    _log.info(
      '[session] ${OauthToken.describe(token, _now())}: '
      'renewal in ${wait.inSeconds}s',
    );
    final expired = !expiresAt.isAfter(_now());
    _schedule(wait, expired ? 'expired token' : 'before exp');
  }

  void _schedule(Duration wait, String reason) {
    _dueAt = _now().add(wait);
    _wait(reason);
  }

  void _wait(String reason) {
    _timer?.cancel();
    final left = _dueAt!.difference(_now());
    final piece = left > tick ? tick : left;
    _timer = Timer(piece.isNegative ? Duration.zero : piece, () {
      final late = _now().difference(_dueAt!);
      if (late.isNegative) return _wait(reason);
      unawaited(_renewAhead(late > tick ? '$reason, after sleep' : reason));
    });
  }

  Future<void> _renewAhead(String reason) async {
    final result = await _join(confirmFirst: false, reason: reason);
    if (_disposed) return;
    // A rotation has planned the next one already.
    if (result == Recovery.rotated || result == Recovery.expired) return;
    final expiresAt = OauthToken.parse(_currentToken()).expiresAt;
    if (expiresAt == null) return;
    // Look again once it has really run out, or later with a growing pause.
    final untilDead = expiresAt.difference(_now()) + const Duration(seconds: 5);
    // A token the server still takes and the web session will not renew can
    // wait until it has run out; a failed attempt is repeated sooner.
    final canWait = result == Recovery.stillValid && !_exchangeFailed;
    final wait = canWait && untilDead > _backoff ? untilDead : _backoff;
    _backoff = _backoff * 2 > _maxBackoff ? _maxBackoff : _backoff * 2;
    _schedule(wait, 'retry');
  }

  Future<Recovery> _join({required bool confirmFirst, required String reason}) {
    final running = _running;
    if (running != null) return running;
    // The cooldown is for bursts of 401; the timer paces itself.
    final blockedUntil = _blockedUntil;
    if (confirmFirst && blockedUntil != null && _now().isBefore(blockedUntil)) {
      return Future.value(_blockedWith);
    }
    _log.info(
      '[session] renewal check (reason: $reason, '
      '${OauthToken.describe(_currentToken(), _now())})',
    );
    final run = _run(confirmFirst).then(_remember);
    _running = run;
    return run.whenComplete(() => _running = null);
  }

  Recovery _remember(Recovery result) {
    final repeatable =
        result == Recovery.unavailable || result == Recovery.stillValid;
    _blockedUntil = repeatable ? _now().add(cooldown) : null;
    _blockedWith = repeatable ? result : null;
    if (result == Recovery.rotated) _backoff = cooldown;
    _log.info('[session] renewal finished: ${result.name}');
    return result;
  }

  Future<Recovery> _run(bool confirmFirst) async {
    _exchangeFailed = false;
    try {
      final current = _currentToken();
      if (current == null) return Recovery.unavailable;
      final commit = _beginRotation();
      if (confirmFirst) {
        final now = await _check(current);
        if (now is TokenValid) return Recovery.stillValid;
        if (now is TokenUnreachable) return Recovery.unavailable;
      }
      final exchanged = await _exchange(current);
      if (_disposed) return Recovery.unavailable;
      if (exchanged is ExchangedToken) {
        if (!commit(exchanged.token, exchanged.userId)) {
          _log.warning('[session] rotation refused: account state changed');
          return Recovery.unavailable;
        }
        _log.info(
          '[session] rotated to '
          '${OauthToken.describe(exchanged.token, _now())}',
        );
        arm(afterRotation: true);
        return Recovery.rotated;
      }
      _exchangeFailed = exchanged is! ExchangeRejected;
      // Only the server may declare the old token dead.
      final old = await _check(current);
      if (_disposed || _currentToken() != current) return Recovery.unavailable;
      if (old is TokenValid) return Recovery.stillValid;
      if (old is TokenUnreachable || exchanged is ExchangeUnavailable) {
        return Recovery.unavailable;
      }
      _markExpired(current);
      return Recovery.expired;
    } catch (e) {
      _log.warning('[session] renewal failed: ${e.runtimeType}');
      return Recovery.unavailable;
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
  }
}
