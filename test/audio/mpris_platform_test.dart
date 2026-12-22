import 'package:audio_service_platform_interface/audio_service_platform_interface.dart';
import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/audio/mpris_platform.dart';

class _Callbacks implements AudioHandlerCallbacks {
  final calls = <String>[];

  @override
  Future<void> play(PlayRequest request) async => calls.add('play');

  @override
  Future<void> pause(PauseRequest request) async => calls.add('pause');

  @override
  Future<void> skipToNext(SkipToNextRequest request) async => calls.add('next');

  @override
  Future<void> skipToPrevious(SkipToPreviousRequest request) async =>
      calls.add('previous');

  @override
  Future<void> seek(SeekRequest request) async =>
      calls.add('seek ${request.position.inSeconds}');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SetStateRequest _state({bool playing = false, int seconds = 0}) =>
    SetStateRequest(
      state: PlaybackStateMessage(
        processingState: AudioProcessingStateMessage.ready,
        playing: playing,
        updatePosition: Duration(seconds: seconds),
        updateTime: DateTime(2026),
      ),
    );

SetMediaItemRequest _item({Uri? art}) => SetMediaItemRequest(
  mediaItem: MediaItemMessage(
    id: '42',
    title: 'Title',
    artist: 'Artist',
    duration: const Duration(seconds: 100),
    artUri: art,
  ),
);

Future<Map<String, DBusValue>> _properties(MprisPlatform platform) async {
  final reply = await platform.player.getAllProperties(
    'org.mpris.MediaPlayer2.Player',
  );
  return reply.returnValues.single.asStringVariantDict();
}

Future<Map<String, DBusValue>> _metadata(MprisPlatform platform) async =>
    (await _properties(platform))['Metadata']!.asStringVariantDict();

Future<String> _status(MprisPlatform platform) async =>
    (await _properties(platform))['PlaybackStatus']!.asString();

Future<void> _call(
  MprisPlatform platform,
  String name, [
  List<DBusValue> values = const [],
]) => platform.player.handleMethodCall(
  DBusMethodCall(
    sender: ':1.1',
    interface: 'org.mpris.MediaPlayer2.Player',
    name: name,
    values: values,
  ),
);

void main() {
  late MprisPlatform platform;
  late _Callbacks callbacks;

  setUp(() {
    callbacks = _Callbacks();
    platform = MprisPlatform()..setHandlerCallbacks(callbacks);
  });

  test('publishes title, artist, art url, length and track id', () async {
    await platform.setMediaItem(
      _item(art: Uri.parse('https://example.com/a.jpg')),
    );

    final metadata = await _metadata(platform);
    expect(metadata['xesam:title']!.asString(), 'Title');
    expect(metadata['xesam:artist']!.asStringArray(), ['Artist']);
    expect(metadata['mpris:artUrl']!.asString(), 'https://example.com/a.jpg');
    expect(metadata['mpris:length']!.asInt64(), 100000000);
    expect(
      metadata['mpris:trackid']!.asObjectPath().value,
      '/com/waveform/track/42',
    );
  });

  test('omits the art url for a track without a cover', () async {
    await platform.setMediaItem(_item());

    expect(await _metadata(platform), isNot(contains('mpris:artUrl')));
  });

  test('is stopped until there is a track, then follows state', () async {
    await platform.setState(_state());
    expect(await _status(platform), 'Stopped');

    await platform.setMediaItem(_item());
    expect(await _status(platform), 'Paused');

    await platform.setState(_state(playing: true));
    expect(await _status(platform), 'Playing');

    await platform.stopService(const StopServiceRequest());
    expect(await _status(platform), 'Stopped');
  });

  test('play, pause, next and previous reach the handler', () async {
    await _call(platform, 'PlayPause');
    await platform.setState(_state(playing: true));
    await _call(platform, 'PlayPause');
    await _call(platform, 'Stop');
    await _call(platform, 'Next');
    await _call(platform, 'Previous');

    expect(callbacks.calls, ['play', 'pause', 'pause', 'next', 'previous']);
  });

  test('seek is relative and set position checks the track', () async {
    await platform.setMediaItem(_item());
    await platform.setState(_state(seconds: 10));
    final id = DBusObjectPath('/com/waveform/track/42');

    await _call(platform, 'Seek', [const DBusInt64(5000000)]);
    await _call(platform, 'Seek', [const DBusInt64(-60000000)]);
    await _call(platform, 'Seek', [const DBusInt64(200000000)]);
    await _call(platform, 'SetPosition', [id, const DBusInt64(30000000)]);
    await _call(platform, 'SetPosition', [id, const DBusInt64(900000000)]);
    await _call(platform, 'SetPosition', [
      DBusObjectPath('/com/waveform/track/420'),
      const DBusInt64(30000000),
    ]);

    expect(callbacks.calls, ['seek 15', 'seek 0', 'next', 'seek 30']);
  });
}
