import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/features/artist/widgets/artist_header.dart';
import 'package:waveform_app/features/artist/widgets/artist_rail.dart';
import 'package:waveform_app/shared/models/artist.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/track_row.dart';

import '../recommendations/support.dart' show realTrack;
import '../support/kit_finders.dart';
import '../support/page_harness.dart';

const _marta = Artist(
  id: '5',
  handle: 'marta',
  name: 'Marta Quill',
  followers: 18400,
  followingsCount: 212,
  trackCount: 37,
  verified: true,
  description: 'Lisbon. Synths and field recordings.',
);

Collection _album(String title) => Collection(
  id: 'album-$title',
  title: title,
  subtitle: 'Album, 2026',
  kind: CollectionKind.album,
);

ArtistProfile _full() => profileOf(
  _marta,
  tracks: [for (var i = 1; i <= 8; i++) realTrack('t$i')],
  popular: [for (var i = 1; i <= 7; i++) realTrack('p$i')],
  albums: [_album('Windows')],
  playlists: [_album('Mixtape')],
  similar: const [
    Artist(id: '9', handle: 'halla', name: 'Halla', followers: 1),
  ],
  links: const [(title: 'Website', url: 'https://example.com')],
);

PageApi _api(ArtistProfile profile) => PageApi()
  ..onArtist = ((handle) async => handle == 'marta'
      ? profile
      : profileOf(Artist(id: '1', handle: handle, followers: 0)));

Finder _header(Finder what) =>
    find.descendant(of: find.byType(ArtistHeader), matching: what);

void main() {
  testWidgets('tells who the artist is, with real numbers', (tester) async {
    await openPage(tester, _api(_full()), '/artist/marta');
    expect(find.text('Marta Quill'), findsOneWidget);
    expect(find.byTooltip('Verified'), findsNothing);
    expect(find.bySemanticsLabel('Verified'), findsOneWidget);
    for (final stat in ['18.4K followers', '212 following', '37 tracks']) {
      expect(find.text(stat, findRichText: true), findsOneWidget);
    }
    expect(find.text(_marta.description, findRichText: true), findsOneWidget);
    expect(find.text('Website'), findsOneWidget);
    await closePage(tester);
  });

  testWidgets('plays the popular tracks and pauses them', (tester) async {
    final h = await openPage(tester, _api(_full()), '/artist/marta');
    expect(find.byType(TrackRow), findsNWidgets(5));
    await tester.tap(_header(find.text('Play')));
    await settle(tester);
    expect(h.player.track?.id, 'p1');
    expect(h.controls.queueSnapshot, hasLength(7));
    await tester.tap(_header(find.text('Pause')));
    await settle(tester);
    expect(h.player.isPlaying, isFalse);
    await closePage(tester);
  });

  testWidgets('follow, and a failure is taken back', (tester) async {
    final api = _api(_full());
    await openPage(tester, api, '/artist/marta');
    await tester.tap(_header(find.text('Follow')));
    await settle(tester);
    expect(_header(find.text('Following')), findsOneWidget);
    api.outcome = LikeOutcome.failed;
    await tester.tap(_header(find.text('Following')));
    await settle(tester);
    expect(_header(find.text('Following')), findsOneWidget);
    expect(find.text("Couldn't save your follow"), findsOneWidget);
    expect(api.writes, ['follow 5 true', 'follow 5 false']);
    await closePage(tester);
  });

  testWidgets('signed out, Follow offers to sign in', (tester) async {
    final api = _api(_full());
    await openPage(tester, api, '/artist/marta', signedIn: false);
    await tester.tap(_header(find.text('Follow')));
    await settle(tester);
    expect(
      find.text('Use your SoundCloud account. A free one is enough.'),
      findsOneWidget,
    );
    expect(api.writes, isEmpty);
    await closePage(tester);
  });

  testWidgets('no Follow on the own page', (tester) async {
    await openPage(tester, _api(_full()), '/artist/marta', userId: '5');
    expect(_header(find.text('Follow')), findsNothing);
    await closePage(tester);
  });

  testWidgets('station and link', (tester) async {
    final api = _api(_full())..station = [realTrack('s1')];
    final h = await openPage(tester, api, '/artist/marta');
    await tester.tap(_header(find.text('Station')));
    await settle(tester);
    expect(api.stations, ['soundcloud:system-playlists:artist-stations:5']);
    expect(h.player.track?.id, 's1');
    await tester.tap(iconButton('More').first);
    await settle(tester);
    expect(find.text('Open on SoundCloud'), findsOneWidget);
    await tester.tap(find.text('Copy link'));
    await settle(tester);
    expect(h.copied, ['https://soundcloud.com/marta']);
    await closePage(tester);
  });

  testWidgets('tabs and See all', (tester) async {
    final api = _api(_full())..reposts = [realTrack('r1')];
    await openPage(tester, api, '/artist/marta');
    Finder tab(String name) => find
        .descendant(of: find.byType(WaveTabs), matching: find.text(name))
        .last;
    await tester.tap(find.text('See all').first);
    await settle(tester);
    expect(find.byType(TrackRow), findsNWidgets(8));
    await tester.tap(tab('Albums'));
    await settle(tester);
    expect(find.text('Windows'), findsOneWidget);
    await tester.tap(tab('Playlists'));
    await settle(tester);
    expect(find.text('Mixtape'), findsOneWidget);
    await tester.tap(tab('Reposts'));
    await settle(tester);
    expect(find.widgetWithText(TrackRow, 'track r1'), findsOneWidget);
    await tester.tap(tab('All'));
    await settle(tester);
    expect(find.text('Popular'), findsOneWidget);
    expect(find.text('Releases'), findsOneWidget);
    await closePage(tester);
  });

  testWidgets('the right column: similar artists and reposts', (tester) async {
    final api = _api(_full())..reposts = [realTrack('r1'), realTrack('r2')];
    final h = await openPage(tester, api, '/artist/marta');
    Finder rail(Finder what) =>
        find.descendant(of: find.byType(ArtistRail), matching: what);
    await tester.tap(rail(find.text('Follow')));
    await settle(tester);
    expect(api.writes, ['follow 9 true']);
    await tester.tap(rail(find.text('track r2')));
    await settle(tester);
    expect(h.player.track?.id, 'r2');
    expect(h.controls.queueSnapshot, hasLength(2));
    await tester.tap(rail(find.text('Halla')));
    await settle(tester);
    expect(h.path, '/artist/halla');
    await closePage(tester);
  });

  testWidgets('without popular tracks the newest take their place', (
    tester,
  ) async {
    await openPage(
      tester,
      _api(profileOf(_marta, tracks: [realTrack('t1')])),
      '/artist/marta',
    );
    expect(find.text('Popular'), findsNothing);
    expect(find.byType(TrackRow), findsOneWidget);
    expect(find.text('Releases'), findsNothing);
    await closePage(tester);
  });

  testWidgets('an artist without tracks', (tester) async {
    await openPage(tester, _api(profileOf(_marta)), '/artist/marta');
    expect(find.text('No tracks yet'), findsOneWidget);
    expect(_header(find.text('Play')), findsNothing);
    expect(_header(find.text('Station')), findsNothing);
    expect(_header(find.text('Follow')), findsOneWidget);
    for (final (tab, text) in [
      ('Tracks', 'No tracks yet'),
      ('Albums', 'No albums yet'),
      ('Playlists', 'No playlists yet'),
      ('Reposts', 'No reposts yet'),
    ]) {
      await tester.tap(find.text(tab).last);
      await settle(tester);
      expect(find.text(text), findsOneWidget);
    }
    await closePage(tester);
  });

  testWidgets('loading, failure and another try', (tester) async {
    final first = Completer<ArtistProfile>();
    var down = true;
    final api = PageApi()
      ..onArtist = (_) => down ? first.future : Future.value(_full());
    await openPage(tester, api, '/artist/marta');
    expect(find.byType(WaveSkeleton), findsWidgets);
    first.completeError(Exception('SECRET'));
    await settle(tester);
    expect(find.text("Couldn't load this artist"), findsOneWidget);
    expect(find.textContaining('SECRET'), findsNothing);
    down = false;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('Marta Quill'), findsOneWidget);
    await closePage(tester);
  });

  for (final size in const [Size(1440, 900), Size(584, 640), Size(704, 640)]) {
    testWidgets('long texts fit at $size', (tester) async {
      final long = 'A very long name indeed ' * 6;
      await openPage(
        tester,
        _api(
          profileOf(
            Artist(
              id: '5',
              handle: 'marta',
              name: long,
              followers: 123456789,
              followingsCount: 123456,
              trackCount: 12345,
              verified: true,
              description: long * 10,
            ),
            popular: [realTrack('p1', artist: long)],
            similar: [Artist(id: '9', handle: 'x', name: long, followers: 1)],
            links: [
              for (var i = 0; i < 8; i++)
                (title: 'Link number $i', url: 'https://example.com/$i'),
            ],
          ),
        ),
        '/artist/marta',
        size: size,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Show more'), findsOneWidget);
      await closePage(tester);
    });
  }
}
