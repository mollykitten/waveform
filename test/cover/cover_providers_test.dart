import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/core/cover/cover_providers.dart';
import 'package:waveform_app/core/cover/cover_seed.dart';
import 'package:waveform_app/core/log/talker.dart';

const _url = 'https://example.test/cover.jpg';

Future<Uint8List> _redPng() async {
  final recorder = PictureRecorder();
  Canvas(recorder).drawColor(const Color(0xffc82828), BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(64, 64);
  final data = await image.toByteData(format: ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

Talker _silentTalker() =>
    Talker(settings: TalkerSettings(useConsoleLogs: false));

ProviderContainer _container(
  Future<Uint8List> Function(String url) load, {
  Talker? talker,
}) {
  final container = ProviderContainer(
    overrides: [
      coverBytesProvider.overrideWithValue(load),
      talkerProvider.overrideWithValue(talker ?? _silentTalker()),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Gives autoDispose a chance to drop a provider nobody listens to.
Future<void> _idle() => Future<void>.delayed(const Duration(milliseconds: 50));

double _degrees(CoverSeed seed) => seed.hue * 180 / math.pi;

void main() {
  testWidgets('reads the hue of a real png', (tester) async {
    await tester.runAsync(() async {
      final seed = await decodeCoverSeed(await _redPng());
      expect(_degrees(seed), closeTo(26.77, 2));
    });
  });

  testWidgets('loads a cover once for repeated reads', (tester) async {
    await tester.runAsync(() async {
      final png = await _redPng();
      var loads = 0;
      final container = _container((_) async {
        loads++;
        return png;
      });

      final first = await container.read(coverSeedProvider(_url).future);
      await _idle();
      final second = await container.read(coverSeedProvider(_url).future);

      expect(second, first);
      expect(loads, 1);
    });
  });

  testWidgets('a cover left while loading is not loaded again', (tester) async {
    await tester.runAsync(() async {
      final png = await _redPng();
      final bytes = Completer<Uint8List>();
      var loads = 0;
      final container = _container((_) {
        loads++;
        return bytes.future;
      });

      container.listen(coverSeedProvider(_url), (_, _) {}).close();
      await _idle();
      final again = container.read(coverSeedProvider(_url).future);
      bytes.complete(png);

      expect(await again, isNotNull);
      expect(loads, 1);
    });
  });

  testWidgets('a failed load returns null and retries later', (tester) async {
    await tester.runAsync(() async {
      final png = await _redPng();
      final talker = _silentTalker();
      var loads = 0;
      final container = _container((url) async {
        if (++loads == 1) throw Exception('no network for $url');
        return png;
      }, talker: talker);
      const url = '$_url?signature=secret';

      expect(await container.read(coverSeedProvider(url).future), isNull);
      await _idle();
      final seed = await container.read(coverSeedProvider(url).future);

      expect(_degrees(seed!), closeTo(26.77, 2));
      final log = talker.history.map((e) => e.generateTextMessage()).join();
      expect(log, contains(_url));
      expect(log, isNot(contains('secret')));
    });
  });

  testWidgets('broken bytes return null', (tester) async {
    await tester.runAsync(() async {
      final container = _container((_) async => Uint8List.fromList([1, 2, 3]));

      expect(await container.read(coverSeedProvider(_url).future), isNull);
    });
  });
}
