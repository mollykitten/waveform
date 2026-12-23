import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/core/api/client_id_resolver.dart';
import 'package:waveform_app/core/api/http_soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';

/// Canned api-v2 answers. A route is matched by `path?query` (without
/// client_id) first, then by path alone. An `int` body is an error status, a
/// missing route answers 404. A function is asked at every request and may
/// throw, as when there is no connection.
class FakeHttp implements HttpClientAdapter {
  FakeHttp(this.routes);

  final Map<String, Object?> routes;
  final requests = <Uri>[];

  Iterable<String> get paths => requests.map((u) => u.path);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? stream,
    Future<void>? cancelFuture,
  ) async {
    final uri = options.uri;
    requests.add(uri);
    final query = [
      for (final e in uri.queryParameters.entries)
        if (e.key != 'client_id') '${e.key}=${e.value}',
    ].join('&');
    final full = '${uri.path}?$query';
    final route = routes.containsKey(full) ? routes[full] : routes[uri.path];
    final body = route is Object? Function() ? route() : route;
    final missing = !routes.containsKey(full) && !routes.containsKey(uri.path);
    final status = missing ? 404 : (body is int ? body : 200);
    return ResponseBody.fromString(
      jsonEncode(status == 200 ? body : const <String, Object?>{}),
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Ids extends ClientIdResolver {
  _Ids() : super(Dio());

  @override
  Future<String> get() async => 'cid';
}

HttpSoundcloudApi fakeApi(FakeHttp http, {bool authed = false}) =>
    HttpSoundcloudApi(
      Dio()..httpClientAdapter = http,
      _Ids(),
      auth: SoundcloudAuth(clientId: 'cid', userToken: authed ? 'tok' : null),
      talker: TalkerFlutter.init(),
    );

Map<String, Object?> userJson(int id, {String? description}) => {
  'id': id,
  'username': 'user $id',
  'permalink': 'user$id',
  'description': ?description,
};

Map<String, Object?> trackJson(int id) => {
  'id': id,
  'title': 't$id',
  'duration': 1000,
  'user': userJson(1),
};

Map<String, Object?> playlistJson(int id, {bool isAlbum = false}) => {
  'id': id,
  'title': 'set $id',
  'is_album': isAlbum,
  'user': userJson(1),
};

Map<String, Object?> collectionOf(Iterable<Object?> items, {String? next}) => {
  'collection': items.toList(),
  'next_href': ?next,
};
