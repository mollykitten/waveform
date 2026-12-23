import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/oauth_token.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/features/library/widgets/like_tile.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/view_mode.dart';
import 'package:waveform_app/shared/widgets/cover_art.dart';
import 'package:waveform_app/shared/widgets/track_row.dart';

import '../support/kit_finders.dart';
import 'library_stage.dart';

List<String> _rows(WidgetTester tester) => [
  for (final row in tester.widgetList<TrackRow>(find.byType(TrackRow)))
    row.track.id,
];

final _field = find.byType(TextField);

LibraryApi _api(int count) =>
    LibraryApi([for (var i = 0; i < count; i++) like(i)]);

void main() {
  testWidgets('shows the total, its length and when each was liked', (
    tester,
  ) async {
    await pumpLibrary(tester, _api(40));
    expect(find.text('40 tracks, 2 hours'), findsOneWidget);
    expect(find.text('today'), findsOneWidget);
    expect(find.text('yesterday'), findsOneWidget);
    expect(find.text('3 days ago'), findsOneWidget);
    expect(find.text('129K'), findsWidgets);
  });

  testWidgets('an unknown date is left empty', (tester) async {
    final api = _api(3);
    api.likes = [
      for (final track in mockUndated(api.likes.take(1))) track,
      ...api.likes.skip(1),
    ];
    await pumpLibrary(tester, api);
    expect(find.text('today'), findsNothing);
    expect(find.text('yesterday'), findsOneWidget);
  });

  testWidgets('skeletons first, then the list', (tester) async {
    final api = _api(3)..gate = Completer();
    await pumpLibrary(tester, api);
    expect(find.byType(WaveSkeleton), findsWidgets);
    expect(find.text('No likes yet'), findsNothing);
    api.gate!.complete();
    await settleLibrary(tester);
    expect(find.byType(WaveSkeleton), findsNothing);
    expect(_rows(tester), ['t0', 't1', 't2']);
  });

  testWidgets('no likes: one phrase and a way out', (tester) async {
    final stage = await pumpLibrary(tester, _api(0));
    expect(find.text('No likes yet'), findsOneWidget);
    expect(find.text('Play'), findsNothing);
    await tester.tap(find.text('Go explore'));
    await settleLibrary(tester);
    expect(stage.address, '/');
  });

  testWidgets('a failed load can be tried again', (tester) async {
    final api = _api(3)..failFrom = 0;
    await pumpLibrary(tester, api);
    expect(find.text("Couldn't load your likes"), findsOneWidget);
    api.failFrom = null;
    await tester.tap(find.text('Try again'));
    await settleLibrary(tester);
    expect(_rows(tester), hasLength(3));
  });

  testWidgets('an expired session asks to sign in', (tester) async {
    final api = _api(3)
      ..failFrom = 0
      ..error = const SessionExpiredException();
    await pumpLibrary(tester, api);
    expect(find.text('Your session has expired'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('signed out: the way in', (tester) async {
    final api = _api(3);
    await pumpLibrary(tester, api, signedIn: false);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.byType(TrackRow), findsNothing);
    expect(api.pages, 0);
  });

  testWidgets('scrolling reads the next page, and a failed one again', (
    tester,
  ) async {
    final api = _api(120)..failFrom = 1;
    await pumpLibrary(tester, api);
    expect(api.pages, lessThanOrEqualTo(3));
    expect(find.text('50+ tracks'), findsOneWidget);

    await tester.fling(
      find.byType(TrackRow).first,
      const Offset(0, -4000),
      9000,
    );
    await settleLibrary(tester);
    final asked = api.pages;
    expect(find.text("Couldn't load more likes."), findsOneWidget);
    await tester.drag(find.byType(TrackRow).last, const Offset(0, 60));
    await settleLibrary(tester);
    expect(api.pages, asked, reason: 'a failure waits for a click');

    api.failFrom = null;
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await settleLibrary(tester);
    expect(find.text("Couldn't load more likes."), findsNothing);
    expect(api.pages, greaterThan(asked));
  });

  for (final mode in ViewMode.values) {
    testWidgets('near the end one page comes, not all of them ($mode)', (
      tester,
    ) async {
      final api = _api(500);
      await pumpLibrary(tester, api, mode: mode);
      final before = api.pages;
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      // Close enough to ask, too far for the last item to be built.
      position.jumpTo(position.maxScrollExtent - 600);
      await settleLibrary(tester);
      expect(api.pages, before + 1);
    });
  }

  testWidgets('a window taller than the first page fills up', (tester) async {
    final api = _api(160);
    await pumpLibrary(tester, api, size: const Size(1184, 3000));
    expect(find.text('100+ tracks'), findsOneWidget);
  });

  testWidgets('a filter searches all likes and says how far it is', (
    tester,
  ) async {
    final api = _api(200);
    await pumpLibrary(tester, api);
    api.gate = Completer();
    await tester.enterText(_field, 'track 199');
    await tester.pump();
    expect(find.textContaining('Loading all your likes, 50'), findsOneWidget);
    expect(find.textContaining('Nothing matches'), findsNothing);
    api.gate!.complete();
    await settleLibrary(tester);
    expect(_rows(tester), ['t199']);
    expect(find.textContaining('Loading all'), findsNothing);
    expect(find.textContaining('200 tracks'), findsOneWidget);
  });

  testWidgets('a filter typed while a page is on its way still gets all', (
    tester,
  ) async {
    final api = _api(200)..gate = Completer();
    await pumpLibrary(tester, api);
    api.gate!.complete();
    await tester.pump();
    api.gate = Completer();
    // The list asks for page two by itself.
    await tester.fling(
      find.byType(TrackRow).first,
      const Offset(0, -2000),
      9000,
    );
    await settleLibrary(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 9000));
    await settleLibrary(tester);
    expect(api.pages, 2, reason: 'page two is on its way');
    await tester.enterText(_field, 'track 199');
    await tester.pump();
    expect(api.pages, 2);
    api.gate!.complete();
    api.gate = null;
    await settleLibrary(tester);
    expect(_rows(tester), ['t199']);
  });

  testWidgets('a filter that breaks off says so and goes on', (tester) async {
    final api = _api(200)..failFrom = 2;
    await pumpLibrary(tester, api);
    await tester.enterText(_field, 'track 199');
    await settleLibrary(tester);
    expect(find.textContaining('only 100 are here'), findsOneWidget);
    api.failFrom = null;
    await tester.tap(find.text('Try again'));
    await settleLibrary(tester);
    expect(_rows(tester), ['t199']);
  });

  testWidgets('nothing found: the filter can be cleared', (tester) async {
    await pumpLibrary(tester, _api(5));
    await tester.enterText(_field, 'zzz');
    await settleLibrary(tester);
    expect(find.text('Nothing matches “zzz”'), findsOneWidget);
    await tester.tap(find.text('Clear the filter'));
    await settleLibrary(tester);
    expect(_rows(tester), hasLength(5));
    expect(tester.widget<TextField>(_field).controller!.text, isEmpty);
  });

  testWidgets('genres are listed once all likes are in', (tester) async {
    final api = _api(120);
    // Only the last page knows this one.
    api.likes = [
      ...api.likes,
      for (final track in withGenre(like(500), 'Dub')) track,
    ];
    await pumpLibrary(tester, api);
    await tester.tap(find.text('All genres'));
    await settleLibrary(tester);
    expect(find.text('Dub'), findsOneWidget);
    await tester.tap(find.text('Dub'));
    await settleLibrary(tester);
    expect(_rows(tester), ['t500']);

    await tester.tap(find.text('Dub').first);
    await settleLibrary(tester);
    await tester.tap(find.text('All genres'));
    await settleLibrary(tester);
    expect(_rows(tester).first, 't0');
  });

  testWidgets('another order covers all likes', (tester) async {
    final api = _api(120);
    await pumpLibrary(tester, api);
    await tester.tap(find.text('Recently liked'));
    await settleLibrary(tester);
    await tester.tap(find.text('First liked'));
    await settleLibrary(tester);
    expect(_rows(tester).first, 't119');
  });

  testWidgets('play starts what is shown', (tester) async {
    final stage = await pumpLibrary(tester, _api(6));
    await tester.enterText(_field, 'track 3');
    await settleLibrary(tester);
    await tester.tap(find.text('Play'));
    expect(stage.player.calls, ['play t3']);
    expect(stage.player.queue!.map((t) => t.id), ['t3']);
  });

  testWidgets('shuffle all takes every like, filter or not', (tester) async {
    final stage = await pumpLibrary(tester, _api(130));
    await tester.tap(find.text('Shuffle all'));
    await settleLibrary(tester);
    expect(stage.player.queue, hasLength(130));
    expect(stage.player.queue!.map((t) => t.id).toSet(), hasLength(130));
    expect(stage.player.shuffled, isTrue);
  });

  testWidgets('shuffle all plays what there is when loading breaks off', (
    tester,
  ) async {
    final stage = await pumpLibrary(tester, _api(130)..failFrom = 1);
    await tester.tap(find.text('Shuffle all'));
    await settleLibrary(tester);
    expect(stage.player.queue, hasLength(50));
    expect(find.textContaining('only 50 are here'), findsOneWidget);
  });

  testWidgets('shuffle all gives way to a track picked meanwhile', (
    tester,
  ) async {
    final api = _api(130);
    final stage = await pumpLibrary(tester, api);
    api.gate = Completer();
    await tester.tap(find.text('Shuffle all'));
    await tester.pump();
    stage.player.pick(like(7));
    api.gate!.complete();
    await settleLibrary(tester);
    expect(stage.player.calls, isEmpty);
    expect(stage.player.shuffled, isFalse);
  });

  testWidgets('the failure is gone once scrolling has brought the rest', (
    tester,
  ) async {
    final api = _api(90)..failFrom = 1;
    await pumpLibrary(tester, api);
    await tester.tap(find.text('Shuffle all'));
    await settleLibrary(tester);
    expect(find.textContaining('only 50 are here'), findsOneWidget);
    api.failFrom = null;
    await tester.tap(iconButton('Refresh'));
    await settleLibrary(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -9000));
    await settleLibrary(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 9000));
    await settleLibrary(tester);
    expect(find.textContaining('90 tracks'), findsOneWidget);
    expect(find.textContaining('are here'), findsNothing);
  });

  testWidgets('another account gets its own likes', (tester) async {
    final stage = await pumpLibrary(
      tester,
      _api(3),
      otherApi: LibraryApi([like(77)]),
    );
    expect(_rows(tester), ['t0', 't1', 't2']);
    // The shell keeps the source of the data in use, signed in or not.
    ProviderScope.containerOf(
      tester.element(find.byType(CustomScrollView)),
    ).listen(soundcloudApiProvider, (_, _) {});
    stage.signInAs(null);
    await settleLibrary(tester);
    stage.signInAs('other');
    await settleLibrary(tester);
    expect(_rows(tester), ['t77']);
  });

  testWidgets('new likes: on opening, on return and on demand', (tester) async {
    final api = _api(3);
    final stage = await pumpLibrary(tester, api);
    expect(stage.liked.recent, 1);
    api.likes = [like(9), ...api.likes];
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settleLibrary(tester);
    expect(stage.liked.recent, 2);
    expect(_rows(tester).first, 't9');

    api.likes = [like(8), ...api.likes];
    await tester.tap(iconButton('Refresh'));
    await settleLibrary(tester);
    expect(stage.liked.full, 1);
    expect(_rows(tester).first, 't8');
  });

  group('2000 likes', () {
    for (final mode in ViewMode.values) {
      testWidgets('$mode builds only what is in sight', (tester) async {
        final type = mode == ViewMode.tiles ? LikeTile : TrackRow;
        await pumpLibrary(tester, _api(2000), mode: mode);
        await tester.enterText(_field, 'track');
        for (var i = 0; i < 12; i++) {
          await settleLibrary(tester);
        }
        expect(find.textContaining('2000 tracks'), findsOneWidget);
        expect(find.byType(type).evaluate().length, lessThan(60));

        final position = tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byType(CustomScrollView),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();
        expect(find.byType(type).evaluate().length, lessThan(60));
        expect(find.text('Track 1999'), findsOneWidget);
      });
    }
  });

  group('tiles', () {
    testWidgets('hover shows play, which starts the likes from there', (
      tester,
    ) async {
      final stage = await pumpLibrary(tester, _api(6), mode: ViewMode.tiles);
      final tile = find.byType(LikeTile).at(1);
      final reveal = find.descendant(
        of: tile,
        matching: find.byType(HoverReveal),
      );
      expect(tester.widget<HoverReveal>(reveal).visible, isFalse);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(
        tester.getCenter(
          find.descendant(of: tile, matching: find.byType(CoverArt)),
        ),
      );
      await tester.pump();
      expect(tester.widget<HoverReveal>(reveal).visible, isTrue);

      await tester.tap(
        find.descendant(of: tile, matching: find.byType(WavePlayButton)),
      );
      await tester.pump();
      expect(stage.player.calls, ['play t1']);
      expect(stage.player.queue, hasLength(6));

      await tester.tap(
        find.descendant(of: tile, matching: find.byType(WavePlayButton)),
      );
      expect(stage.player.calls.last, 'toggle');
    });

    testWidgets('the cover opens the track', (tester) async {
      final stage = await pumpLibrary(tester, _api(6), mode: ViewMode.tiles);
      await tester.tapAt(
        tester.getTopLeft(find.byType(CoverArt).at(2)) + const Offset(12, 12),
      );
      await settleLibrary(tester);
      expect(stage.address, '/track/t2');
    });

    testWidgets('a right click opens the track menu', (tester) async {
      await pumpLibrary(tester, _api(6), mode: ViewMode.tiles);
      await tester.tap(find.text('Track 2'), buttons: kSecondaryButton);
      await settleLibrary(tester);
      expect(find.text('Play next'), findsOneWidget);
    });

    testWidgets('the button switches to a list and back', (tester) async {
      await pumpLibrary(tester, _api(6), mode: ViewMode.tiles);
      await tester.tap(iconButton('Show as a list'));
      await settleLibrary(tester);
      expect(find.byType(TrackRow), findsWidgets);
      await tester.tap(iconButton('Show as tiles'));
      await settleLibrary(tester);
      expect(find.byType(LikeTile), findsWidgets);
    });
  });

  testWidgets('the playing like is marked', (tester) async {
    await pumpLibrary(
      tester,
      _api(4),
      player: PlayerState(track: like(2), isPlaying: true),
    );
    expect(find.bySemanticsLabel('Pause Track 2'), findsOneWidget);
  });
}
