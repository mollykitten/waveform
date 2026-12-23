import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/followed_users.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/features/library/widgets/collection_line.dart';
import 'package:waveform_app/features/omnibox/omnibox_providers.dart';
import 'package:waveform_app/features/omnibox/recent_queries.dart';
import 'package:waveform_app/features/search/best_match_card.dart';
import 'package:waveform_app/features/search/search_screen.dart';
import 'package:waveform_app/shared/models/artist.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/view_mode.dart';
import 'package:waveform_app/shared/widgets/collection_card.dart';
import 'package:waveform_app/shared/widgets/track_row.dart';

import '../library/library_stage.dart' show like;
import '../support/kit_finders.dart';
import '../support/page_stage.dart';

Artist _artist(int i, {String? name}) => Artist(
  id: 'a$i',
  handle: 'handle-$i',
  name: name ?? 'Person $i',
  followers: 6120,
  verified: i == 0,
);

List<Collection> _sets(String name, int count) => [
  for (var i = 0; i < count; i++)
    Collection(
      id: '$name$i',
      title: '$name $i',
      subtitle: 'mira',
      kind: name == 'Album' ? CollectionKind.album : CollectionKind.playlist,
    ),
];

class _Api extends MockSoundcloudApi {
  _Api({this.tracks = 12, this.people = 12, this.sets = 12, this.artistName});

  final int tracks;
  final int people;
  final int sets;
  final String? artistName;
  Object? error;
  Completer<void>? gate;
  final asked = <String>[];

  @override
  Future<SearchResults> search(String query) async {
    asked.add(query);
    await gate?.future;
    if (error case final error?) throw error;
    return (
      tracks: [for (var i = 0; i < tracks; i++) like(i)],
      artists: [
        for (var i = 0; i < people; i++)
          _artist(i, name: i == 0 ? artistName : null),
      ],
      playlists: _sets('Playlist', sets),
      albums: _sets('Album', sets),
    );
  }

  @override
  Future<ArtistProfile> artistProfile(String handle) async => (
    artist: _artist(0),
    tracks: [like(1)],
    albums: const <Collection>[],
    playlists: const <Collection>[],
    popular: [like(70), like(71)],
    similar: const <Artist>[],
    links: const <ArtistLink>[],
  );
}

class _Follows extends FollowedUsersController {
  final toggled = <String>[];

  @override
  Set<String> build() => const {};

  @override
  Future<LikeOutcome> toggle(String userId) async {
    toggled.add(userId);
    state = {...state, userId};
    return LikeOutcome.ok;
  }
}

class _Recent extends RecentQueriesController {
  @override
  List<String> build() => ['rinse 14 march', 'халоген'];
}

class _View extends ViewModeController {
  @override
  ViewMode build() => ViewMode.tiles;
}

late _Follows _follows;

Future<PageStage> _pump(
  WidgetTester tester,
  _Api api, {
  String query = 'person 0',
  Size size = const Size(1440, 1400),
  bool signedIn = true,
}) {
  _follows = _Follows();
  return pumpPage(
    tester,
    location: '/search?q=${Uri.encodeQueryComponent(query)}',
    path: '/search',
    build: (state) => SearchScreen(query: state.uri.queryParameters['q'] ?? ''),
    api: api,
    size: size,
    signedIn: signedIn,
    overrides: [
      followedUsersProvider.overrideWith(() => _follows),
      recentQueriesProvider.overrideWith(_Recent.new),
      viewModeProvider.overrideWith(_View.new),
    ],
    settle: api.gate == null,
  );
}

Future<void> _tab(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(of: find.byType(WaveTabs), matching: find.text(name)).last,
  );
  await settlePage(tester);
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SearchScreen)));

void main() {
  testWidgets('all: a best match and the first of every kind', (tester) async {
    await _pump(tester, _Api());
    expect(find.text('Best match'), findsOneWidget);
    expect(find.text('Artist, 6.12K followers'), findsOneWidget);
    expect(find.byType(TrackRow), findsNWidgets(5));
    expect(find.text('See all'), findsNWidgets(4));
    // One line of each, however many were found.
    final tops = {
      for (final card in find.byType(CollectionCard).evaluate())
        tester.getTopLeft(find.byWidget(card.widget)).dy,
    };
    expect(tops, hasLength(3));
  });

  testWidgets('see all opens the tab of its kind', (tester) async {
    await _pump(tester, _Api());
    await tester.tap(find.text('See all').at(1));
    await settlePage(tester);
    expect(tester.widget<WaveTabs>(find.byType(WaveTabs)).current, 2);
    expect(find.text('6.12K followers'), findsWidgets);
  });

  testWidgets('tracks play within the results', (tester) async {
    final stage = await _pump(tester, _Api());
    await _tab(tester, 'Tracks');
    expect(find.byType(TrackRow), findsNWidgets(12));
    await tester.tap(find.bySemanticsLabel('Play Track 3'));
    expect(stage.player.calls, ['play t3']);
    expect(stage.player.queue, hasLength(12));
  });

  testWidgets('people: verified, followers, and the way to the page', (
    tester,
  ) async {
    final stage = await _pump(tester, _Api());
    await _tab(tester, 'People');
    expect(find.byType(VerifiedMark), findsOneWidget);
    await tester.tap(find.text('Person 3'));
    await settlePage(tester);
    expect(stage.address, '/artist/handle-3');
  });

  for (final (tab, name) in [('Playlists', 'Playlist'), ('Albums', 'Album')]) {
    testWidgets('$tab as tiles and as a list', (tester) async {
      final stage = await _pump(tester, _Api());
      expect(iconButton('Show as a list'), findsNothing);
      await _tab(tester, tab);
      expect(find.byType(CollectionCard), findsNWidgets(12));
      await tester.tap(iconButton('Show as a list'));
      await settlePage(tester);
      expect(find.byType(CollectionLine), findsNWidgets(12));
      await tester.tap(find.text('$name 2'));
      await settlePage(tester);
      expect(stage.address, '/playlist/${name}2');
    });
  }

  group('best match', () {
    testWidgets('an artist plays the popular tracks', (tester) async {
      final stage = await _pump(tester, _Api());
      await tester.tap(find.text('Play'));
      await settlePage(tester);
      expect(stage.player.calls, ['play t70']);
      expect(stage.player.queue, hasLength(2));
    });

    testWidgets('an artist can be followed', (tester) async {
      await _pump(tester, _Api());
      await tester.tap(find.text('Follow'));
      await settlePage(tester);
      expect(_follows.toggled, ['a0']);
      expect(find.text('Following'), findsOneWidget);
    });

    testWidgets('signed out, follow asks to sign in', (tester) async {
      await _pump(tester, _Api(), signedIn: false);
      await tester.tap(find.text('Follow'));
      await settlePage(tester);
      expect(_follows.toggled, isEmpty);
      expect(find.byType(BestMatchCard), findsOneWidget);
      expect(find.textContaining('Sign in'), findsWidgets);
    });

    testWidgets('a track plays, pauses and opens', (tester) async {
      final stage = await _pump(tester, _Api(), query: 'track 0');
      expect(find.text('Track by Ines Okafor'), findsOneWidget);
      expect(find.text('Follow'), findsNothing);
      await tester.tap(find.text('Play'));
      await tester.pump();
      expect(stage.player.queue, hasLength(12));
      await tester.tap(find.text('Pause'));
      expect(stage.player.calls, ['play t0', 'toggle']);
      await tester.tap(
        find.descendant(
          of: find.byType(BestMatchCard),
          matching: find.text('Track 0'),
        ),
      );
      await settlePage(tester);
      expect(stage.address, '/track/t0');
    });

    testWidgets('an album plays', (tester) async {
      final stage = await _pump(tester, _Api(), query: 'album 0');
      expect(find.text('Album by mira'), findsOneWidget);
      await tester.tap(find.text('Play'));
      await settlePage(tester);
      final set = await _Api().allPlaylistTracks('a0');
      expect(stage.player.calls, ['play ${set.first.id}']);
      expect(stage.player.queue, hasLength(set.length));
    });
  });

  testWidgets('a recent search runs again and fills the field', (tester) async {
    final api = _Api();
    final stage = await _pump(tester, api);
    await tester.tap(find.text('халоген'));
    await settlePage(tester);
    expect(api.asked, ['person 0', 'халоген']);
    expect(Uri.parse(stage.uri).queryParameters['q'], 'халоген');
    final container = _container(tester);
    expect(container.read(omniboxControllerProvider).text, 'халоген');
    expect(container.read(recentQueriesProvider).first, 'халоген');

    await tester.tap(find.text('Clear').first);
    await tester.pump();
    expect(find.text('Recent searches'), findsNothing);
  });

  testWidgets('no query: a hint that opens the search', (tester) async {
    final api = _Api();
    await _pump(tester, api, query: ' ');
    expect(api.asked, isEmpty);
    await tester.tap(find.text('Search'));
    expect(_container(tester).read(omniboxOpenProvider), isTrue);
  });

  testWidgets('nothing found at all', (tester) async {
    await _pump(tester, _Api(tracks: 0, people: 0, sets: 0), query: 'zzz');
    expect(find.text('Nothing found for “zzz”'), findsOneWidget);
    await tester.tap(find.text('Change the search'));
    expect(_container(tester).read(omniboxOpenProvider), isTrue);
  });

  testWidgets('nothing of one kind leads back to the rest', (tester) async {
    await _pump(tester, _Api(people: 0));
    await _tab(tester, 'People');
    expect(find.text('No people found for “person 0”'), findsOneWidget);
    await tester.tap(find.text('Show all results'));
    await settlePage(tester);
    expect(find.byType(TrackRow), findsWidgets);
  });

  testWidgets('skeletons, then a failure that can be retried', (tester) async {
    final api = _Api()
      ..gate = Completer()
      ..error = StateError('offline');
    await _pump(tester, api);
    expect(find.byType(WaveSkeleton), findsWidgets);
    api.gate!.complete();
    await settlePage(tester);
    expect(find.text("Couldn't search SoundCloud"), findsOneWidget);
    api.error = null;
    await tester.tap(find.text('Try again'));
    await settlePage(tester);
    expect(find.text('Best match'), findsOneWidget);
  });

  testWidgets('a long Cyrillic name fits a narrow window', (tester) async {
    final name = 'Очень длинное имя исполнителя ' * 5;
    await _pump(
      tester,
      _Api(artistName: name),
      query: 'очень',
      size: const Size(704, 640),
    );
    expect(find.text('Follow'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
