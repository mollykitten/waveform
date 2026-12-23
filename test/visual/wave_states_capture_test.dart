import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/cover/cover_providers.dart';
import 'package:waveform_app/core/cover/cover_seed.dart';
import 'package:waveform_app/core/cover/oklab.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/core/recommendations/models.dart';
import 'package:waveform_app/core/recommendations/providers.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/recommendations/recommendations_screen.dart';
import 'package:waveform_app/features/recommendations/wave_controller.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/widgets/cover_tone.dart';

import '../recommendations/support.dart';
import '../recommendations/visual_test_fonts.dart';
import '../support/fake_audio_engine.dart';
import '../support/stub_liked_tracks.dart';

/// Every state of My wave as the page area of a window, for comparison with
/// the design. Same marker and folders as `screens_capture_test.dart`.
final _marker = File('build/visual-review/.capture-screens');

/// Window size and the page next to a 256 sidebar under a 52 bar.
const _pages = {'1440x900': Size(1184, 848), '960x640': Size(704, 588)};

const _track = Track(
  id: 'ledokhod',
  title: 'Ледоход',
  artist: 'Соня Верт',
  durationMs: 252000,
  likes: 0,
  reposts: 0,
  plays: 0,
  waveform: [],
);

/// State, its result, whether a wave is on, a track plays, a user is there.
const _states = {
  'ready': (RecommendationState(), false, false, true),
  'searching': (RecommendationState(busy: true), false, false, true),
  'playing': (_result, true, true, true),
  'exhausted': (_exhausted, false, true, true),
  'failed': (
    RecommendationState(error: WaveFailure.source),
    false,
    false,
    true,
  ),
  'signed-out': (RecommendationState(), false, false, false),
  'no-cover': (_result, true, true, true),
};
const _items = [Recommendation(_track, '')];
const _result = RecommendationState(items: _items);
const _exhausted = RecommendationState(
  items: _items,
  error: WaveFailure.noTracks,
);

void main() {
  final enabled = _marker.existsSync();
  final label = enabled ? _marker.readAsStringSync().trim() : '';
  setUpAll(() async {
    if (enabled) await installVisualTestFonts();
  });

  // The teal of the cover in the design, #134243.
  final lab = oklabFromSrgb(0x13, 0x42, 0x43);
  final seed = CoverSeed(Offset(lab.a, lab.b).direction, 0.08);

  for (final brightness in Brightness.values) {
    for (final MapEntry(key: window, value: page) in _pages.entries) {
      testWidgets('wave states ${brightness.name} $window', (tester) async {
        const bars = AppTheme.topBarHeight + AppTheme.playerHeight;
        tester.view.physicalSize = Size(page.width, page.height + bars);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        for (final MapEntry(key: name, value: state) in _states.entries) {
          final (result, active, plays, signedIn) = state;
          final engine = FakeAudioEngine();
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('capture'),
              child: ProviderScope(
                key: UniqueKey(),
                overrides: [
                  authControllerProvider.overrideWithBuild(
                    (ref, notifier) => SoundcloudAuth(
                      clientId: 'test',
                      userToken: signedIn ? 'synthetic-test-account' : null,
                    ),
                  ),
                  soundcloudApiProvider.overrideWithValue(TestSoundcloud()),
                  audioEngineProvider.overrideWithValue(engine),
                  talkerProvider.overrideWithValue(Talker()),
                  likedTracksProvider.overrideWith(StubLikedTracks.new),
                  recommendationsProvider.overrideWithBuild((_, _) => result),
                  waveControllerProvider.overrideWithBuild(
                    (_, _) => WaveState(active: active),
                  ),
                  currentTrackInWaveProvider.overrideWithValue(active),
                  playerControllerProvider.overrideWithBuild(
                    (_, _) => PlayerState(
                      track: plays ? _track : null,
                      isPlaying: plays,
                    ),
                  ),
                  coverToneUrlProvider.overrideWithValue(
                    name == 'no-cover' ? null : 'cover',
                  ),
                  coverSeedProvider('cover').overrideWith((ref) async => seed),
                ],
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: brightness == Brightness.dark
                      ? AppTheme.dark
                      : AppTheme.light,
                  home: const MediaQuery(
                    data: MediaQueryData(disableAnimations: true),
                    child: Scaffold(body: RecommendationsScreen()),
                  ),
                ),
              ),
            ),
          );
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 300));
          }
          expect(tester.takeException(), isNull, reason: name);
          await tester.runAsync(() async {
            final boundary = tester.renderObject<RenderRepaintBoundary>(
              find.byKey(const ValueKey('capture')),
            );
            final image = await _page(await boundary.toImage(), page);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final file = File(
              'build/visual-review/screens/$label/${brightness.name}/'
              'wave-$name-$window.png',
            );
            await file.parent.create(recursive: true);
            await file.writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
          await tester.pumpWidget(const SizedBox.shrink());
          engine.dispose();
        }
      }, skip: !enabled);
    }
  }
}

/// The page without the space the old bars cover.
Future<ui.Image> _page(ui.Image window, Size page) async {
  final recorder = ui.PictureRecorder();
  Canvas(
    recorder,
  ).drawImage(window, const Offset(0, -AppTheme.topBarHeight), Paint());
  final picture = recorder.endRecording();
  final image = await picture.toImage(page.width.toInt(), page.height.toInt());
  picture.dispose();
  window.dispose();
  return image;
}
