import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/features/library/widgets/collection_line.dart';
import 'package:waveform_app/shared/mock/mock_data.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/view_mode.dart';
import 'package:waveform_app/shared/widgets/collection_card.dart';
import 'package:waveform_app/shared/widgets/track_row.dart';

import '../support/kit_finders.dart';
import 'library_stage.dart';

final _field = find.byType(TextField);

List<Collection> _sets(int count, {CollectionTarget? target}) => [
  for (var i = 0; i < count; i++)
    Collection(
      id: 's$i',
      title: 'Set $i',
      subtitle: target == null ? 'mira' : 'following',
      kind: CollectionKind.playlist,
      trackCount: target == null ? 7 : 0,
      target: target ?? CollectionTarget.playlist,
      handle: 'h$i',
    ),
];

void main() {
  testWidgets('a saved ?tab=stations link opens playlists', (tester) async {
    await pumpLibrary(tester, LibraryApi([]), tab: 'stations');
    expect(find.text('Stations'), findsNothing);
    expect(find.text(Mock.playlists.first.title), findsWidgets);
  });

  testWidgets('own playlists and liked ones are apart', (tester) async {
    final api = LibraryApi([])
      ..data = libraryOf(
        playlists: _sets(2),
        likedPlaylists: const [
          Collection(
            id: 'x',
            title: 'Other',
            subtitle: 'jun',
            kind: CollectionKind.playlist,
          ),
        ],
      );
    await pumpLibrary(tester, api, tab: 'playlists', mode: ViewMode.tiles);
    expect(find.text('3 playlists, 2 made by you'), findsOneWidget);
    expect(find.text('Made by you'), findsOneWidget);
    expect(find.text('Liked playlists'), findsOneWidget);
    expect(find.text('7 tracks'), findsNWidgets(2));
    expect(find.text('jun'), findsOneWidget);
  });

  testWidgets('a tab changes the address, the address changes the tab', (
    tester,
  ) async {
    final stage = await pumpLibrary(tester, LibraryApi([like(1)]));
    await tester.tap(find.text('Albums').last);
    await settleLibrary(tester);
    expect(stage.uri, '/library?tab=albums');
    expect(find.text(Mock.albums.first.title), findsOneWidget);

    stage.router.go('/library?tab=history');
    await settleLibrary(tester);
    expect(find.text('What you played last'), findsOneWidget);
    expect(find.byType(TrackRow), findsWidgets);
  });

  testWidgets('the filter narrows a tab down and is forgotten by the next', (
    tester,
  ) async {
    await pumpLibrary(tester, LibraryApi([like(1)]), tab: 'playlists');
    await tester.enterText(_field, 'DRIVES');
    await settleLibrary(tester);
    expect(find.byType(CollectionLine), findsOneWidget);
    await tester.enterText(_field, 'zzz');
    await settleLibrary(tester);
    expect(find.text('Nothing matches “zzz”'), findsOneWidget);

    await tester.tap(find.text('Albums').last);
    await settleLibrary(tester);
    expect(find.byType(CollectionLine), findsNWidgets(Mock.albums.length));
    expect(tester.widget<TextField>(_field).controller!.text, isEmpty);
  });

  testWidgets('history filters too and has no tiles', (tester) async {
    final api = LibraryApi([])..data = libraryOf(history: [like(1), like(2)]);
    final stage = await pumpLibrary(
      tester,
      api,
      tab: 'history',
      mode: ViewMode.tiles,
    );
    expect(iconButton('Show as a list'), findsNothing);
    await tester.enterText(_field, 'track 2');
    await settleLibrary(tester);
    expect(find.byType(TrackRow), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Play Track 2'));
    expect(stage.player.calls, ['play t2']);
  });

  testWidgets('tiles and rows open what they show', (tester) async {
    final api = LibraryApi([])..data = libraryOf(playlists: _sets(2));
    final stage = await pumpLibrary(tester, api, tab: 'playlists');
    await tester.tap(find.text('Set 1'));
    await settleLibrary(tester);
    expect(stage.address, '/playlist/s1');
  });

  testWidgets('a row plays without opening', (tester) async {
    final api = LibraryApi([])..data = libraryOf(playlists: _sets(2));
    final stage = await pumpLibrary(tester, api, tab: 'playlists');
    // The button takes clicks only while it is seen.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('Set 1')));
    await settleLibrary(tester);
    await tester.tap(find.bySemanticsLabel('Play Set 1'));
    await settleLibrary(tester);
    expect(api.played, ['s1']);
    expect(stage.player.calls, ['play t1']);
    expect(stage.address, '/library');
  });

  testWidgets('followed artists open their pages', (tester) async {
    final api = LibraryApi([])
      ..data = libraryOf(following: _sets(3, target: CollectionTarget.artist));
    final stage = await pumpLibrary(
      tester,
      api,
      tab: 'following',
      mode: ViewMode.tiles,
    );
    expect(find.text('following'), findsNothing);
    await tester.tap(find.text('Set 2'));
    await settleLibrary(tester);
    expect(stage.address, '/artist/h2');
  });

  for (final (tab, title) in [
    ('playlists', 'No playlists yet'),
    ('albums', 'No albums yet'),
    ('following', 'You follow no one yet'),
    ('history', 'No history yet'),
  ]) {
    testWidgets('$tab: empty, with one action', (tester) async {
      final api = LibraryApi([])..data = libraryOf();
      final stage = await pumpLibrary(tester, api, tab: tab);
      expect(find.text(title), findsOneWidget);
      await tester.tap(find.text('Go explore'));
      await settleLibrary(tester);
      expect(stage.address, '/');
    });
  }

  testWidgets('a failure can be tried again; the likes are not touched', (
    tester,
  ) async {
    final api = LibraryApi([like(1)])..libraryError = StateError('offline');
    await pumpLibrary(tester, api, tab: 'albums');
    expect(find.text("Couldn't load your library"), findsOneWidget);
    api.libraryError = null;
    await tester.tap(find.text('Try again'));
    await settleLibrary(tester);
    expect(find.text(Mock.albums.first.title), findsOneWidget);
  });

  testWidgets('a retry that failed is over, though Riverpod goes on', (
    tester,
  ) async {
    final api = LibraryApi([])..libraryError = Exception('offline');
    await pumpLibrary(tester, api, tab: 'albums', retries: true);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byType(WaveSpinner), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('another account never sees the sets of the last one', (
    tester,
  ) async {
    final other = LibraryApi([])
      ..gate = Completer()
      ..libraryError = StateError('offline');
    final stage = await pumpLibrary(
      tester,
      LibraryApi([]),
      tab: 'albums',
      otherApi: other,
    );
    final first = find.text(Mock.albums.first.title);
    final count = find.textContaining(RegExp(r'^\d+ albums?$'));
    expect(first, findsOneWidget);
    expect(count, findsOneWidget);
    stage.signInAs('other');
    await settleLibrary(tester);
    expect(first, findsNothing);
    expect(count, findsNothing);
    other.gate!.complete();
    await settleLibrary(tester);
    expect(first, findsNothing);
    expect(count, findsNothing);
    expect(find.text("Couldn't load your library"), findsOneWidget);
  });

  testWidgets('skeletons while loading', (tester) async {
    final api = LibraryApi([])..gate = Completer();
    await pumpLibrary(tester, api, tab: 'albums', mode: ViewMode.tiles);
    expect(find.byType(WaveSkeleton), findsWidgets);
    api.gate!.complete();
    await settleLibrary(tester);
    expect(find.byType(WaveSkeleton), findsNothing);
  });

  for (final mode in ViewMode.values) {
    testWidgets('1000 sets as $mode build only what is in sight', (
      tester,
    ) async {
      final api = LibraryApi([])..data = libraryOf(albums: _sets(1000));
      await pumpLibrary(tester, api, tab: 'albums', mode: mode);
      final type = mode == ViewMode.tiles ? CollectionCard : CollectionLine;
      expect(find.byType(type).evaluate().length, inInclusiveRange(5, 60));
    });
  }

  for (final width in [704.0, 1184.0]) {
    for (final mode in ViewMode.values) {
      testWidgets('long and Cyrillic names fit $width as $mode', (
        tester,
      ) async {
        const long =
            'Очень длинное название, которое не влезет ни в одну '
            'колонку этого экрана и должно обрываться многоточием';
        final api = LibraryApi([like(1, title: long, artist: long)])
          ..data = libraryOf(
            playlists: const [
              Collection(
                id: 'a',
                title: long,
                subtitle: long,
                kind: CollectionKind.playlist,
                trackCount: 1200,
              ),
            ],
          );
        final stage = await pumpLibrary(
          tester,
          api,
          size: Size(width, 640),
          mode: mode,
        );
        expect(tester.takeException(), isNull);
        stage.router.go('/library?tab=playlists');
        await settleLibrary(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
