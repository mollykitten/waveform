import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/features/auth/login_dialog.dart';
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

  testWidgets('the wave button is there and names what it does', (
    tester,
  ) async {
    await pumpHome(tester, const HomeScreen());

    expect(
      find.descendant(
        of: find.byType(WaveTile),
        matching: _play('Play My wave'),
      ),
      findsOneWidget,
    );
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
    expect(Uri.decodeComponent(stage.place), '/artist/Jun Arai');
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

  testWidgets('the chart plays, unfolds and the invitation signs in', (
    tester,
  ) async {
    final stage = await pumpHome(tester, const HomeScreen(), signedIn: false);
    expect(find.byType(TrackRow), findsNWidgets(9));
    await tester.tap(_in('Popular right now', find.text('See all')));
    await settle(tester);
    expect(find.byType(TrackRow), findsNWidgets(songs.length));

    final row = tester.widget<TrackRow>(find.byType(TrackRow).at(1));
    expect((row.index, row.track.id, row.queue), (2, 's1', songs));

    await tester.tap(find.text('Sign in with SoundCloud'));
    await settle(tester);
    expect(find.byType(LoginDialog), findsOneWidget);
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
