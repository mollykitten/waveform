import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/features/playlist/playlist_screen.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/ambient_backdrop.dart';
import 'package:waveform_app/shared/widgets/cover_hero.dart';
import 'package:waveform_app/shared/widgets/track_row.dart';

import '../library/library_stage.dart' show like;
import '../support/page_stage.dart';

class _Api extends MockSoundcloudApi {
  _Api({
    this.total = 3,
    int? filled,
    this.kind = CollectionKind.playlist,
    this.title = 'Night trains',
  }) : filled = filled ?? total;

  final int total;
  final int filled;
  final CollectionKind kind;
  final String title;
  Object? error;
  Object? restError;
  Completer<void>? gate;
  Completer<void>? restGate;
  int wholeLoads = 0;
  String? relatedTo;

  @override
  Future<PlaylistDetail> playlist(String id) async {
    await gate?.future;
    if (error case final error?) throw error;
    return (
      playlist: Collection(
        id: id,
        title: title,
        subtitle: 'mira',
        kind: kind,
        trackCount: total,
      ),
      tracks: [for (var i = 0; i < filled; i++) like(i)],
    );
  }

  @override
  Future<List<Track>> allPlaylistTracks(String id) async {
    wholeLoads++;
    await restGate?.future;
    if (restError case final error?) throw error;
    return [for (var i = 0; i < total; i++) like(i)];
  }

  @override
  Future<List<Track>> relatedTracks(String id) async {
    relatedTo = id;
    // One of the playlist's own among them.
    return [like(0), for (var i = 9000; i < 9009; i++) like(i)];
  }
}

Future<PageStage> _pump(
  WidgetTester tester,
  _Api api, {
  Size size = const Size(1440, 900),
  bool settle = true,
}) => pumpPage(
  tester,
  location: '/playlist/p1',
  path: '/playlist/:id',
  build: (state) => PlaylistScreen(id: state.pathParameters['id']!),
  api: api,
  size: size,
  settle: settle,
);

void main() {
  testWidgets('says what it is, whose, how many and how long', (tester) async {
    await _pump(tester, _Api());
    expect(find.text('Playlist by mira'), findsOneWidget);
    expect(find.text('Night trains'), findsOneWidget);
    expect(find.text('3 tracks, 9 minutes'), findsOneWidget);
    expect(find.byType(TrackRow), findsNWidgets(3));
    expect(find.byType(AmbientBackdrop), findsNothing);
  });

  testWidgets('an album is called one', (tester) async {
    await _pump(tester, _Api(kind: CollectionKind.album));
    expect(find.text('Album by mira'), findsOneWidget);
  });

  testWidgets('the cover can land before the playlist is loaded', (
    tester,
  ) async {
    final api = _Api()..gate = Completer();
    await _pump(tester, api, settle: false);
    final hero = tester.widget<CoverHero>(find.byType(CoverHero));
    expect(hero.tag, 'cover-playlist-p1');
    expect(hero.page, isTrue);
    final before = tester.getRect(find.byType(CoverHero).first);
    api.gate!.complete();
    await settlePage(tester);
    expect(tester.getRect(find.byType(CoverHero).first), before);
    expect(find.byType(WaveSkeleton), findsNothing);
  });

  testWidgets('play starts from the top', (tester) async {
    final stage = await _pump(tester, _Api());
    await tester.tap(find.text('Play'));
    expect(stage.player.calls, ['play t0']);
    expect(stage.player.queue, hasLength(3));
  });

  testWidgets('the tracks SoundCloud left out are loaded too', (tester) async {
    final api = _Api(total: 30, filled: 5)..restGate = Completer();
    await _pump(tester, api);
    expect(find.text('5 of 30 tracks'), findsOneWidget);
    expect(find.text('Loading the other tracks'), findsOneWidget);
    api.restGate!.complete();
    await settlePage(tester);
    expect(find.text('30 tracks, 1 hour 30 minutes'), findsOneWidget);
    expect(api.wholeLoads, 1);
  });

  testWidgets('a complete playlist is not asked for twice', (tester) async {
    final api = _Api();
    await _pump(tester, api);
    expect(api.wholeLoads, 0);
  });

  testWidgets('shuffle waits for the whole playlist, even off the page', (
    tester,
  ) async {
    final api = _Api(total: 30, filled: 5)..restGate = Completer();
    final stage = await _pump(tester, api);
    await tester.tap(find.text('Shuffle'));
    await tester.pump();
    expect(stage.player.calls, isEmpty);
    stage.router.go('/');
    await settlePage(tester);
    api.restGate!.complete();
    await settlePage(tester);
    expect(stage.player.queue!.map((t) => t.id).toSet(), hasLength(30));
    expect(stage.player.shuffled, isTrue);
  });

  testWidgets('a failed rest is said, retried, and does not stop shuffle', (
    tester,
  ) async {
    final api = _Api(total: 30, filled: 5)..restError = StateError('offline');
    final stage = await _pump(tester, api);
    expect(find.text("Couldn't load the other tracks."), findsOneWidget);
    await tester.tap(find.text('Shuffle'));
    await settlePage(tester);
    expect(stage.player.queue, hasLength(5));

    api.restError = null;
    await tester.tap(find.text('Try again'));
    await settlePage(tester);
    expect(find.text('30 tracks, 1 hour 30 minutes'), findsOneWidget);
  });

  testWidgets('shuffle asks again for a rest that failed', (tester) async {
    final api = _Api(total: 30, filled: 5)..restError = StateError('offline');
    final stage = await _pump(tester, api);
    api.restError = null;
    await tester.tap(find.text('Shuffle'));
    await settlePage(tester);
    expect(stage.player.queue, hasLength(30));
  });

  testWidgets('shuffle gives way to a track picked meanwhile', (tester) async {
    final api = _Api(total: 30, filled: 5)..restGate = Completer();
    final stage = await _pump(tester, api);
    await tester.tap(find.text('Shuffle'));
    await tester.pump();
    stage.player.pick(like(99));
    api.restGate!.complete();
    await settlePage(tester);
    expect(stage.player.calls, isEmpty);
    expect(stage.player.shuffled, isFalse);
  });

  testWidgets('no tracks: one phrase and a way on', (tester) async {
    final stage = await _pump(tester, _Api(total: 0));
    expect(find.text('No tracks to play here'), findsOneWidget);
    expect(find.text('Play'), findsNothing);
    await tester.tap(find.text('Go explore'));
    await settlePage(tester);
    expect(stage.address, '/');
  });

  testWidgets('a failure can be tried again and shows the work', (
    tester,
  ) async {
    final api = _Api()..error = StateError('offline');
    await _pump(tester, api);
    expect(find.text("Couldn't load this playlist"), findsOneWidget);
    api
      ..error = null
      ..gate = Completer();
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.byType(WaveSpinner), findsOneWidget);
    api.gate!.complete();
    await settlePage(tester);
    expect(find.text('Night trains'), findsOneWidget);
  });

  group('would fit here', () {
    testWidgets('suggests what is close to the last track', (tester) async {
      final api = _Api();
      final stage = await _pump(tester, api);
      expect(api.relatedTo, 't2');
      expect(find.text('Would fit here'), findsOneWidget);
      expect(find.text('Track 9000'), findsOneWidget);
      expect(find.text('Track 9005'), findsNothing);
      expect(find.text('Track 0'), findsOneWidget, reason: 'only in the list');

      final add = find.bySemanticsLabel('Add Track 9001 to queue');
      await tester.tap(add);
      await tester.pump();
      expect(stage.player.added.map((t) => t.id), ['t9001']);
      expect(find.text('Added to the queue'), findsOneWidget);
      await tester.tap(add);
      await tester.pump();
      expect(find.text('Already in the queue'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('a row opens the track', (tester) async {
      final stage = await _pump(tester, _Api());
      await tester.tap(find.text('Track 9000'));
      await settlePage(tester);
      expect(stage.address, '/track/t9000');
    });

    testWidgets('has no room at 960', (tester) async {
      await _pump(tester, _Api(), size: const Size(960, 640));
      expect(find.text('Would fit here'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('2000 tracks build only what is in sight', (tester) async {
    await _pump(tester, _Api(total: 2000, filled: 5));
    expect(find.text('2000 tracks, 100 hours'), findsOneWidget);
    expect(find.byType(TrackRow).evaluate().length, lessThan(40));
  });

  testWidgets('a long Cyrillic title fits a narrow window', (tester) async {
    await _pump(
      tester,
      _Api(title: 'Очень длинное название плейлиста ' * 5),
      size: const Size(704, 640),
    );
    expect(tester.takeException(), isNull);
  });
}
