import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/app.dart';
import 'package:waveform_app/app/shell/page_frame.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/wave_logo.dart';
import 'package:waveform_app/app/router.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/features/artist/widgets/artist_header.dart';
import 'package:waveform_app/features/home/mock_tracks.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/track/widgets/track_header.dart';

/// Кнопка в шапке страницы трека; такая же есть в плеере сайдбара.
Finder headerPlay() => find.descendant(
  of: find.byType(TrackHeader),
  matching: find.byType(WavePlayButton),
);

/// Заглушка звукового движка — без плагина just_audio в тестах.
class _FakeAudioEngine implements AudioEngine {
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration> get bufferedPositionStream => const Stream.empty();
  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  Stream<void> get completedStream => const Stream.empty();
  @override
  Future<void> load(String url) async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> preloadNext(String? url) async {}
  @override
  Future<void> swapToNext({Duration crossfade = Duration.zero}) async {}
  @override
  bool get hasPreload => false;
  @override
  void dispose() {}
}

void main() {
  // Десктопный вьюпорт — приложение рассчитано на широкое окно.
  void useDesktopViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  // Данные async (FutureProvider + задержка мока). Спиннер крутится бесконечно,
  // поэтому ждём фикс. длительностью, а не pumpAndSettle.
  Future<void> load(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
  }

  // The navigation scrolls too, and comes first.
  Finder pageScrollable() => find
      .descendant(
        of: find.byType(PageFrameScope),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    bool loggedIn = false,
  }) async {
    useDesktopViewport(tester);
    // Приложение по умолчанию ходит в живой api-v2 — в тестах подменяем моком.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          soundcloudApiProvider.overrideWithValue(const MockSoundcloudApi()),
          audioEngineProvider.overrideWithValue(_FakeAudioEngine()),
          talkerProvider.overrideWithValue(Talker()),
        ],
        child: const WaveformApp(),
      ),
    );
    appRouter.go(
      '/',
    ); // appRouter глобальный — сбрасываем навигацию между тестами
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(WaveformApp)),
    );
    if (loggedIn) {
      container.read(authControllerProvider.notifier).signIn('2-test-token');
    }
    await load(tester);
    return container;
  }

  testWidgets('Home shows curated shelves, hides personal stream when anon', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.byType(WaveLogo), findsOneWidget);
    expect(find.text('from your stream'), findsNothing); // аноним
    expect(find.textContaining('Nothing playing.'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Mixed for you'),
      300,
      scrollable: pageScrollable(),
    );
    expect(find.text('Mixed for you'), findsOneWidget);
  });

  testWidgets('Playing a track from its page starts playback', (tester) async {
    await pumpApp(tester, loggedIn: true);

    await tester.tap(find.text('Likes'));
    await load(tester);
    await tester.tap(find.text('Ledger Lullaby').first);
    await load(tester);

    await tester.tap(headerPlay());
    await load(tester);

    expect(find.textContaining('Nothing playing.'), findsNothing);
    expect(tester.widget<WavePlayButton>(headerPlay()).playing, isTrue);
  });

  testWidgets('Track page keeps the queue when the track is already in it', (
    tester,
  ) async {
    final container = await pumpApp(tester, loggedIn: true);
    final likes = mockTracks.take(3).toList();
    final pc = container.read(playerControllerProvider.notifier);
    pc.play(likes[0], queue: likes);
    await tester.pump();

    appRouter.go('/track/${likes[1].id}');
    await load(tester);
    await tester.tap(headerPlay());
    await load(tester);

    expect(container.read(playerControllerProvider).track?.id, likes[1].id);
    expect(pc.queueSnapshot.map((t) => t.id), likes.map((t) => t.id));
  });

  testWidgets('Home hides "from your stream" even when logged in', (
    tester,
  ) async {
    await pumpApp(tester, loggedIn: true);
    // Секция убрана из Home (дублировала Feed) — её больше нет на главной.
    expect(find.text('from your stream'), findsNothing);
    // Карусели на месте.
    await tester.scrollUntilVisible(
      find.text('Mixed for you'),
      300,
      scrollable: pageScrollable(),
    );
    expect(find.text('Mixed for you'), findsOneWidget);
  });

  testWidgets('Tapping a track title opens the track screen', (tester) async {
    await pumpApp(tester, loggedIn: true);

    await tester.tap(find.text('Likes'));
    await load(tester);
    await tester.tap(find.text('Ledger Lullaby').first);
    await load(tester);

    expect(find.byType(TrackHeader), findsOneWidget);
    expect(find.textContaining('Downtempo, posted'), findsOneWidget);
    await load(tester);
    // Под фолдом: список ленивый.
    await tester.scrollUntilVisible(
      find.text('More like this'),
      300,
      scrollable: pageScrollable(),
    );
    expect(find.text('More like this'), findsOneWidget);
  });

  testWidgets('Tapping an artist opens the artist screen', (tester) async {
    await pumpApp(tester, loggedIn: true);

    // Артист-линк живёт на странице трека — открываем трек, затем тапаем артиста.
    await tester.tap(find.text('Likes'));
    await load(tester);
    await tester.tap(find.text('Ledger Lullaby').first);
    await load(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(TrackHeader),
        matching: find.text('proof.of.stake'),
      ),
    );
    await load(tester);

    expect(find.byType(ArtistHeader), findsOneWidget);
    expect(find.text('Popular'), findsOneWidget);
    expect(
      find.textContaining('followers', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('Feed is gated behind login when anon', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Feed'));
    await load(tester);

    expect(find.text('Hear from the people you follow'), findsOneWidget);
    expect(find.text('Everything'), findsNothing);
  });

  testWidgets('Library is gated behind login when anon', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Likes'));
    await load(tester);

    expect(
      find.text('Sign in to see your likes, playlists and history'),
      findsOneWidget,
    );
  });

  testWidgets('Login/logout toggles the account UI', (tester) async {
    final container = await pumpApp(tester);
    expect(find.text('Sign in'), findsOneWidget);

    container.read(authControllerProvider.notifier).signIn('2-test-token');
    await tester.pump();
    expect(find.text('Sign in'), findsNothing);
    expect(container.read(authControllerProvider).isAuthenticated, isTrue);

    container.read(authControllerProvider.notifier).signOut();
    // Login started a profile lookup. Drain the mock's in-flight response after
    // logout so its timer cannot outlive the widget test.
    await load(tester);
    expect(container.read(authControllerProvider).isAuthenticated, isFalse);
    expect(find.text('Sign in'), findsWidgets); // account-кнопка вернулась
  });
}
