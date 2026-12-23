import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/core/recommendations/providers.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/features/recommendations/recommendations_screen.dart';
import 'package:waveform_app/shared/widgets/track_row.dart';

import '../support/fake_audio_engine.dart';
import '../support/stub_liked_tracks.dart';
import 'support.dart';
import 'visual_test_fonts.dart';

class _PlaybackSpy extends PlayerController {
  _PlaybackSpy(this.current);
  final Track current;
  int toggles = 0;
  List<Track> _upcoming = [realTrack('next')];
  List<Track>? playedQueue;
  double? soughtFraction;
  void publishUpcoming(List<Track> tracks) {
    _upcoming = tracks;
    state = state.copyWith(queueVersion: state.queueVersion + 1);
  }

  @override
  void play(
    Track track, {
    List<Track>? queue,
    Duration start = Duration.zero,
  }) {
    playedQueue = queue == null ? null : List.of(queue);
    final index = queue?.indexWhere((item) => item.id == track.id) ?? -1;
    _upcoming = index < 0 ? [] : queue!.skip(index + 1).toList();
    state = state.copyWith(
      track: track,
      isPlaying: true,
      queueVersion: state.queueVersion + 1,
    );
  }

  @override
  void seekFraction(double fraction) {
    soughtFraction = fraction;
    state = state.copyWith(
      position: Duration(
        milliseconds: (fraction * state.track!.durationMs).round(),
      ),
      seekVersion: state.seekVersion + 1,
    );
  }

  void advance(int milliseconds) =>
      state = state.copyWith(position: Duration(milliseconds: milliseconds));
  @override
  PlayerState build() => PlayerState(track: current, isPlaying: true);
  @override
  List<Track> get upcomingTracks => List.unmodifiable(_upcoming);
  @override
  void toggle() {
    toggles++;
    state = state.copyWith(isPlaying: !state.isPlaying);
  }
}

class _TrackActionsApi extends TestSoundcloud {
  @override
  Future<({List<Track> tracks, String? nextHref})> likesPage({
    String? nextHref,
    int limit = 50,
  }) async => (tracks: const <Track>[], nextHref: null);
  final likes = <(String, bool)>[];
  final reposts = <(String, bool)>[];
  @override
  Future<LikeOutcome> setLiked(String id, bool liked) async {
    likes.add((id, liked));
    return LikeOutcome.ok;
  }

  @override
  Future<Set<String>> repostedTrackIds() async => {};
  @override
  Future<LikeOutcome> setReposted(String id, bool reposted) async {
    reposts.add((id, reposted));
    return LikeOutcome.ok;
  }
}

void main() {
  setUpAll(installVisualTestFonts);
  late ProviderContainer container;
  late FakeAudioEngine engine;

  setUp(() {
    engine = FakeAudioEngine();
    container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWithBuild(
          (ref, notifier) =>
              const SoundcloudAuth(clientId: 'test', userToken: 'test-token'),
        ),
        listeningIdentityProvider.overrideWith((ref) async => 'test-profile'),
        soundcloudApiProvider.overrideWithValue(TestSoundcloud()),
        audioEngineProvider.overrideWithValue(engine),
        likedTracksProvider.overrideWith(StubLikedTracks.new),
        talkerProvider.overrideWithValue(Talker()),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    engine.dispose();
  });

  Future<void> show(
    WidgetTester tester, {
    Widget? child,
    Key? captureKey,
    Size size = const Size(1200, 1100),
    double scale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.dark,
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(scale),
                disableAnimations: true,
              ),
              child: Scaffold(body: child ?? const RecommendationsScreen()),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'standard track buttons expose one named enabled semantic action and update after activation',
    (tester) async {
      final track = realTrack('owned');
      final next = realTrack('next');
      final queue = [track, next];
      final player = _PlaybackSpy(track);
      final api = _TrackActionsApi();
      container.dispose();
      container = ProviderContainer(
        overrides: [
          playerControllerProvider.overrideWith(() => player),
          soundcloudApiProvider.overrideWithValue(api),
          authControllerProvider.overrideWithBuild(
            (ref, notifier) => const SoundcloudAuth(clientId: 'test'),
          ),
        ],
      );
      await show(
        tester,
        size: const Size(960, 640),
        child: Column(
          children: [
            TrackRow(track: track, queue: queue),
            TrackRow(track: next, queue: queue),
          ],
        ),
      );
      await tester.pumpAndSettle();
      void expectButton(String label) {
        final finder = find.semantics.byLabel(label);
        expect(
          finder,
          findsOne,
          reason: 'one actionable node owns the role and accessible name',
        );
        expect(
          finder.evaluate().single,
          isSemantics(
            label: label,
            isButton: true,
            isFocusable: true,
            hasEnabledState: true,
            isEnabled: true,
            hasTapAction: true,
          ),
        );
      }

      expectButton('Pause track owned');
      expectButton('Play track next');
      expectButton('Like track owned');
      expectButton('Like track next');
      tester.semantics.tap(find.semantics.byLabel('Pause track owned'));
      await tester.pumpAndSettle();
      expect(player.toggles, 1);
      expectButton('Play track owned');
      expect(find.semantics.byLabel('Pause track owned'), findsNothing);
      tester.semantics.tap(find.semantics.byLabel('Like track owned'));
      await tester.pumpAndSettle();
      expect(api.likes, [('owned', true)]);
      expectButton('Unlike track owned');
      expect(find.semantics.byLabel('Like track owned'), findsNothing);
      expectButton('Like track next');
      tester.semantics.tap(find.semantics.byLabel('Like track next'));
      await tester.pumpAndSettle();
      expect(api.likes, [('owned', true), ('next', true)]);
      expectButton('Unlike track next');
      tester.semantics.tap(find.semantics.byLabel('Unlike track owned'));
      await tester.pumpAndSettle();
      expect(api.likes.last, ('owned', false));
      expectButton('Like track owned');
      expectButton('Unlike track next');
      tester.semantics.tap(find.semantics.byLabel('Play track next'));
      await tester.pumpAndSettle();
      expect(player.playedQueue!.map((item) => item.id), ['owned', 'next']);
      expectButton('Pause track next');
      expectButton('Play track owned');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
