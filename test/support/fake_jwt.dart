import 'dart:convert';

/// An unsigned JWT built at runtime, so no token-shaped literal lives in the
/// repository.
String fakeJwt({DateTime? exp, Object? clientId, String tag = 'a'}) {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return [
    part({'alg': 'none'}),
    part({
      if (exp != null) 'exp': exp.millisecondsSinceEpoch ~/ 1000,
      'client_id': ?clientId,
      'tag': tag,
    }),
    'sig',
  ].join('.');
}
