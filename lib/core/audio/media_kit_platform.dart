import 'dart:async';

import 'package:flutter/services.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:just_audio_media_kit/mediakit_player.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';

/// The libmpv backend of just_audio on windows and linux.
///
/// Same as [JustAudioMediaKit], except that a source mpv cannot open fails its
/// load. The package only reports such an error as an event and leaves the
/// load pending, so just_audio waits forever and accepts no other source.
class MediaKitAudioPlatform extends JustAudioPlatform {
  final _players = <String, MediaKitPlayer>{};

  /// Loads libmpv and makes this the platform of every new audio player.
  /// [libmpv] overrides the path to the library.
  static void ensureInitialized({String? libmpv}) {
    JustAudioMediaKit.ensureInitialized(macOS: libmpv != null, libmpv: libmpv);
    JustAudioPlatform.instance = MediaKitAudioPlatform();
  }

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    if (_players.containsKey(request.id)) {
      throw PlatformException(
        code: 'error',
        message: 'Player ${request.id} already exists',
      );
    }
    final player = _players[request.id] = _FailingLoadPlayer(request.id);
    await player.ready();
    return player;
  }

  /// just_audio may dispose the same player more than once.
  @override
  Future<DisposePlayerResponse> disposePlayer(
    DisposePlayerRequest request,
  ) async {
    await _players.remove(request.id)?.release();
    return DisposePlayerResponse();
  }

  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(
    DisposeAllPlayersRequest request,
  ) async {
    final players = _players.values.toList();
    _players.clear();
    await Future.wait(players.map((player) => player.release()));
    return DisposeAllPlayersResponse();
  }
}

class _FailingLoadPlayer extends MediaKitPlayer {
  _FailingLoadPlayer(super.id);

  @override
  Future<LoadResponse> load(LoadRequest request) =>
      loadOrFail(() => super.load(request), playbackEventMessageStream);
}

/// Runs [load] and fails it as soon as [events] report an error, or when it
/// takes longer than [timeout].
///
/// There is no waiting for a recovery: just_audio drops the platform player on
/// the first error it sees, so the load could not finish anyway.
Future<LoadResponse> loadOrFail(
  Future<LoadResponse> Function() load,
  Stream<PlaybackEventMessage> events, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final result = Completer<LoadResponse>();
  void fail(String code, String? message) {
    if (result.isCompleted) return;
    result.completeError(
      PlatformException(code: code, message: _withoutUrls(message)),
    );
  }

  final limit = Timer(timeout, () => fail('timeout', 'Loading timed out'));
  final subscription = events.listen((event) {
    if (event.errorCode case final code?) fail('$code', event.errorMessage);
  });
  try {
    unawaited(
      load().then(
        (response) {
          if (!result.isCompleted) result.complete(response);
        },
        onError: (Object error, StackTrace stack) {
          if (!result.isCompleted) result.completeError(error, stack);
        },
      ),
    );
    return await result.future;
  } finally {
    limit.cancel();
    await subscription.cancel();
  }
}

/// Stream urls are signed, and the message ends up in the logs.
String? _withoutUrls(String? message) =>
    message?.replaceAll(RegExp(r'https?://\S+'), '<url>');
