import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/client_id_resolver.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/dto/track_dto.dart';
import 'package:waveform_app/core/api/mappers.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/audio/soundcloud_web_player.dart';
import 'package:waveform_app/core/drm/drm_stream_service.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/models/track.dart';

import '../support/fake_audio_engine.dart';
import '../support/stub_liked_tracks.dart';

/// DRM-сервис, который не дешифрует, а сразу отдаёт [uri] (или null —
/// «DRM недоступен»).
class _FakeDrm extends DrmStreamService {
  _FakeDrm(this.uri) : super(ids: ClientIdResolver(Dio()));

  final String? uri;
  Track? prepared;

  @override
  Future<String?> prepare(Track track) async {
    prepared = track;
    return uri;
  }
}

Track _goPlus({String id = 'g1', String title = 'G', String? link}) => Track(
  permalinkUrl: link,
  id: id,
  title: title,
  artist: 'A',
  durationMs: 100000,
  likes: 0,
  reposts: 0,
  plays: 0,
  waveform: const <double>[],
  // GO+: незашифрованных кандидатов нет вообще, только ctr-поток.
  drmStreamCandidates: const ['https://x/stream/ctr-encrypted-hls'],
);

ProviderContainer harness(
  FakeAudioEngine engine,
  DrmStreamService drm, {
  bool mockApi = false,
}) => ProviderContainer(
  overrides: [
    audioEngineProvider.overrideWithValue(engine),
    likedTracksProvider.overrideWith(StubLikedTracks.new),
    drmStreamServiceProvider.overrideWithValue(drm),
    if (mockApi)
      soundcloudApiProvider.overrideWith((ref) => const MockSoundcloudApi()),
  ],
);

void main() {
  _webTests();
  Track mapped({String? policy, bool snippedDrm = false}) => TrackDto.fromJson({
    'id': 99,
    'title': 'mixed',
    'duration': 30000,
    'full_duration': 200000,
    'policy': policy,
    'user': {'id': 1, 'username': 'artist'},
    'media': {
      'transcodings': [
        {
          'url': 'https://x/preview',
          'snipped': true,
          'format': {'protocol': 'hls'},
        },
        {
          'url': 'https://x/drm',
          'snipped': snippedDrm,
          'format': {'protocol': 'ctr-encrypted-hls'},
        },
      ],
    },
  }).toDomain();

  test('full DRM with a plain preview loads the prepared full file', () async {
    final engine = FakeAudioEngine();
    final drm = _FakeDrm('file:///tmp/full.mp3');
    final c = harness(engine, drm);
    addTearDown(c.dispose);
    c.read(playerControllerProvider.notifier).play(mapped());
    await pumpEventQueue();
    expect(drm.prepared?.id, '99');
    expect(engine.lastLoadedUrl, 'file:///tmp/full.mp3');
    expect(c.read(playerControllerProvider).unplayable, isNull);
  });

  for (final track in [mapped(policy: 'BLOCK'), mapped(snippedDrm: true)]) {
    test(
      'unavailable mapped source never starts DRM (${track.blocked})',
      () async {
        final engine = FakeAudioEngine();
        final drm = _FakeDrm('file:///tmp/should-not-play.mp3');
        final c = harness(engine, drm);
        addTearDown(c.dispose);
        c.read(playerControllerProvider.notifier).play(track);
        await pumpEventQueue();
        expect(drm.prepared, isNull);
        expect(engine.lastLoadedUrl, isNull);
        expect(c.read(playerControllerProvider).unplayable?.title, 'mixed');
      },
    );
  }

  test(
    'blocked domain track with DRM candidates is neither loaded nor preloaded',
    () async {
      final blocked = Track(
        id: 'blocked',
        title: 'blocked',
        artist: 'A',
        durationMs: 100000,
        likes: 0,
        reposts: 0,
        plays: 0,
        waveform: const [],
        blocked: true,
        drmStreamCandidates: const ['https://x/drm'],
      );
      final engine = FakeAudioEngine();
      final drm = _FakeDrm('file:///tmp/full.mp3');
      final c = harness(engine, drm);
      addTearDown(c.dispose);
      final player = c.read(playerControllerProvider.notifier);
      player.play(blocked);
      await pumpEventQueue();
      expect(drm.prepared, isNull);
      expect(engine.lastLoadedUrl, isNull);
      player.play(_goPlus(), queue: [_goPlus(), blocked]);
      await pumpEventQueue();
      expect(drm.prepared?.id, 'g1');
      expect(engine.lastPreloadUrl, isNull);
    },
  );

  test(
    'GO+ без plaintext-кандидатов — играет дешифрованный файл из сервиса',
    () async {
      final engine = FakeAudioEngine();
      final drm = _FakeDrm('file:///tmp/g1.mp3');
      final c = harness(engine, drm);
      addTearDown(c.dispose);

      c.read(playerControllerProvider.notifier).play(_goPlus());
      await pumpEventQueue();

      expect(drm.prepared?.id, 'g1');
      expect(engine.lastLoadedUrl, 'file:///tmp/g1.mp3');
      expect(c.read(playerControllerProvider).unplayable, isNull);
    },
  );

  test('DRM недоступен (null) — трек помечен непроигрываемым', () async {
    final engine = FakeAudioEngine();
    final c = harness(engine, _FakeDrm(null));
    addTearDown(c.dispose);

    c.read(playerControllerProvider.notifier).play(_goPlus());
    await pumpEventQueue();

    expect(engine.lastLoadedUrl, isNull);
    expect(c.read(playerControllerProvider).unplayable?.title, 'G');
  });

  test('plaintext-кандидаты исчерпаны — фолбэк в DRM', () async {
    final engine = FakeAudioEngine();
    final drm = _FakeDrm('file:///tmp/x.mp3');
    // Мок-апи: резолв кандидата мгновенно даёт null («протух») — очередь на
    // DRM-фолбэк детерминирована, без живых сетевых await'ов.
    final c = harness(engine, drm, mockApi: true);
    addTearDown(c.dispose);

    final t = Track(
      id: 'p1',
      title: 'P',
      artist: 'A',
      durationMs: 1000,
      likes: 0,
      reposts: 0,
      plays: 0,
      waveform: const <double>[],
      streamCandidates: const ['https://x/hls'],
      drmStreamCandidates: const ['https://x/ctr'],
    );
    c.read(playerControllerProvider.notifier).play(t);
    await pumpEventQueue();

    expect(drm.prepared?.id, 'p1');
    expect(engine.lastLoadedUrl, 'file:///tmp/x.mp3');
    expect(c.read(playerControllerProvider).unplayable, isNull);
  });
}

class _FakeWeb extends SoundcloudWebPlayer {
  String? page;
  int seeks = 0;
  bool paused = false;
  int stops = 0;
  @override
  Future<bool> play(String page, {Duration start = Duration.zero}) async {
    this.page = page;
    return true;
  }

  @override
  Future<void> pause() async => paused = true;
  @override
  Future<void> stop() async {
    stops++;
    paused = true;
  }

  @override
  Future<void> resume() async => paused = false;
  @override
  Future<void> seek(Duration position) async => seeks++;
  @override
  Future<void> setVolume(double volume) async {}
  @override
  void dispose() {}
}

void _webTests() {
  test(
    'official web player plays protected track without the audio engine',
    () async {
      final engine = FakeAudioEngine();
      final web = _FakeWeb();
      final c = ProviderContainer(
        overrides: [
          audioEngineProvider.overrideWithValue(engine),
          likedTracksProvider.overrideWith(StubLikedTracks.new),
          drmStreamServiceProvider.overrideWithValue(_FakeDrm(null)),
          protectedWebPlayerProvider.overrideWithValue(web),
        ],
      );
      addTearDown(c.dispose);
      final player = c.read(playerControllerProvider.notifier);
      player.play(_goPlus(link: 'https://soundcloud.com/clarion/cover-me'));
      await pumpEventQueue();
      expect(web.page, 'https://soundcloud.com/clarion/cover-me');
      expect(engine.lastLoadedUrl, isNull);
      expect(engine.stops, greaterThan(0));
      expect(c.read(playerControllerProvider).unplayable, isNull);
      web.onEvent?.call((event: 'progress', pos: 1200));
      await pumpEventQueue();
      expect(c.read(playerControllerProvider).position.inMilliseconds, 1200);
      web.onEvent?.call((event: 'finish', pos: 100000));
      await pumpEventQueue();
      expect(c.read(playerControllerProvider).isPlaying, isFalse);
      expect(web.paused, isTrue);
      expect(web.seeks, greaterThan(0));
    },
  );
}
