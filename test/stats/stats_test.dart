import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/stats.dart';
import 'package:waveform_app/shared/models/track.dart';

Track _t(int i, {String artist = 'a', String genre = 'g'}) => Track(
  id: '$i',
  title: 't$i',
  artist: artist,
  durationMs: 60000,
  likes: 0,
  reposts: 0,
  plays: 0,
  waveform: const [],
  genre: genre,
);

class _Api extends MockSoundcloudApi {
  _Api(this.pages, {this.failAtPage, this.playedAt, this.links = const {}});
  final DateTime? Function(Track)? playedAt;
  final List<List<Track>> pages;
  final int? failAtPage;
  final asked = <int>[];

  /// Where the link of a page leads; by default to the next one, if any.
  final Map<int, String> links;

  @override
  Future<PlaysPage> historyPageWithTime({
    int limit = 50,
    String? nextHref,
  }) async {
    final i = int.parse(nextHref ?? '0');
    asked.add(i);
    if (i == failAtPage) throw StateError('boom');
    return (
      plays: [
        if (i < pages.length)
          for (final track in pages[i])
            (track: track, playedAt: playedAt?.call(track)),
      ],
      nextHref: links[i] ?? (i + 1 < pages.length ? '${i + 1}' : null),
    );
  }

  @override
  Future<List<Track>> historyPage({int limit = 50}) =>
      throw StateError('stats must load history once, with timestamps');
}

List<Track> _full(int start) => [for (var i = 0; i < 50; i++) _t(start + i)];

void main() {
  final log = Talker();

  test('empty history is empty, not an error', () async {
    final s = await loadListeningStats(_Api([]), log);
    expect(s.isEmpty, isTrue);
    expect(s.partial, isFalse);
    expect(s.capped, isFalse);
  });

  test('aggregates counts and summed track length', () async {
    final s = await loadListeningStats(
      _Api([
        [_t(1, artist: 'x'), _t(1, artist: 'x'), _t(2, artist: 'y')],
      ]),
      log,
    );
    expect(s.totalPlays, 3);
    expect(s.uniqueTracks, 2);
    expect(s.uniqueArtists, 2);
    expect(s.totalTrackLength, const Duration(minutes: 3));
    expect(s.topArtists.first, (name: 'x', count: 2));
    expect(s.partial, isFalse);
    expect(s.capped, isFalse);
  });

  test('first page failure is rethrown', () async {
    expect(
      loadListeningStats(_Api([], failAtPage: 0), log),
      throwsA(isA<StateError>()),
    );
  });

  test('later page failure keeps data and marks partial', () async {
    final s = await loadListeningStats(
      _Api([_full(0), _full(50), _full(100)], failAtPage: 2),
      log,
    );
    expect(s.totalPlays, 100);
    expect(s.partial, isTrue);
    expect(s.capped, isFalse);
  });

  test(
    'reaching the sample limit marks capped without a 9th request',
    () async {
      final api = _Api([for (var i = 0; i < 9; i++) _full(i * 50)]);
      final s = await loadListeningStats(api, log);
      expect(s.totalPlays, ListeningStats.sampleLimit);
      expect(s.capped, isTrue);
      expect(api.asked.length, statsMaxPages);
    },
  );

  test('exactly full last page then short data is not capped', () async {
    final s = await loadListeningStats(_Api([_full(0), _full(50)]), log);
    expect(s.totalPlays, 100);
    expect(s.capped, isFalse);
  });

  test('one load feeds both the totals and the heatmap', () async {
    final api = _Api([
      [_t(1), _t(2), _t(3)],
    ], playedAt: (t) => t.id == '2' ? null : DateTime(2026, 12, 14, 10));
    final s = await loadListeningStats(api, log);

    expect(s.totalPlays, 3);
    expect(s.heatmap.total, 2);
    expect(s.heatmap.countAt(DateTime.monday, 10), 2);
    expect(api.asked, [0]);
  });

  test('a short page with a link is not the end', () async {
    final api = _Api([_full(0).sublist(2), _full(50), _full(100)]);
    final s = await loadListeningStats(api, log);
    expect(s.totalPlays, 148);
    expect(s.capped, isFalse);
    expect(api.asked, [0, 1, 2]);
  });

  test('short pages still fill the whole sample', () async {
    final api = _Api([for (var i = 0; i < 12; i++) _full(i * 50).sublist(10)]);
    final s = await loadListeningStats(api, log);
    expect(s.totalPlays, ListeningStats.sampleLimit);
    expect(s.capped, isTrue);
  });

  test('a page sent again is counted once, real repeats are kept', () async {
    var minute = 0;
    final times = <Track, DateTime>{};
    DateTime at(Track track) =>
        times[track] ??= DateTime(2026, 12, 14, 10, minute++);
    // The same track twice, at two different times.
    final page = [_t(1), _t(1), _t(2)];
    final api = _Api([page, page], playedAt: at, links: {1: '1'});
    final s = await loadListeningStats(api, log);
    expect(s.totalPlays, 3);
    expect(s.uniqueTracks, 2);
    expect(api.asked, [0, 1]);
  });
}
