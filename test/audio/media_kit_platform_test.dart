import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:waveform_app/core/audio/media_kit_platform.dart';

PlaybackEventMessage _event(ProcessingStateMessage state, {String? error}) =>
    PlaybackEventMessage(
      processingState: state,
      updateTime: DateTime(2026),
      updatePosition: Duration.zero,
      bufferedPosition: Duration.zero,
      duration: null,
      icyMetadata: null,
      currentIndex: 0,
      androidAudioSessionId: null,
      errorCode: error == null ? null : 1,
      errorMessage: error,
    );

/// One second of 8 kHz mono silence.
Uint8List _wav() {
  const samples = 8000;
  final data = ByteData(44 + samples * 2);
  void text(int offset, String value) {
    for (var i = 0; i < value.length; i++) {
      data.setUint8(offset + i, value.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, 36 + samples * 2, Endian.little);
  text(8, 'WAVEfmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, 8000, Endian.little)
    ..setUint32(28, 16000, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, samples * 2, Endian.little);
  return data.buffer.asUint8List();
}

void main() {
  late StreamController<PlaybackEventMessage> events;

  setUp(() => events = StreamController.broadcast());
  tearDown(() => events.close());

  Future<LoadResponse> neverLoads() {
    events.add(_event(ProcessingStateMessage.loading));
    return Completer<LoadResponse>().future;
  }

  group('loadOrFail', () {
    test('an error fails a load that never completes', () async {
      final load = loadOrFail(neverLoads, events.stream);
      final failure = expectLater(
        load,
        throwsA(
          isA<PlatformException>()
              .having((e) => e.code, 'code', '1')
              .having((e) => e.message, 'message', 'Failed to open <url>'),
        ),
      );
      events.add(
        _event(
          ProcessingStateMessage.idle,
          error: 'Failed to open https://cdn.example/a.m3u8?Signature=s.',
        ),
      );
      await failure;
    });

    test('a load that stays silent times out', () async {
      await expectLater(
        loadOrFail(
          neverLoads,
          events.stream,
          timeout: const Duration(milliseconds: 20),
        ),
        throwsA(
          isA<PlatformException>().having((e) => e.code, 'code', 'timeout'),
        ),
      );
    });

    test('an error of the load itself is passed on', () async {
      await expectLater(
        loadOrFail(() async => throw StateError('x'), events.stream),
        throwsStateError,
      );
    });
  });

  // Needs a real library: WAVEFORM_LIBMPV=/path/to/libmpv flutter test ...
  final libmpv = Platform.environment['WAVEFORM_LIBMPV'];
  group(
    'with libmpv',
    skip: libmpv == null ? 'WAVEFORM_LIBMPV not set' : null,
    () {
      late HttpServer server;
      late String base;

      setUpAll(() async {
        TestWidgetsFlutterBinding.ensureInitialized();
        HttpOverrides.global = null;
        MediaKitAudioPlatform.ensureInitialized(libmpv: libmpv);
        server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        base = 'http://127.0.0.1:${server.port}';
        server.listen((request) async {
          final response = request.response;
          switch (request.uri.path) {
            case '/good.wav':
              // without a length mpv guesses the duration from what it has read
              final wav = _wav();
              response
                ..contentLength = wav.length
                ..add(wav);
            case '/broken.mp4':
              response.add(List.filled(4096, 7));
            default:
              response.statusCode = HttpStatus.notFound;
          }
          await response.close();
        });
      });
      tearDownAll(() => server.close(force: true));

      for (final path in ['broken.mp4', 'missing.mp4']) {
        test('$path fails to load, then the player takes a good one', () async {
          final player = AudioPlayer(
            handleInterruptions: false,
            androidApplyAudioAttributes: false,
          );
          const limit = Duration(seconds: 15);
          // twice: the first load also activates the platform player
          for (var i = 0; i < 2; i++) {
            await expectLater(
              player.setUrl('$base/$path').timeout(limit),
              throwsA(isA<PlayerException>()),
            );
          }
          await player.setUrl('$base/good.wav').timeout(limit);
          // mpv may report the length only after the load
          final duration = await player.durationStream
              .firstWhere((length) => (length ?? Duration.zero) > Duration.zero)
              .timeout(limit);
          expect(duration?.inMilliseconds, closeTo(1000, 100));
          await player.dispose();
        });
      }
    },
  );
}
