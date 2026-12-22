import 'dart:async';
import 'dart:io';

import 'package:audio_service_mpris/metadata.dart';
import 'package:audio_service_mpris/mpris.dart';
import 'package:audio_service_platform_interface/audio_service_platform_interface.dart';
import 'package:dbus/dbus.dart';

/// Linux backend of `audio_service`: exposes the player over MPRIS.
///
/// Reuses the D-Bus object of `audio_service_mpris` but replaces its glue,
/// which publishes the artwork url `"null"` for tracks without a cover, never
/// sends `mpris:trackid` or `Seeked` and ignores `Stop` and relative `Seek`.
class MprisPlatform extends AudioServicePlatform {
  MprisPlatform({DBusClient Function()? connect})
    : _connect = connect ?? DBusClient.session;

  final DBusClient Function() _connect;

  /// The object published on the bus.
  late final MprisPlayer player = MprisPlayer();

  SetStateRequest? _last;
  bool _hasTrack = false;

  /// Throws when there is no session bus or the name cannot be taken.
  @override
  Future<void> configure(ConfigureRequest request) async {
    final client = _connect();
    final id = request.config.androidNotificationChannelId;
    try {
      await client.registerObject(player);
      final reply = await client.requestName(
        'org.mpris.MediaPlayer2.$id.instance$pid',
        flags: {DBusRequestNameFlag.doNotQueue},
      );
      if (reply != DBusRequestNameReply.primaryOwner) {
        throw StateError('mpris bus name is not available: ${reply.name}');
      }
    } catch (_) {
      await client.close();
      rethrow;
    }
  }

  @override
  void setHandlerCallbacks(AudioHandlerCallbacks callbacks) {
    player.callbacks = callbacks;
  }

  @override
  Future<void> setMediaItem(SetMediaItemRequest request) async {
    final item = request.mediaItem;
    final artist = item.artist;
    _hasTrack = true;
    player.metadata = MprisTrack(
      trackId: MprisTrack.pathFor(item.id),
      title: item.title,
      artist: artist == null ? null : [artist],
      length: item.duration,
      artUrl: item.artUri?.toString(),
    );
    final last = _last;
    if (last != null) _publishStatus(last.state.playing);
  }

  @override
  Future<void> setState(SetStateRequest request) async {
    final jumped = _jumped(_last, request);
    _last = request;
    player.position = request.state.updatePosition;
    player.isPlaying = request.state.playing;
    _publishStatus(request.state.playing);
    if (jumped) unawaited(player.emitSeeked(request.state.updatePosition));
  }

  @override
  Future<void> stopService(StopServiceRequest request) async {
    _hasTrack = false;
    player.playbackState = 'Stopped';
  }

  // Android only; the base class throws UnimplementedError.
  @override
  Future<void> setQueue(SetQueueRequest request) async {}

  @override
  Future<void> setAndroidPlaybackInfo(
    SetAndroidPlaybackInfoRequest request,
  ) async {}

  @override
  Future<void> notifyChildrenChanged(
    NotifyChildrenChangedRequest request,
  ) async {}

  void _publishStatus(bool playing) {
    if (!_hasTrack) return;
    player.playbackState = playing ? 'Playing' : 'Paused';
  }

  /// Whether the position moved in a way clients cannot extrapolate.
  bool _jumped(SetStateRequest? before, SetStateRequest after) {
    if (before == null) return false;
    final elapsed = before.state.playing
        ? after.state.updateTime.difference(before.state.updateTime)
        : Duration.zero;
    final expected = before.state.updatePosition + elapsed;
    final drift = after.state.updatePosition - expected;
    return drift.abs() > const Duration(milliseconds: 1500);
  }
}

/// MPRIS object that forwards commands straight to the audio handler.
class MprisPlayer extends OrgMprisMediaPlayer2 {
  MprisPlayer()
    : super(
        path: DBusObjectPath('/org/mpris/MediaPlayer2'),
        identity: 'Waveform',
      ) {
    metadata = MprisTrack(trackId: MprisTrack.noTrack, title: '');
  }

  AudioHandlerCallbacks? callbacks;
  bool isPlaying = false;

  @override
  Future<DBusMethodResponse> doPlay() =>
      _forward((c) => c.play(const PlayRequest()));

  @override
  Future<DBusMethodResponse> doPause() =>
      _forward((c) => c.pause(const PauseRequest()));

  @override
  Future<DBusMethodResponse> doStop() => doPause();

  @override
  Future<DBusMethodResponse> doPlayPause() => isPlaying ? doPause() : doPlay();

  @override
  Future<DBusMethodResponse> doNext() =>
      _forward((c) => c.skipToNext(const SkipToNextRequest()));

  @override
  Future<DBusMethodResponse> doPrevious() =>
      _forward((c) => c.skipToPrevious(const SkipToPreviousRequest()));

  @override
  Future<DBusMethodResponse> doSeek(int offset) {
    final target = position + Duration(microseconds: offset);
    final length = metadata.length;
    if (length != null && target > length) return doNext();
    return _seek(target.isNegative ? Duration.zero : target);
  }

  /// Ignores stale track ids and out of range positions, as the spec asks.
  @override
  Future<DBusMethodResponse> doSetPosition(String trackId, int micros) async {
    final track = metadata;
    final target = Duration(microseconds: micros);
    // The package hands over `DBusObjectPath.toString()`, not the bare path.
    final current = track is MprisTrack && trackId == track.trackId.toString();
    final length = track.length;
    final inRange = !target.isNegative && (length == null || target <= length);
    if (!current || !inRange) return DBusMethodSuccessResponse([]);
    return _seek(target);
  }

  /// The player has no MPRIS volume control; accept and ignore.
  @override
  Future<DBusMethodResponse> setVolume(double value) async =>
      DBusMethodSuccessResponse([]);

  Future<DBusMethodResponse> _seek(Duration target) =>
      _forward((c) => c.seek(SeekRequest(position: target)));

  Future<DBusMethodResponse> _forward(
    Future<void> Function(AudioHandlerCallbacks) command,
  ) async {
    final target = callbacks;
    if (target != null) await command(target);
    return DBusMethodSuccessResponse([]);
  }
}

/// [Metadata] with the mandatory `mpris:trackid` and value equality, so that
/// an unchanged track does not emit `PropertiesChanged`.
class MprisTrack extends Metadata {
  MprisTrack({
    required this.trackId,
    required super.title,
    super.artist,
    super.length,
    super.artUrl,
  });

  static final noTrack = DBusObjectPath(
    '/org/mpris/MediaPlayer2/TrackList/NoTrack',
  );

  /// Object paths allow only `[A-Za-z0-9_]` in their elements.
  static DBusObjectPath pathFor(String id) {
    final safe = id.replaceAll(RegExp('[^A-Za-z0-9_]'), '_');
    return safe.isEmpty ? noTrack : DBusObjectPath('/com/waveform/track/$safe');
  }

  final DBusObjectPath trackId;

  @override
  DBusValue toValue() {
    final base = super.toValue() as DBusDict;
    return DBusDict(DBusSignature('s'), DBusSignature('v'), {
      const DBusString('mpris:trackid'): DBusVariant(trackId),
      ...base.children,
    });
  }

  @override
  bool operator ==(Object other) =>
      other is MprisTrack && other.toValue() == toValue();

  @override
  int get hashCode => toValue().hashCode;
}
