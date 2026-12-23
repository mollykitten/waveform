import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cache/image_cache.dart';
import '../log/talker.dart';
import 'cover_seed.dart';

/// Bytes of a cover, through the disk cache the artwork widgets use.
final coverBytesProvider = Provider<Future<Uint8List> Function(String url)>(
  (ref) => (url) async {
    final file = await waveformImageCache.getSingleFile(url);
    return file.readAsBytes();
  },
);

/// The seed of an encoded image, sampled at 32×32.
Future<CoverSeed> decodeCoverSeed(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: 32,
    targetHeight: 32,
  );
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      return coverSeed(
        data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

/// The seed of the cover at a url, or null when it cannot be read.
///
/// A result is kept for the life of the app; a failure is not, so the next
/// read tries again.
final coverSeedProvider = FutureProvider.autoDispose.family<CoverSeed?, String>(
  (ref, url) async {
    final load = ref.watch(coverBytesProvider);
    final talker = ref.watch(talkerProvider);
    // Held from the start: skipping past a track must not restart the download.
    final link = ref.keepAlive();
    try {
      return await decodeCoverSeed(await load(url));
    } catch (error) {
      link.close();
      // The query may be signed, and the error text may repeat the whole url.
      talker.warning(
        'cover colour unavailable for ${url.split('?').first} '
        '(${error.runtimeType})',
      );
      return null;
    }
  },
);
