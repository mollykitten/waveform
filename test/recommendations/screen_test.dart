import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/cover/cover_palette.dart';
import 'package:waveform_app/core/cover/cover_providers.dart';
import 'package:waveform_app/core/cover/cover_seed.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/core/recommendations/models.dart';
import 'package:waveform_app/core/recommendations/providers.dart';
import 'package:waveform_app/core/recommendations/seen_store.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/queue/queue_visibility.dart';
import 'package:waveform_app/features/recommendations/recommendations_screen.dart';
import 'package:waveform_app/features/recommendations/wave_controller.dart';
import 'package:waveform_app/features/recommendations/widgets/wave_ribbon.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/cover_tone.dart';

import '../support/fake_audio_engine.dart';
import '../support/package_fonts.dart';
import '../support/stub_liked_tracks.dart';
import 'pool_service.dart';
import 'support.dart';

/// Remembers in memory what the wave was told.
class _Seen implements SeenStore {
  final disliked = <String>[];
  final undone = <String>[];

  @override
  Future<bool> dislike(
    String identity,
    String id,
    String artist,
    DateTime at,
  ) async {
    disliked.add(id);
    return true;
  }

  @override
  Future<bool> undislike(String identity, String id) async {
    undone.add(id);
    return true;
  }

  @override
  Future<bool> record(
    String identity,
    SeenKind kind,
    Iterable<String> ids,
    DateTime at,
  ) async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Api extends TestSoundcloud {
  final likes = <(String, bool)>[];

  @override
  Future<LikeOutcome> setLiked(String id, bool liked) async {
    likes.add((id, liked));
    return LikeOutcome.ok;
  }

  @override
  Future<Set<String>> repostedTrackIds() async => {};
}

void main() {
  setUpAll(loadGeologica);

  late ProviderContainer container;
  late _Api api;
  late PoolService service;
  late FakeAudioEngine engine;
  late _Seen seen;
  late GoRouter router;
  var signedIn = true;

  setUp(() {
    signedIn = true;
    WaveInput.keyboard = false;
    api = _Api();
    service = PoolService(api)..scripted = [4];
    engine = FakeAudioEngine();
    seen = _Seen();
    router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: RecommendationsScreen()),
        ),
        for (final path in ['/track/:id', '/artist/:id'])
          GoRoute(path: path, builder: (_, s) => Text('at ${s.uri}')),
      ],
    );
    container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWithBuild(
          (ref, notifier) => SoundcloudAuth(
            clientId: 'ui-test',
            userToken: signedIn ? 'synthetic-test-account' : null,
          ),
        ),
        waveRetryDelayProvider.overrideWithValue(Duration.zero),
        listeningIdentityProvider.overrideWith((ref) async => 'ui-test'),
        recommendationServiceProvider.overrideWithValue(service),
        seenStoreProvider.overrideWithValue(seen),
        soundcloudApiProvider.overrideWithValue(api),
        audioEngineProvider.overrideWithValue(engine),
        likedTracksProvider.overrideWith(StubLikedTracks.new),
        talkerProvider.overrideWithValue(Talker()),
      ],
    );
  });
  tearDown(() {
    container.dispose();
    engine.dispose();
    router.dispose();
  });

  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(1200, 900),
    double scale = 1,
    bool reduced = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reduced,
              textScaler: TextScaler.linear(scale),
            ),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  /// Toast timers and the refill are over before the test ends.
  Future<void> close(WidgetTester tester) async {
    container.read(waveControllerProvider.notifier).cancel();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
  }

  final primary = find.byKey(const ValueKey('wave-primary'));
  WavePlayButton button(WidgetTester tester) => tester.widget(primary);
  WaveRibbon ribbon(WidgetTester tester) =>
      tester.widget(find.byType(WaveRibbon));
  String? playing() => container.read(playerControllerProvider).track?.id;

  Future<void> play(WidgetTester tester) async {
    await tester.tap(primary);
    await tester.pumpAndSettle();
  }

  testWidgets('not started: one button and where the wave comes from', (
    tester,
  ) async {
    await show(tester);
    expect(find.text('My wave'), findsOneWidget);
    expect(find.text('Starts from your likes and recent plays'), findsOne);
    expect(button(tester).onTap, isNotNull);
    expect(ribbon(tester).open, isFalse);
    expect(find.byType(WaveLikeButton), findsNothing);
    expect(service.calls, 0);
    await close(tester);
  });

  testWidgets('signed out: the way in instead of a dead end', (tester) async {
    signedIn = false;
    await show(tester);
    expect(find.text('Sign in to build your wave from your likes'), findsOne);
    expect(button(tester).onTap, isNull);
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    expect(
      find.text('Use your SoundCloud account. A free one is enough.'),
      findsOneWidget,
    );
    expect(service.calls, 0);
    await close(tester);
  });

  testWidgets('one press plays the wave, another one pauses it', (
    tester,
  ) async {
    container
        .read(playerControllerProvider.notifier)
        .play(realTrack('current'));
    await show(tester);
    expect(find.text('track current'), findsNothing);
    await play(tester);
    expect(playing(), 't1');
    expect(find.text('track t1'), findsOneWidget);
    expect(find.text('Close to tracks you like'), findsOneWidget);
    expect(button(tester).playing, isTrue);
    expect(ribbon(tester).open, isTrue);
    expect(ribbon(tester).playing, isTrue);
    expect(
      container
          .read(playerControllerProvider.notifier)
          .upcomingTracks
          .map((t) => t.id),
      ['t2', 't3', 't4'],
    );

    await play(tester);
    expect(container.read(playerControllerProvider).isPlaying, isFalse);
    expect(ribbon(tester).open, isTrue);
    expect(ribbon(tester).playing, isFalse);
    expect(find.text('track t1'), findsOneWidget);
    await play(tester);
    expect(container.read(playerControllerProvider).isPlaying, isTrue);
    expect(service.calls, 1, reason: 'pausing must not search again');
    await close(tester);
  });

  testWidgets('a foreign track over the wave leaves the button to start one', (
    tester,
  ) async {
    service.scripted = [4, 4];
    await show(tester);
    await play(tester);
    container
        .read(playerControllerProvider.notifier)
        .play(realTrack('foreign'));
    await tester.pumpAndSettle();
    expect(find.text('Starts from your likes and recent plays'), findsOne);
    expect(button(tester).playing, isFalse);
    await play(tester);
    expect(service.calls, 2);
    expect(playing(), 't5');
    await close(tester);
  });

  testWidgets('Stop My wave in the queue leaves the track and the button', (
    tester,
  ) async {
    service.scripted = [10, 10];
    await show(tester, size: const Size(1440, 900));
    await play(tester);
    container.read(queueVisibleProvider.notifier).show();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(WaveRibbon), findsOneWidget);
    await tester.tap(find.text('Stop My wave'));
    await tester.pumpAndSettle();
    expect(playing(), 't1');
    expect(find.text('Starts from your likes and recent plays'), findsOne);
    expect(button(tester).playing, isFalse);
    final calls = service.calls;
    await play(tester);
    expect(service.calls, calls + 1);
    expect(button(tester).playing, isTrue);
    await close(tester);
  });

  testWidgets('searching can be cancelled', (tester) async {
    service.holdFirst = Completer<void>();
    await show(tester);
    await tester.tap(primary);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Finding your next tracks…'), findsOneWidget);
    expect(button(tester).loading, isTrue);
    await tester.tap(primary);
    await tester.pump();
    expect(service.calls, 1, reason: 'one search at a time');
    expect(ribbon(tester).open, isTrue, reason: 'the folds answer the press');
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Starts from your likes and recent plays'), findsOne);
    service.holdFirst!.complete();
    await tester.pumpAndSettle();
    expect(playing(), isNull);
    await close(tester);
  });

  testWidgets('a failure says what happened and tries again', (tester) async {
    service.failure = WaveFailure.source;
    await show(tester);
    await play(tester);
    expect(find.text("Couldn't reach SoundCloud"), findsOneWidget);
    expect(playing(), isNull);
    service.failure = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(playing(), 't1');
    expect(find.text("Couldn't reach SoundCloud"), findsNothing);
    await close(tester);
  });

  testWidgets('out of candidates: the track plays on and says so', (
    tester,
  ) async {
    await show(tester);
    await play(tester);
    container.read(playerControllerProvider.notifier).next();
    await tester.pumpAndSettle();
    expect(container.read(waveControllerProvider).active, isFalse);
    expect(find.text('track t2'), findsOneWidget);
    expect(find.text('No new tracks for your wave right now'), findsOne);
    final calls = service.calls;
    await play(tester);
    expect(container.read(playerControllerProvider).isPlaying, isFalse);
    expect(service.calls, calls, reason: 'the button still pauses');
    service.scripted = [4];
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(playing(), 't5');
    expect(find.text('No new tracks for your wave right now'), findsNothing);
    await close(tester);
  });

  testWidgets('Not for me moves on and can be taken back', (tester) async {
    service.scripted = [10];
    await show(tester, reduced: false);
    await tester.tap(primary);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final middle = tester.getCenter(find.text('track t1')).dx;
    await tester.tap(find.bySemanticsLabel('Not for me'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(playing(), 't2');
    expect(tester.getCenter(find.text('track t1')).dx, lessThan(middle));
    expect(tester.getCenter(find.text('track t2')).dx, greaterThan(middle));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('track t1'), findsNothing);
    expect(seen.disliked, ['t1']);
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(seen.undone, ['t1']);
    await close(tester);
  });

  testWidgets('the heart likes and unlikes the playing track', (tester) async {
    await show(tester);
    await play(tester);
    await tester.tap(find.byType(WaveLikeButton));
    await tester.pumpAndSettle();
    expect(api.likes, [('t1', true)]);
    expect(
      tester.widget<WaveLikeButton>(find.byType(WaveLikeButton)).liked,
      isTrue,
    );
    await tester.tap(find.byType(WaveLikeButton));
    await tester.pumpAndSettle();
    expect(api.likes.last, ('t1', false));
    await close(tester);
  });

  testWidgets('the names lead to the track and the artist', (tester) async {
    await show(tester);
    await play(tester);
    await tester.tap(find.text('track t1'));
    await tester.pumpAndSettle();
    expect(find.text('at /track/t1'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('artist'));
    await tester.pumpAndSettle();
    expect(find.textContaining('at /artist/'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a right click on the track opens its menu', (tester) async {
    await show(tester);
    await play(tester);
    await tester.tap(find.text('track t1'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Repost'), findsOneWidget);
    expect(find.text('Open track page'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the menu still works when the track changes under it', (
    tester,
  ) async {
    service.scripted = [10];
    await show(tester);
    await play(tester);
    await tester.tap(find.text('track t1'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    container.read(playerControllerProvider.notifier).next();
    await tester.pumpAndSettle();
    expect(playing(), 't2');
    await tester.tap(find.text('Like'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(container.read(likedTracksProvider), contains('t1'));
    await close(tester);
  });

  testWidgets('a wave that goes on hides the failure of a refill', (
    tester,
  ) async {
    // Ten of twelve play, the search for more fails, two are left to add.
    service.scripted = [12];
    await show(tester);
    await tester.tap(primary);
    await tester.pump();
    service.failure = WaveFailure.network;
    await tester.pumpAndSettle();
    final player = container.read(playerControllerProvider.notifier);
    for (var i = 0; i < 9; i++) {
      if (container.read(recommendationsProvider).error != null &&
          container.read(waveControllerProvider).active) {
        break;
      }
      player.next();
      await tester.pumpAndSettle();
    }
    expect(container.read(waveControllerProvider).active, isTrue);
    expect(container.read(recommendationsProvider).error, WaveFailure.network);
    expect(find.text("Couldn't load your wave"), findsNothing);
    expect(find.text('Close to tracks you like'), findsOneWidget);
    await close(tester);
  });

  testWidgets('every source has a reason of its own', (tester) async {
    service
      ..scripted = [10]
      ..sources = WaveSource.values;
    await show(tester);
    await play(tester);
    final reasons = <String>{};
    for (var i = 0; i < 3; i++) {
      for (final text in [
        'Close to tracks you like',
        'From your stream',
        'Liked by people with similar likes',
      ]) {
        if (find.text(text).evaluate().isNotEmpty) reasons.add(text);
      }
      container.read(playerControllerProvider.notifier).next();
      await tester.pumpAndSettle();
    }
    expect(reasons, hasLength(3));
    await close(tester);
  });

  testWidgets('the wave refills after the screen is closed', (tester) async {
    service.scripted = [4, 4, 4, 4];
    await show(tester);
    await play(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    final player = container.read(playerControllerProvider.notifier);
    for (var i = 0; i < 10; i++) {
      player.next();
      await tester.pumpAndSettle();
    }
    expect(service.calls, greaterThanOrEqualTo(4));
    expect(container.read(recommendationsProvider).items, hasLength(16));
    container.read(waveControllerProvider.notifier).cancel();
    final settled = service.calls;
    player
      ..toggle()
      ..toggle();
    await tester.pumpAndSettle();
    expect(service.calls, settled);
    await close(tester);
  });

  testWidgets('a page over the wave stops it', (tester) async {
    await show(tester, reduced: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    unawaited(router.push('/track/1'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.binding.transientCallbackCount, 0);
    await close(tester);
  });

  testWidgets('the page takes the colours of the cover', (tester) async {
    const seed = CoverSeed(3.2, 0.08);
    final tinted = ProviderContainer(
      parent: container,
      overrides: [
        coverToneUrlProvider.overrideWithValue('cover'),
        coverSeedProvider('cover').overrideWith((ref) async => seed),
      ],
    );
    addTearDown(tinted.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: tinted,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(body: RecommendationsScreen()),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final context = tester.element(find.byType(WaveRibbon));
    expect(context.colors.bg, coverPalette(seed, Brightness.dark).cover);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('layout', () {
    final long = Track(
      id: 'long',
      title:
          'Очень длинное название трека, которое не помещается ни в какую '
          'строку, сколько её ни растягивай (Original Mix)',
      artist: 'Исполнитель с необычайно длинным именем и ещё одним именем',
      durationMs: 1000,
      likes: 0,
      reposts: 0,
      plays: 0,
      waveform: const [],
    );
    const states = {
      'ready': RecommendationState(),
      'searching': RecommendationState(busy: true),
      'failed': RecommendationState(error: WaveFailure.source),
      'playing': null,
      'exhausted': null,
    };
    // The page of a 1440x900 and of a 960x640 window.
    for (final size in [const Size(1184, 848), const Size(704, 588)]) {
      for (final scale in [1.0, 1.5]) {
        testWidgets('fits ${size.width.toInt()} at scale $scale', (
          tester,
        ) async {
          double? titleTop;
          for (final MapEntry(key: name, value: state) in states.entries) {
            final local = ProviderContainer(
              parent: container,
              overrides: [
                recommendationsProvider.overrideWithBuild(
                  (ref, notifier) =>
                      state ??
                      RecommendationState(
                        items: [Recommendation(long, 'why')],
                        error: name == 'exhausted'
                            ? WaveFailure.noTracks
                            : null,
                      ),
                ),
                waveControllerProvider.overrideWithBuild(
                  (ref, notifier) => WaveState(active: name == 'playing'),
                ),
                playerControllerProvider.overrideWithBuild(
                  (ref, notifier) =>
                      PlayerState(track: state == null ? long : null),
                ),
              ],
            );
            final outer = container;
            container = local;
            await show(tester, size: size, scale: scale);
            await tester.pump(const Duration(milliseconds: 200));
            container = outer;
            expect(tester.takeException(), isNull, reason: name);
            final title = tester.getRect(find.text('My wave'));
            titleTop ??= title.top;
            if (scale == 1) {
              expect(title.top, closeTo(titleTop, .5), reason: name);
            }
            expect(
              tester.getRect(primary).overlaps(title),
              isFalse,
              reason: name,
            );
            await tester.pumpWidget(const SizedBox.shrink());
            local.dispose();
          }
        });
      }
    }
  });
}
