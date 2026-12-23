import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/recommendations/listening_providers.dart';
import 'package:waveform_app/features/home/home_screen.dart';
import 'package:waveform_app/features/home/widgets/quick_link.dart';
import 'package:waveform_app/features/home/widgets/wave_tile.dart';
import 'package:waveform_app/features/omnibox/omnibox_providers.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/collection_card.dart';
import 'package:waveform_app/shared/widgets/logged_out_view.dart';
import 'package:waveform_app/shared/widgets/track_row.dart';

import 'home_support.dart';

Finder _section(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(Column)).first;

Finder _in(String section, Finder what) =>
    find.descendant(of: _section(section), matching: what);

Finder _play(String label) => find.byWidgetPredicate(
  (widget) => widget is WavePlayButton && widget.label == label,
);

void main() {
  testWidgets('shows every section with its data and no empty shelf', (
    tester,
  ) async {
    await pumpHome(tester, const HomeScreen());

    for (final title in [
      'My wave',
      'New from people you follow',
      'Recently played',
      'Artists you follow',
      'More of what you like',
      'Friends and artists',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('Empty shelf'), findsNothing);
    expect(find.text('Popular right now'), findsNothing);
    expect(find.byType(QuickLink), findsNWidgets(6));
    final rows = tester.widgetList<TrackRow>(find.byType(TrackRow));
    expect(rows.map((row) => row.track.id), [
      's6',
      's7',
      's8',
      's9',
      's10',
      's11',
    ]);
  });

  testWidgets('what was just played leads the recents', (tester) async {
    final stage = await pumpHome(
      tester,
      const HomeScreen(),
      player: PlayerState(track: songs[9]),
    );
    stage.container
        .read(livePlaysProvider)
        .add(
          sessionId: 'live',
          identity: '1',
          trackId: songs[9].id,
          startedAt: DateTime.utc(2026, 12, 23),
        );
    await settle(tester);

    final links = tester.widgetList<QuickLink>(find.byType(QuickLink));
    expect(links.first.item.id, songs[9].id);
    expect(links, hasLength(6));
  });

  testWidgets('plays kept here do not push the library ones out', (
    tester,
  ) async {
    final stage = await pumpHome(
      tester,
      const HomeScreen(),
      api: HomeApi()..failingPlays = true,
      player: PlayerState(track: songs[9]),
    );
    stage.container
        .read(livePlaysProvider)
        .add(
          sessionId: 'live',
          identity: '1',
          trackId: songs[9].id,
          startedAt: DateTime.utc(2026, 12, 23),
        );
    await settle(tester);

    final links = tester.widgetList<QuickLink>(find.byType(QuickLink));
    expect(links.first.item.id, songs[9].id);
    expect(links, hasLength(6));
    expect(find.byType(TrackRow), findsWidgets);
  });

  testWidgets('a quick link opens the track and its button plays it', (
    tester,
  ) async {
    final stage = await pumpHome(tester, const HomeScreen());
    final link = find.byType(QuickLink).at(1);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(link));
    await settle(tester);
    await tester.tap(
      find.descendant(of: link, matching: find.byType(WavePlayButton)),
    );
    await settle(tester);
    expect(stage.player.calls, ['play s1']);
    expect(stage.player.queue, hasLength(songs.length));

    await tester.tap(
      find.descendant(of: link, matching: find.text(songs[1].title)),
    );
    await settle(tester);
    expect(stage.place, '/track/s1');
  });

  testWidgets('a right click on a quick link opens the track menu', (
    tester,
  ) async {
    await pumpHome(tester, const HomeScreen());

    await tester.tap(find.byType(QuickLink).first, buttons: kSecondaryButton);
    await settle(tester);

    expect(find.text('Copy link'), findsOneWidget);
  });

  testWidgets('the wave tile opens the page of the wave', (tester) async {
    final stage = await pumpHome(tester, const HomeScreen());

    await tester.tap(find.text('My wave'));
    await settle(tester);

    expect(stage.place, '/recommendations');
  });

  testWidgets('the wave button starts the wave', (tester) async {
    final wave = WaveSpy();
    final stage = await pumpHome(tester, const HomeScreen(), wave: wave);

    await tester.tap(_play('Play My wave'));
    await settle(tester);

    expect(wave.starts, 1);
    expect(stage.player.calls, isEmpty);
    expect(stage.place, '/');
  });

  testWidgets('the wave keeps starting when there are no links', (
    tester,
  ) async {
    final gate = Completer<void>();
    final wave = WaveSpy()..gate = Completer<void>();
    await pumpHome(
      tester,
      const HomeScreen(),
      wave: wave,
      api: HomeApi(empty: true, gate: gate),
    );
    await tester.tap(_play('Play My wave'));
    await tester.pump();

    gate.complete();
    await settle(tester);

    final button = tester.widget<WavePlayButton>(_play('Play My wave'));
    expect(button.loading, isTrue);
    wave.gate!.complete();
    await settle(tester);
  });

  testWidgets('the wave button pauses a wave that plays', (tester) async {
    final wave = WaveSpy(owned: 's0');
    final stage = await pumpHome(
      tester,
      const HomeScreen(),
      wave: wave,
      player: PlayerState(track: songs[0], isPlaying: true),
    );

    await tester.tap(_play('Pause My wave'));
    await settle(tester);

    expect(stage.player.calls, ['toggle']);
    expect(wave.starts, 0);
  });

  testWidgets('the keyboard reaches the tile, its button and the links', (
    tester,
  ) async {
    final wave = WaveSpy();
    final stage = await pumpHome(tester, const HomeScreen(), wave: wave);

    final seen = <String>{};
    for (var i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      if (wave.starts > 0) seen.add('wave');
      seen.add(stage.place);
      if (stage.place != '/') {
        stage.router.go('/');
        await settle(tester);
        for (var back = 0; back <= i; back++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        }
        await tester.pump();
      }
    }

    expect(seen, containsAll(['wave', '/recommendations', '/track/s0']));
  });

  testWidgets('news play with the stream as the queue', (tester) async {
    final stage = await pumpHome(
      tester,
      const HomeScreen(),
      player: PlayerState(track: songs[2], isPlaying: true),
    );

    await tester.tap(
      _in('New from people you follow', find.byType(WavePlayButton)).at(2),
    );
    await settle(tester);
    expect(stage.player.calls, ['toggle']);
  });

  for (final (title, place) in [
    ('New from people you follow', '/feed'),
    ('Recently played', '/library?tab=history'),
    ('Artists you follow', '/library?tab=following'),
  ]) {
    testWidgets('See all of "$title" leads to $place', (tester) async {
      final stage = await pumpHome(tester, const HomeScreen());

      await tester.tap(_in(title, find.text('See all')));
      await settle(tester);

      expect(stage.place, place);
    });
  }

  testWidgets('a shelf unfolds in place and folds back', (tester) async {
    await pumpHome(tester, const HomeScreen());
    const title = 'More of what you like';
    expect(find.text('Last shelf item'), findsNothing);

    await tester.tap(_in(title, find.text('See all')));
    await settle(tester);
    expect(find.text('Last shelf item'), findsOneWidget);

    await tester.tap(find.text('Show less'));
    await settle(tester);
    expect(find.text('Last shelf item'), findsNothing);
  });

  testWidgets('an unfolded shelf stays so when it was scrolled away', (
    tester,
  ) async {
    await pumpHome(tester, const HomeScreen(), size: const Size(704, 588));
    final list = find.byType(ListView).first;
    final page = find
        .descendant(of: list, matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.text('More of what you like'),
      200,
      scrollable: page,
    );
    await tester.ensureVisible(find.text('More of what you like'));
    await settle(tester);
    await tester.tap(find.text('See all').last);
    await settle(tester);

    await tester.drag(list, const Offset(0, 4000));
    await settle(tester);
    expect(find.text('More of what you like'), findsNothing);
    await tester.drag(list, const Offset(0, -4000));
    await settle(tester);

    expect(find.text('Last shelf item'), findsOneWidget);
  });

  testWidgets('cards open their playlist and artist', (tester) async {
    var stage = await pumpHome(tester, const HomeScreen());
    await tester.tap(find.text('Ночные поезда'));
    await settle(tester);
    expect(stage.place, '/playlist/m0');

    stage = await pumpHome(tester, const HomeScreen());
    await tester.tap(_in('Artists you follow', find.text('Low Relief')));
    await settle(tester);
    expect(Uri.decodeComponent(stage.place), '/artist/handle-Low Relief');
  });

  testWidgets('the activity opens the track, its picture the person', (
    tester,
  ) async {
    var stage = await pumpHome(tester, const HomeScreen());
    await tester.tap(find.textContaining('Jun Arai reposted'));
    await settle(tester);
    expect(stage.place, '/track/s1');

    stage = await pumpHome(tester, const HomeScreen());
    await tester.tap(find.byType(WaveAvatar).at(1));
    await settle(tester);
    expect(Uri.decodeComponent(stage.place), '/artist/handle-jun-arai');
  });

  testWidgets('shows the shape of the page while it loads', (tester) async {
    final gate = Completer<void>();
    await pumpHome(tester, const HomeScreen(), api: HomeApi(gate: gate));
    expect(find.byType(WaveSkeleton), findsWidgets);
    expect(find.text('My wave'), findsOneWidget);

    gate.complete();
    await settle(tester);
    expect(find.byType(WaveSkeleton), findsNothing);
    expect(find.byType(QuickLink), findsNWidgets(6));
  });

  testWidgets('each failed part loads again on its own', (tester) async {
    final stage = await pumpHome(
      tester,
      const HomeScreen(),
      api: HomeApi(failing: true),
    );
    expect(find.text('Try again'), findsNWidgets(3));
    expect(find.text('My wave'), findsOneWidget);
    stage.api
      ..failing = false
      ..asked.clear();

    await tester.tap(
      find
          .descendant(
            of: find.widgetWithText(EmptyState, "Couldn't load your library"),
            matching: find.text('Try again'),
          )
          .first,
    );
    await settle(tester);

    expect(stage.api.asked, ['library']);
    expect(find.text('Recently played'), findsOneWidget);
    expect(find.text('Try again'), findsNWidgets(2));
  });

  testWidgets('a new account is told what comes here', (tester) async {
    final stage = await pumpHome(
      tester,
      const HomeScreen(),
      api: HomeApi(empty: true),
    );
    expect(find.byType(CollectionCard), findsNothing);
    expect(find.text('See all'), findsNothing);

    await tester.tap(find.text('Find music'));
    expect(stage.container.read(omniboxOpenProvider), isTrue);
  });

  testWidgets('signed out it is the chart and an invitation', (tester) async {
    final stage = await pumpHome(tester, const HomeScreen(), signedIn: false);
    expect(find.byType(LoggedOutView), findsOneWidget);
    expect(find.text('Popular right now'), findsOneWidget);
    expect(find.byType(WaveTile), findsNothing);
    expect(stage.api.asked, ['home']);

    stage.container.read(authControllerProvider.notifier).signIn('2-test');
    await settle(tester);
    expect(find.byType(LoggedOutView), findsNothing);
    expect(find.byType(WaveTile), findsOneWidget);
  });

  testWidgets('nothing of the old account is left after signing out', (
    tester,
  ) async {
    final gate = Completer<void>();
    final stage = await pumpHome(
      tester,
      const HomeScreen(),
      signedOutApi: HomeApi(failing: true, gate: gate),
    );
    expect(find.text('More of what you like'), findsOneWidget);

    stage.container.read(authControllerProvider.notifier).signOut();
    await settle(tester);
    expect(find.text('More of what you like'), findsNothing);
    expect(find.byType(WaveSkeleton), findsWidgets);

    gate.complete();
    await settle(tester);
    expect(find.text('More of what you like'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('the chart plays, unfolds and the invitation signs in', (
    tester,
  ) async {
    final stage = await pumpHome(tester, const HomeScreen(), signedIn: false);
    expect(find.byType(TrackRow), findsNWidgets(9));
    await tester.tap(_in('Popular right now', find.text('See all')));
    await settle(tester);
    expect(find.byType(TrackRow), findsNWidgets(songs.length));

    final row = tester.widget<TrackRow>(find.byType(TrackRow).at(1));
    expect((row.index, row.track.id), (2, 's1'));
    expect(row.queue, songs);

    await tester.tap(find.text('Sign in with SoundCloud'));
    await settle(tester);
    expect(find.text('Or paste an OAuth token'), findsOneWidget);
    expect(stage.player.calls, isEmpty);
  });

  testWidgets('the signed-out page recovers from a failure', (tester) async {
    final stage = await pumpHome(
      tester,
      const HomeScreen(),
      api: HomeApi(failing: true),
      signedIn: false,
    );
    expect(find.text('Sign in with SoundCloud'), findsOneWidget);
    stage.api.failing = false;

    await tester.tap(find.text('Try again'));
    await settle(tester);

    expect(find.text('Popular right now'), findsOneWidget);
  });

  for (final signedIn in [true, false]) {
    testWidgets('fits the smallest window with large text, $signedIn', (
      tester,
    ) async {
      await pumpHome(
        tester,
        const HomeScreen(),
        signedIn: signedIn,
        size: const Size(704, 588),
        textScale: 1.5,
      );
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView).first, const Offset(0, -900));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
