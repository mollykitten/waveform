import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/recommendations/listening_providers.dart';
import 'package:waveform_app/features/library/library_screen.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/widgets/track_row.dart';

import 'library_stage.dart';

class _Api extends LibraryApi {
  _Api(this.server) : super([]);

  List<TimedPlay> server;
  Object? failure;
  final offsets = <int>[];

  @override
  Future<PlaysPage> recentPlaysPage({int limit = 50, String? nextHref}) async {
    offsets.add(int.parse(nextHref ?? '0'));
    if (failure case final error?) throw error;
    return mockPlaysPage(server, limit: limit, nextHref: nextHref);
  }

  @override
  Future<List<Track>> tracksByIds(List<String> ids) async => [
    for (final id in ids) like(int.parse(id.substring(1))),
  ];
}

List<TimedPlay> _plays(int count) => [
  for (var i = 0; i < count; i++)
    (track: like(i), playedAt: DateTime.utc(2026, 12, 23, 12, 0, -i)),
];

List<String> _rows(WidgetTester tester) => [
  for (final row in tester.widgetList<TrackRow>(find.byType(TrackRow)))
    row.track.id,
];

void main() {
  testWidgets('a failure is not told as an empty history', (tester) async {
    final api = _Api([])..failure = StateError('offline');
    await pumpLibrary(tester, api, tab: 'history');
    expect(find.text('No history yet'), findsNothing);
    expect(find.text("Couldn't load your history"), findsOneWidget);

    api
      ..failure = null
      ..server = _plays(2);
    await tester.tap(find.text('Try again'));
    await settleLibrary(tester);
    expect(_rows(tester), ['t0', 't1']);
  });

  testWidgets('nothing played anywhere is an empty history', (tester) async {
    await pumpLibrary(tester, _Api([]), tab: 'history');
    expect(find.text('No history yet'), findsOneWidget);
  });

  testWidgets('scrolling down brings older plays', (tester) async {
    final api = _Api(_plays(120));
    await pumpLibrary(tester, api, tab: 'history');
    expect(api.offsets, [0]);
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await settleLibrary(tester);
    }
    expect(api.offsets, containsAllInOrder([0, 50, 100]));
    expect(_rows(tester), contains('t119'));
  });

  testWidgets('a play shows up in the open list', (tester) async {
    final api = _Api(_plays(2));
    await pumpLibrary(tester, api, tab: 'history');
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LibraryScreen)),
    );
    container
        .read(livePlaysProvider)
        .add(
          sessionId: 'live',
          identity: '1',
          trackId: 't9',
          startedAt: DateTime.utc(2026, 12, 23, 13),
        );
    await settleLibrary(tester);
    expect(_rows(tester), ['t9', 't0', 't1']);
  });
}
