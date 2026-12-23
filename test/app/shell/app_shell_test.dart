import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/models/artist.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/me_likes.dart';
import 'package:waveform_app/app/router.dart';
import 'package:waveform_app/app/shell/shell_layout.dart';
import 'package:waveform_app/app/shell/side_panel.dart';
import 'package:waveform_app/app/shell/sidebar.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/features/home/mock_tracks.dart';
import 'package:waveform_app/features/omnibox/omnibox_providers.dart';
import 'package:waveform_app/features/home/home_screen.dart';
import 'package:waveform_app/features/settings/settings_screen.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/features/player/widgets/sidebar_player.dart';
import 'package:waveform_app/features/player/widgets/volume_button.dart';
import 'package:waveform_app/features/queue/queue_panel.dart';
import 'package:waveform_app/features/queue/queue_visibility.dart';
import 'package:waveform_app/features/shortcuts/shortcuts_overlay.dart';
import 'package:waveform_app/features/stats/listening_heatmap_view.dart';
import 'package:waveform_app/features/stats/stats_screen.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/top_bar.dart';

import '../../support/fake_audio_engine.dart';
import '../../support/kit_finders.dart';
import '../../support/stub_liked_tracks.dart';

/// The profile counts 726 likes, and only three can still be read.
class _RemovedLikes extends MockSoundcloudApi {
  const _RemovedLikes();

  @override
  Future<RailData> rail() async => (
    me: const Artist(id: '1', handle: 'me', followers: 0, likesCount: 726),
    likes: const <Track>[],
    history: const <Track>[],
  );

  @override
  Future<({List<Track> tracks, String? nextHref})> likesPage({
    String? nextHref,
    int limit = 50,
  }) async => nextHref == null
      ? (tracks: mockTracks.take(2).toList(), nextHref: 'more')
      : (tracks: mockTracks.skip(2).take(1).toList(), nextHref: null);
}

void main() {
  setUp(() => WaveInput.keyboard = false);
  tearDown(() => WaveInput.keyboard = false);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<ProviderContainer> pumpShell(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
    WaveColors colors = WaveColors.dark,
    bool signedIn = true,
    bool playing = true,
    SoundcloudApi api = const MockSoundcloudApi(),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final engine = FakeAudioEngine();
    addTearDown(engine.dispose);
    // The router outlives a test: start each window at home.
    appRouter.go('/');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          soundcloudApiProvider.overrideWithValue(api),
          audioEngineProvider.overrideWithValue(engine),
          likedTracksProvider.overrideWith(StubLikedTracks.new),
          talkerProvider.overrideWithValue(Talker()),
        ],
        child: MaterialApp.router(
          routerConfig: appRouter,
          theme: ThemeData(extensions: [colors]),
        ),
      ),
    );
    appRouter.go('/');
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Sidebar)),
    );
    if (signedIn) {
      container.read(authControllerProvider.notifier).signIn('2-test-token');
    }
    if (playing) {
      container
          .read(playerControllerProvider.notifier)
          .play(mockTracks.first, queue: mockTracks);
    }
    await settle(tester);
    return container;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  for (final colors in [WaveColors.dark, WaveColors.light]) {
    for (final size in const [
      Size(1440, 900),
      Size(1180, 760),
      Size(1179, 759),
      Size(960, 640),
    ]) {
      final light = colors == WaveColors.light;
      testWidgets('nothing overflows at $size, light=$light', (tester) async {
        final c = await pumpShell(tester, size: size, colors: colors);
        final wide = size.width >= ShellLayout.railBreakpoint;
        expect(find.text('Up next'), wide ? findsOne : findsNothing);
        expect(
          find.descendant(
            of: find.byType(Sidebar),
            matching: find.text('late drives'),
          ),
          size.height >= ShellLayout.playlistsBreakpoint
              ? findsOne
              : findsNothing,
        );
        c.read(queueVisibleProvider.notifier).show();
        await settle(tester);
        expect(find.byType(QueuePanel), findsOne);
        expect(tester.getRect(find.byType(QueuePanel)).right, size.width);
        expect(tester.takeException(), isNull);
        await close(tester);
      });
    }
  }

  testWidgets('a wide page without a rail makes room for the queue', (
    tester,
  ) async {
    final c = await pumpShell(tester);
    appRouter.go('/stats');
    await settle(tester);
    c.read(queueVisibleProvider.notifier).show();
    await settle(tester);
    expect(find.byType(QueuePanel), findsOne);
    final page = find.descendant(
      of: find.byType(StatsScreen),
      matching: find.byType(ListeningHeatmapView),
    );
    final gap =
        tester.getRect(find.byType(QueuePanel)).left -
        tester.getRect(page).right;
    expect(gap, inInclusiveRange(0, 40));
    await close(tester);
  });

  testWidgets('Tab goes through navigation, bar, page and player', (
    tester,
  ) async {
    await pumpShell(tester);
    tester
        .widgetList<Focus>(find.byType(Focus))
        .map((focus) => focus.focusNode)
        .whereType<FocusNode>()
        .singleWhere((node) => node.debugLabel == 'app-shell')
        .requestFocus();
    await tester.pump();

    final visited = <String>[];
    for (var i = 0; i < 400; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final context = FocusManager.instance.primaryFocus!.context!;
      final area =
          context.findAncestorWidgetOfExactType<SidebarPlayer>() != null
          ? 'player'
          : context.findAncestorWidgetOfExactType<Sidebar>() != null
          ? 'navigation'
          : context.findAncestorWidgetOfExactType<TopBar>() != null
          ? 'bar'
          : 'page';
      if (visited.isEmpty || visited.last != area) visited.add(area);
      if (visited.length == 5) break;
    }
    expect(visited, ['navigation', 'bar', 'page', 'player', 'navigation']);
    await close(tester);
  });

  testWidgets('back and forward walk the pages seen', (tester) async {
    await pumpShell(tester);
    String path() => appRouter.state.uri.toString();
    bool enabled(String label) =>
        tester.widget<WaveIconButton>(iconButton(label)).onTap != null;
    expect(enabled('Forward'), isFalse);

    await tester.tap(find.text('Albums'));
    await settle(tester);
    expect(path(), '/library?tab=albums');
    appRouter.push('/track/${mockTracks.first.id}');
    await settle(tester);

    await tester.tap(iconButton('Back'));
    await settle(tester);
    expect(path(), '/library?tab=albums');
    await tester.tap(iconButton('Back'));
    await settle(tester);
    expect(path(), '/');
    await tester.tap(iconButton('Forward'));
    await settle(tester);
    expect(path(), '/library?tab=albums');
    await tester.tap(iconButton('Forward'));
    await settle(tester);
    expect(path(), '/track/${mockTracks.first.id}');
    expect(enabled('Forward'), isFalse);

    // Somewhere new after going back drops what lay ahead.
    await tester.tap(iconButton('Back'));
    await settle(tester);
    await tester.tap(find.text('Feed'));
    await settle(tester);
    expect(enabled('Forward'), isFalse);
    await close(tester);
  });

  testWidgets('back unwinds pages lying on each other', (tester) async {
    await pumpShell(tester);
    String path() => appRouter.state.uri.toString();
    final first = '/track/${mockTracks[0].id}';
    final second = '/track/${mockTracks[1].id}';
    appRouter.push(first);
    await settle(tester);
    appRouter.push(second);
    await settle(tester);

    await tester.tap(iconButton('Back'));
    await settle(tester);
    expect(path(), first);
    // Closed by the page itself, not by the arrow.
    appRouter.pop();
    await settle(tester);
    expect(path(), '/');
    expect(tester.widget<WaveIconButton>(iconButton('Back')).onTap, isNull);
    for (final next in [first, second]) {
      await tester.tap(iconButton('Forward'));
      await settle(tester);
      expect(path(), next);
    }
    await close(tester);
  });

  testWidgets('an emptied queue keeps the keyboard where it was', (
    tester,
  ) async {
    final c = await pumpShell(tester);
    c.read(queueVisibleProvider.notifier).show();
    await settle(tester);
    final player = c.read(playerControllerProvider.notifier);
    final last = player.upcomingTracks.last;
    for (final track in [...player.upcomingTracks]) {
      if (track != last) player.removeFromQueue(track.id);
    }
    await settle(tester);
    Focus.of(
      tester.element(
        find.descendant(
          of: iconButton('Remove ${last.title} from queue'),
          matching: find.byType(Icon),
        ),
      ),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump();
    expect(player.upcomingTracks, isEmpty);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'queue empty');
    await close(tester);
  });

  testWidgets('two screens never show through each other', (tester) async {
    await pumpShell(tester);
    double shown(Type screen) => tester
        .widgetList<FadeTransition>(
          find.ancestor(
            of: find.byType(screen, skipOffstage: false),
            matching: find.byType(FadeTransition, skipOffstage: false),
          ),
        )
        .fold(1, (all, fade) => all * fade.opacity.value);

    Future<void> watch(Type from, Type to) async {
      var both = 0;
      var faded = 0;
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        final old = find.byType(from, skipOffstage: false).evaluate();
        if (old.isEmpty) break;
        final (a, b) = (shown(from), shown(to));
        if (a > 0 && b > 0) both++;
        if (a > 0 && a < 1 || b > 0 && b < 1) faded++;
      }
      expect(both, 0, reason: '$from to $to');
      expect(faded, greaterThan(3), reason: '$from to $to');
      await settle(tester);
    }

    appRouter.go('/stats');
    await watch(HomeScreen, StatsScreen);
    unawaited(appRouter.push('/settings'));
    await watch(StatsScreen, SettingsScreen);
    appRouter.pop();
    await watch(SettingsScreen, StatsScreen);
    await close(tester);
  });

  testWidgets('the bar is in the colours of the cover on My wave only', (
    tester,
  ) async {
    await pumpShell(tester);
    Color bar() => tester.element(find.byType(VolumeButton)).colors.bg;
    final column = tester.element(find.byType(SidebarPlayer)).colors.bg;
    expect(bar(), WaveColors.dark.bg);
    expect(column, isNot(WaveColors.dark.bg));
    appRouter.go('/recommendations');
    await settle(tester);
    expect(bar(), column);
    appRouter.go('/');
    await settle(tester);
    expect(bar(), WaveColors.dark.bg);
    await close(tester);
  });

  for (final height in [760.0, 859.0]) {
    testWidgets('the full cover leaves the navigation whole at $height', (
      tester,
    ) async {
      await pumpShell(tester, size: Size(1180, height));
      final list = find.descendant(
        of: find.byType(Sidebar),
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(list.first).position;
      expect(position.maxScrollExtent, 0);
      await close(tester);
    });
  }

  testWidgets('every page has the queue once, at the edge', (tester) async {
    final c = await pumpShell(tester);
    c.read(queueVisibleProvider.notifier).show();
    await settle(tester);
    for (final path in [
      '/recommendations',
      '/feed',
      '/library?tab=likes',
      '/library?tab=history',
      '/track/${mockTracks.first.id}',
      '/artist/voidwave',
      '/search?q=a',
      '/playlist/1',
      '/settings',
      '/stats',
      '/',
    ]) {
      appRouter.go(path);
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        for (final panel in find.byType(QueuePanel).evaluate()) {
          final box = panel.renderObject! as RenderBox;
          expect(
            box.localToGlobal(Offset(box.size.width, 0)).dx,
            1440,
            reason: '$path, frame $frame',
          );
        }
      }
      await settle(tester);
      expect(find.byType(QueuePanel), findsOne, reason: path);
    }
    await close(tester);
  });

  FocusNode nodeOf(WidgetTester tester, String label) => Focus.of(
    tester.element(
      find.descendant(of: iconButton(label), matching: find.byType(Icon)).first,
    ),
  );
  bool inQueue() =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<SlideFromRight>() !=
      null;

  testWidgets('the queue over a narrow window takes and returns the focus', (
    tester,
  ) async {
    await pumpShell(tester, size: const Size(960, 640));
    final button = nodeOf(tester, 'Queue')..requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.byType(QueuePanel), findsOne);
    expect(inQueue(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(nodeOf(tester, 'Close queue').hasPrimaryFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(QueuePanel), findsNothing);
    expect(button.hasPrimaryFocus, isTrue);
    await close(tester);
  });

  testWidgets('closing the queue leaves shortcuts when its opener is gone', (
    tester,
  ) async {
    final c = await pumpShell(tester, size: const Size(960, 640));
    appRouter.go('/library?tab=likes');
    await settle(tester);
    await tester.tap(find.byType(EditableText).first);
    await tester.pump();
    c.read(queueVisibleProvider.notifier).show();
    await settle(tester);
    appRouter.go('/feed');
    await settle(tester);
    nodeOf(tester, 'Close queue').requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    final before = c.read(playerControllerProvider).isPlaying;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(c.read(playerControllerProvider).isPlaying, !before);
    await close(tester);
  });

  testWidgets('Esc closes the queue over a page from outside it too', (
    tester,
  ) async {
    final c = await pumpShell(tester, size: const Size(960, 640));
    appRouter.go('/feed');
    await settle(tester);
    c.read(queueVisibleProvider.notifier).show();
    await settle(tester);
    final elsewhere = nodeOf(tester, 'Back')..requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(QueuePanel), findsNothing);
    expect(elsewhere.hasPrimaryFocus, isTrue);
    await close(tester);
  });

  testWidgets('Esc leaves the queue column of a wide window', (tester) async {
    final c = await pumpShell(tester);
    c.read(queueVisibleProvider.notifier).show();
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(QueuePanel), findsOne);
    await close(tester);
  });

  testWidgets('the palette and the shortcuts give the focus back', (
    tester,
  ) async {
    final c = await pumpShell(tester);
    final button = nodeOf(tester, 'Queue');
    for (final (open, shut) in [
      (
        c.read(omniboxOpenProvider.notifier).open,
        c.read(omniboxOpenProvider.notifier).close,
      ),
      (
        c.read(shortcutsOverlayOpenProvider.notifier).open,
        c.read(shortcutsOverlayOpenProvider.notifier).close,
      ),
    ]) {
      button.requestFocus();
      await tester.pump();
      open();
      await settle(tester);
      expect(button.hasPrimaryFocus, isFalse);
      shut();
      await settle(tester);
      expect(button.hasPrimaryFocus, isTrue);
    }
    await close(tester);
  });

  testWidgets('leaving for another page from the palette keeps shortcuts', (
    tester,
  ) async {
    final c = await pumpShell(tester);
    appRouter.go('/library?tab=likes');
    await settle(tester);
    await tester.tap(find.byType(EditableText).first);
    await tester.pump();
    c.read(omniboxOpenProvider.notifier).open();
    await settle(tester);
    c.read(omniboxOpenProvider.notifier).close();
    appRouter.push('/track/${mockTracks[1].id}');
    await settle(tester);
    final before = c.read(playerControllerProvider).isPlaying;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(c.read(playerControllerProvider).isPlaying, !before);
    await close(tester);
  });

  testWidgets('signing out works though the avatar was rebuilt meanwhile', (
    tester,
  ) async {
    final c = await pumpShell(tester);
    await tester.tap(find.byType(WaveAvatar).first);
    await settle(tester);
    final auth = c.read(authControllerProvider.notifier);
    auth.markExpired(c.read(authControllerProvider).userToken!);
    await settle(tester);
    await tester.tap(find.text('Sign out'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(c.read(authControllerProvider).isAuthenticated, isFalse);
    await close(tester);
  });

  testWidgets('tabs that are gone lead to their heirs', (tester) async {
    await pumpShell(tester);
    appRouter.go('/library?tab=overview');
    await settle(tester);
    expect(appRouter.state.uri.queryParameters['tab'], 'likes');
    appRouter.go('/library?tab=stations');
    await settle(tester);
    expect(appRouter.state.uri.queryParameters['tab'], 'playlists');
    await close(tester);
  });

  testWidgets('Space and arrows belong to the search field while typing', (
    tester,
  ) async {
    final c = await pumpShell(tester);
    c.read(omniboxOpenProvider.notifier).open();
    await settle(tester);
    final before = c.read(playerControllerProvider);
    for (final key in [
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowUp,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.pump();
    final after = c.read(playerControllerProvider);
    expect(after.isPlaying, before.isPlaying);
    expect(after.track, same(before.track));
    expect(after.volume, before.volume);
    c.read(omniboxOpenProvider.notifier).close();
    await close(tester);
  });

  testWidgets('a click opens the queue with motion, a key at once', (
    tester,
  ) async {
    final c = await pumpShell(tester);
    double left() => tester.getRect(find.byType(QueuePanel)).left;

    await tester.tap(iconButton('Queue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final moving = left();
    await settle(tester);
    expect(left(), lessThan(moving));
    final open = left();
    await tester.tap(iconButton('Close queue'));
    await settle(tester);
    expect(find.byType(QueuePanel), findsNothing);

    WaveInput.keyboard = true;
    c.read(queueVisibleProvider.notifier).show();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(left(), open);
    await close(tester);
  });

  testWidgets('likes that can no longer be read are not counted', (
    tester,
  ) async {
    final container = await pumpShell(tester, api: const _RemovedLikes());
    expect(find.text('726'), findsOneWidget);

    await container.read(meLikesPagedProvider.notifier).loadAll();
    await tester.pump();
    expect(find.text('726'), findsNothing);
    expect(find.text('3'), findsOneWidget);
    await close(tester);
  });
}
