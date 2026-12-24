import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:talker_dio_logger/talker_dio_logger.dart';

import '../log/talker.dart';
import 'genius.dart';
import 'lrclib_client.dart';
import 'lyrics.dart';
import 'mock_lyrics.dart';

export 'genius.dart' show searchWords;
export 'lyrics_key.dart';

final lyricsSourceProvider = Provider<LyricsSource>((ref) {
  if (const bool.fromEnvironment('MOCK')) return const MockLyrics();
  return LrclibLyrics(_client(ref));
});

/// A client of its own: nothing meant for SoundCloud may reach these services.
Dio _client(Ref ref) {
  final dio = Dio();
  dio.interceptors.add(
    TalkerDioLogger(
      talker: ref.watch(talkerProvider),
      settings: const TalkerDioLoggerSettings(
        printRequestData: false,
        printResponseData: false,
        printResponseMessage: false,
        printErrorData: false,
      ),
    ),
  );
  ref.onDispose(dio.close);
  return dio;
}

/// Kept until the app closes; a failed lookup is not retried on its own.
final lyricsProvider = FutureProvider.family<Lyrics?, LyricsKey>((
  ref,
  key,
) async {
  final source = ref.watch(lyricsSourceProvider);
  final talker = ref.watch(talkerProvider);
  try {
    return await source.find(key);
  } catch (error, stack) {
    talker.warning('lyrics lookup failed', error, stack);
    rethrow;
  }
}, retry: (_, _) => null);

final geniusPagesProvider = Provider<GeniusPages>(
  (ref) => GeniusPages(
    _client(ref),
    token: const bool.fromEnvironment('MOCK') ? '' : geniusAccessToken,
  ),
);

/// The Genius page of a track, or null when it is unknown.
final geniusPageProvider = FutureProvider.family<Uri?, LyricsKey>((
  ref,
  key,
) async {
  final pages = ref.watch(geniusPagesProvider);
  final talker = ref.watch(talkerProvider);
  try {
    return await pages.find(key);
  } catch (error, stack) {
    talker.warning('genius lookup failed', error, stack);
    rethrow;
  }
}, retry: (_, _) => null);

/// The words from Genius, or null when it doesn't have the track. One search
/// and one page for a track, kept until the app closes.
final geniusLyricsProvider = FutureProvider.family<Lyrics?, LyricsKey>((
  ref,
  key,
) async {
  final pages = ref.watch(geniusPagesProvider);
  final talker = ref.watch(talkerProvider);
  final page = await ref.watch(geniusPageProvider(key).future);
  if (page == null) return null;
  try {
    return await pages.read(page);
  } catch (error, stack) {
    talker.warning('genius page not read', error, stack);
    rethrow;
  }
}, retry: (_, _) => null);
