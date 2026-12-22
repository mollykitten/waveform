import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/oauth_token.dart';
import 'package:waveform_app/core/api/token_verifier.dart';
import 'package:waveform_app/core/api/webview_login.dart';

import '../support/fake_jwt.dart';

SessionCookie cookie(
  String value, {
  String name = 'oauth_token',
  String domain = '.soundcloud.com',
}) => (name: name, value: value, domain: domain);

void main() {
  group('OauthToken', () {
    test('reads exp and client_id of a JWT', () {
      final exp = DateTime.fromMillisecondsSinceEpoch(2000000000000);
      final token = OauthToken.parse(
        fakeJwt(exp: exp, clientId: 'FakeClientId1234'),
      );
      expect(token.isJwt, isTrue);
      expect(token.expiresAt, exp);
      expect(token.clientId, 'FakeClientId1234');
    });

    test('a legacy token carries nothing', () {
      final token = OauthToken.parse('2-123-456-abc');
      expect(token.isJwt, isFalse);
      expect(token.expiresAt, isNull);
      expect(token.clientId, isNull);
    });

    test('broken tokens never throw', () {
      for (final raw in [null, '', 'eyJ', 'eyJ.%%%.x', 'eyJh.eyJ.x', 'a.b.c']) {
        final token = OauthToken.parse(raw);
        expect(token.expiresAt, isNull, reason: '$raw');
        expect(token.clientId, isNull, reason: '$raw');
      }
    });

    test('a client_id that could alter the URL is ignored', () {
      for (final bad in ['x&foo=1&bar=2', 'a b c d e f', 42]) {
        expect(OauthToken.parse(fakeJwt(clientId: bad)).clientId, isNull);
      }
    });

    test('a pasted value loses the OAuth prefix and spaces', () {
      expect(OauthToken.normalizePasted('  OAuth 2-abc \n'), '2-abc');
      expect(OauthToken.normalizePasted('oauth   eyJx.y.z'), 'eyJx.y.z');
      expect(OauthToken.looksPasteable('2-abc'), isTrue);
      expect(OauthToken.looksPasteable('eyJx.y.z'), isTrue);
      expect(OauthToken.looksPasteable('hello'), isFalse);
    });
  });

  group('oauthTokenCandidates', () {
    test('keeps every soundcloud oauth_token once, percent-decoded', () {
      final found = oauthTokenCandidates([
        cookie('guest'),
        cookie('2-user%2Dx', domain: 'soundcloud.com'),
        cookie('guest', domain: 'api.soundcloud.com'),
        cookie('evil', domain: 'soundcloud.evil.com'),
        cookie('refresh', name: 'oauth_refresh_token'),
        cookie(''),
      ]);
      expect(found, ['guest', '2-user-x']);
    });

    test('tolerates the trailing NUL WebView2 used to send', () {
      final found = oauthTokenCandidates([
        cookie(
          '2-abc\u0000',
          name: 'oauth_token\u0000',
          domain: '.soundcloud.com\u0000',
        ),
      ]);
      expect(found, ['2-abc']);
    });
  });

  group('TokenCapture', () {
    TokenCapture capture(
      List<SessionCookie> Function() cookies,
      TokenCheck Function(String) answer,
      List<String> asked,
    ) => TokenCapture(
      cookies: () async => cookies(),
      check: (token) async {
        asked.add(token);
        return answer(token);
      },
    );

    test('finds the user token among several cookies', () async {
      final asked = <String>[];
      final c = capture(
        () => [cookie('guest'), cookie('user', domain: 'soundcloud.com')],
        (t) => t == 'user' ? const TokenValid('7') : const TokenRejected(),
        asked,
      );
      expect(await c.poll(), (token: 'user', userId: '7'));
      expect(asked, ['guest', 'user']);
    });

    test('a refused candidate is not asked twice', () async {
      final asked = <String>[];
      final c = capture(
        () => [cookie('guest')],
        (_) => const TokenRejected(),
        asked,
      );
      await c.poll();
      await c.poll();
      expect(asked, ['guest']);
    });

    test('a network failure is asked again', () async {
      final asked = <String>[];
      var online = false;
      final c = capture(
        () => [cookie('user')],
        (_) => online ? const TokenValid('7') : const TokenUnreachable(),
        asked,
      );
      expect(await c.poll(), isNull);
      online = true;
      expect((await c.poll())?.userId, '7');
      expect(asked, ['user', 'user']);
    });

    test('polls do not overlap', () async {
      final asked = <String>[];
      final c = capture(
        () => [cookie('user')],
        (_) => const TokenValid('7'),
        asked,
      );
      final results = await Future.wait([c.poll(), c.poll()]);
      expect(results.where((r) => r != null), hasLength(1));
      expect(asked, ['user']);
    });
  });
}
