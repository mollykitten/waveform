import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/recommendations/models.dart';
import 'package:waveform_app/features/stats/listening_heatmap_view.dart';
import 'package:waveform_app/features/stats/stats_screen.dart';
import 'package:waveform_app/features/stats/wave_source_summary.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import '../library/library_stage.dart' show like;
import '../support/page_stage.dart';

class _Api extends MockSoundcloudApi {
  _Api(this.plays, {this.artist = 'Ines Okafor'});

  final int plays;
  final String artist;
  int? failFrom;
  int calls = 0;
  Completer<void>? gate;

  @override
  Future<PlaysPage> historyPageWithTime({
    int limit = 50,
    String? nextHref,
  }) async {
    calls++;
    await gate?.future;
    final offset = int.parse(nextHref ?? '0');
    if (failFrom case final from? when offset >= from) {
      throw StateError('offline');
    }
    return mockPlaysPage(
      [
        for (var i = 0; i < plays; i++)
          (
            track: like(i % 30, artist: i % 3 == 0 ? 'Jun Arai' : artist),
            playedAt: DateTime(2026, 12, 14, i % 24, 0, i),
          ),
      ],
      limit: limit,
      nextHref: nextHref,
    );
  }
}

Future<PageStage> _pump(
  WidgetTester tester,
  _Api api, {
  Size size = const Size(1440, 1200),
  bool signedIn = true,
  _Api? otherApi,
  Map<WaveSource, SourceTally> wave = const {},
}) => pumpPage(
  tester,
  location: '/stats',
  path: '/stats',
  build: (_) => const StatsScreen(),
  api: api,
  otherApi: otherApi,
  size: size,
  signedIn: signedIn,
  overrides: [waveSourceSummaryProvider.overrideWith((_) async => wave)],
  settle: api.gate == null,
);

void main() {
  testWidgets('totals, the map, artists and genres', (tester) async {
    await _pump(tester, _Api(60));
    expect(find.text('Your last 60 plays on SoundCloud'), findsOneWidget);
    for (final (number, label) in [
      ('60', 'plays'),
      ('3.0 h', 'length of these tracks'),
      ('30', 'different tracks'),
      ('2', 'artists'),
    ]) {
      expect(find.text(number), findsWidgets);
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byType(ListeningHeatmapView), findsOneWidget);
    expect(find.text('Ines Okafor'), findsOneWidget);
    expect(find.text('40 plays'), findsOneWidget);
    expect(find.text('20 plays'), findsOneWidget);
    expect(find.textContaining('Techno'), findsOneWidget);
    expect(find.text('My wave'), findsNothing);
  });

  testWidgets('says when it looked at no more than it may', (tester) async {
    await _pump(tester, _Api(900));
    expect(
      find.text('Your last 400 plays, the most this page looks at'),
      findsOneWidget,
    );
    expect(find.text('20 h'), findsOneWidget);
  });

  testWidgets('a hole in the data is said and can be filled', (tester) async {
    final api = _Api(120)..failFrom = 50;
    await _pump(tester, api);
    expect(find.textContaining('could not be loaded'), findsOneWidget);
    api.failFrom = null;
    await tester.tap(find.text('Try again'));
    await settlePage(tester);
    expect(find.textContaining('could not be loaded'), findsNothing);
    expect(find.text('120'), findsOneWidget);
  });

  testWidgets('shows how the sources of my wave did', (tester) async {
    await _pump(
      tester,
      _Api(5),
      wave: {
        WaveSource.related: (listened: 12, skipped: 3),
        WaveSource.coLikers: (listened: 4, skipped: 9),
      },
    );
    expect(find.text('My wave'), findsOneWidget);
    expect(find.text('Related tracks'), findsOneWidget);
    expect(find.text('12 listened, 3 skipped'), findsOneWidget);
    expect(find.text('People with similar likes'), findsOneWidget);
  });

  testWidgets('signed out: the way in, and no request', (tester) async {
    final api = _Api(5);
    await _pump(tester, api, signedIn: false);
    expect(find.text('Sign in'), findsOneWidget);
    expect(api.calls, 0);
  });

  testWidgets('another account never sees the numbers of the last', (
    tester,
  ) async {
    final other = _Api(5)
      ..gate = Completer()
      ..failFrom = 0;
    final stage = await _pump(tester, _Api(60), otherApi: other);
    stage.signInAs('other');
    await settlePage(tester);
    expect(find.text('Top artists'), findsNothing);
    other.gate!.complete();
    await settlePage(tester);
    expect(find.text('Top artists'), findsNothing);
    expect(find.text("Couldn't load your listening"), findsOneWidget);
  });

  testWidgets('nothing played yet', (tester) async {
    final stage = await _pump(tester, _Api(0));
    expect(find.text('Nothing played yet'), findsOneWidget);
    await tester.tap(find.text('Go explore'));
    await settlePage(tester);
    expect(stage.address, '/');
  });

  testWidgets('skeletons, then a failure that can be retried', (tester) async {
    final api = _Api(5)
      ..gate = Completer()
      ..failFrom = 0;
    await _pump(tester, api);
    expect(find.byType(WaveSkeleton), findsWidgets);
    api.gate!.complete();
    await settlePage(tester);
    expect(find.text("Couldn't load your listening"), findsOneWidget);
    api.failFrom = null;
    await tester.tap(find.text('Try again'));
    await settlePage(tester);
    expect(find.text('Top artists'), findsOneWidget);
  });

  testWidgets('fits a narrow window with a long Cyrillic name', (tester) async {
    await _pump(
      tester,
      _Api(60, artist: 'Очень длинное имя исполнителя ' * 4),
      size: const Size(704, 640),
    );
    expect(tester.takeException(), isNull);
  });
}
