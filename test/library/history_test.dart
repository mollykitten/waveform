import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/recommendations/listening_event.dart';
import 'package:waveform_app/core/recommendations/listening_providers.dart';
import 'package:waveform_app/core/recommendations/listening_store.dart';
import 'package:waveform_app/features/library/history_providers.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/models/track.dart';

import 'library_stage.dart';

final _now = DateTime.utc(2026, 12, 23, 12);

DateTime _ago(int minutes) => _now.subtract(Duration(minutes: minutes));

TimedPlay _server(int i, int minutesAgo) =>
    (track: like(i), playedAt: _ago(minutesAgo));

ListeningEvent _heard(
  int i,
  int minutesAgo, {
  int heardMs = 60000,
  String identity = '1',
  ListeningTransitionCause cause = ListeningTransitionCause.manualNext,
}) => ListeningEvent(
  sessionId: 's$i-$minutesAgo',
  identity: identity,
  trackId: 't$i',
  durationMs: 180000,
  heardMs: heardMs,
  finalPositionMs: heardMs,
  seekCount: 0,
  startedAt: _ago(minutesAgo),
  endedAt: _ago(minutesAgo - 1),
  cause: cause,
);

class _Store extends ListeningStore {
  final events = <ListeningEvent>[];

  @override
  Future<List<ListeningEvent>> read(String identity) async => [
    for (final event in events)
      if (event.identity == identity) event,
  ];
}

class _Api extends MockSoundcloudApi {
  _Api([this.server = const []]);

  List<TimedPlay> server;
  Object? failure;

  /// Pages as they are, whatever their length; the link is the index.
  List<PlaysPage>? scripted;
  final offsets = <int>[];
  final asked = <List<String>>[];
  final gone = <String>{};
  Completer<void>? gate;
  Object? tracksFailure;

  /// Holds back every page but the first.
  Completer<void>? later;

  @override
  Future<PlaysPage> recentPlaysPage({int limit = 50, String? nextHref}) async {
    final offset = int.parse(nextHref ?? '0');
    offsets.add(offset);
    await gate?.future;
    if (offset > 0) await later?.future;
    if (failure case final error?) throw error;
    if (scripted case final pages?) return pages[offset];
    return mockPlaysPage(server, limit: limit, nextHref: nextHref);
  }

  @override
  Future<List<Track>> tracksByIds(List<String> ids) async {
    asked.add(ids);
    if (tracksFailure case final error?) throw error;
    return [
      for (final id in ids)
        if (!gone.contains(id)) like(int.parse(id.substring(1))),
    ];
  }
}

class _Stage {
  _Stage(_Api api, {_Api? other, Track? playing, int Function()? clock})
    : store = _Store() {
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        authControllerProvider.overrideWith(() => auth),
        soundcloudApiProvider.overrideWith((ref) {
          final account = ref.watch(
            authControllerProvider.select((a) => a.accountKey),
          );
          return account == 'other' ? other ?? api : api;
        }),
        listeningStoreProvider.overrideWithValue(store),
        listeningClockProvider.overrideWithValue(clock),
        listeningPartitionProvider.overrideWith((ref) async {
          final account = ref.watch(
            authControllerProvider.select((a) => a.accountKey),
          );
          if (account == 'other') await identity.future;
          return account == 'other' ? '2' : '1';
        }),
        playerControllerProvider.overrideWith(
          () => PlayerSpy(PlayerState(track: playing)),
        ),
      ],
    );
    addTearDown(container.dispose);
  }

  final _Store store;
  final auth = StageAuth(true);
  final identity = Completer<void>();
  late final ProviderContainer container;

  Future<HistoryState> open() async {
    container.listen(historyProvider, (_, _) {});
    await pumpEventQueue();
    return state;
  }

  HistoryState get state => container.read(historyProvider);
  HistoryController get history => container.read(historyProvider.notifier);
  List<String> get ids => [for (final track in state.tracks) track.id];

  Future<void> hear(int i, {String session = 'live'}) async {
    container
        .read(livePlaysProvider)
        .add(
          sessionId: session,
          identity: '1',
          trackId: 't$i',
          startedAt: _now,
        );
    await pumpEventQueue();
  }
}

void main() {
  test('local and server plays merge, newest first, each track once', () async {
    final stage = _Stage(_Api([_server(1, 10), _server(2, 30)]));
    stage.store.events.addAll([_heard(2, 5), _heard(3, 20), _heard(1, 40)]);
    await stage.open();
    expect(stage.ids, ['t2', 't1', 't3']);
  });

  test('a skip and an unplayable track are not plays', () async {
    final stage = _Stage(_Api());
    stage.store.events.addAll([
      _heard(1, 5, heardMs: 3000),
      _heard(2, 6, cause: ListeningTransitionCause.unplayable),
      _heard(3, 7),
    ]);
    await stage.open();
    expect(stage.ids, ['t3']);
  });

  test('a play appears in the open list at the top', () async {
    final api = _Api([_server(1, 10)]);
    final stage = _Stage(api, playing: like(2));
    await stage.open();
    await stage.hear(2);
    expect(stage.ids, ['t2', 't1']);
    expect(api.asked, isEmpty, reason: 'the player knows the track');
  });

  test('the tracker reports a play once it was really heard', () async {
    var clock = 0;
    final container = _Stage(_Api(), clock: () => clock).container;
    final tracker = container.read(listeningTrackerProvider)
      ..setIdentity('1')
      ..start(trackId: 't2', durationMs: 180000)
      ..setPlaying(true);
    for (var ms = 1000; ms <= 12000; ms += 1000) {
      clock = ms;
      tracker.sample(positionMs: ms, playing: true);
    }
    final live = container.read(livePlaysProvider);
    expect(live.of('1').keys, ['t2']);
    tracker.finish(ListeningTransitionCause.unplayable);
    expect(live.of('1'), isEmpty);
  });

  test('only unknown tracks are asked for, once', () async {
    final stage = _Stage(_Api());
    stage.store.events.addAll([_heard(1, 5), _heard(2, 6)]);
    await stage.open();
    await stage.hear(3);
    expect(stage.ids, ['t3', 't1', 't2']);
    expect((stage.container.read(soundcloudApiProvider) as _Api).asked, [
      ['t1', 't2'],
      ['t3'],
    ]);
  });

  test('a removed track is left out without a word', () async {
    final api = _Api()..gone.add('t1');
    final stage = _Stage(api);
    stage.store.events.addAll([_heard(1, 5), _heard(2, 6)]);
    await stage.open();
    await stage.hear(3);
    expect(stage.ids, ['t3', 't2']);
    expect(stage.state.error, isNull);
    expect(api.asked.expand((ids) => ids).where((id) => id == 't1').length, 1);
  });

  test('older plays come page by page', () async {
    final api = _Api([for (var i = 0; i < 70; i++) _server(i, i + 1)]);
    final stage = _Stage(api);
    stage.store.events.add(_heard(100, 65));
    await stage.open();
    expect(stage.ids, hasLength(50));
    expect(stage.state.hasMore, isTrue);
    expect(stage.ids, isNot(contains('t100')));

    await stage.history.loadNext();
    expect(stage.ids, hasLength(71));
    expect(stage.ids.indexOf('t100'), 65);

    expect(stage.state.hasMore, isFalse);
    expect(api.offsets, [0, 50]);
  });

  test('a short page with a link is not the end', () async {
    final plays = [for (var i = 0; i < 98; i++) _server(i, i + 1)];
    final api = _Api()
      ..scripted = [
        (plays: plays.sublist(0, 48), nextHref: '1'),
        (plays: const [], nextHref: '2'),
        (plays: plays.sublist(48), nextHref: null),
      ];
    final stage = _Stage(api);
    await stage.open();
    while (stage.state.hasMore) {
      await stage.history.loadNext();
    }
    expect(stage.ids, hasLength(98));
    expect(api.offsets, [0, 1, 2]);
  });

  test('links that go in circles come to an end', () async {
    final page = [for (var i = 0; i < 50; i++) _server(i, i + 1)];
    final api = _Api()
      ..scripted = [(plays: page, nextHref: '1'), (plays: page, nextHref: '1')];
    final stage = _Stage(api);
    await stage.open();
    await stage.history.loadNext();
    expect(stage.state.hasMore, isFalse);
    expect(stage.ids, hasLength(50));
    expect(api.offsets, [0, 1]);
  });

  test('local plays alone are shown page by page too', () async {
    final stage = _Stage(_Api());
    stage.store.events.addAll([for (var i = 0; i < 60; i++) _heard(i, i + 2)]);
    await stage.open();
    expect(stage.ids, hasLength(50));
    await stage.history.loadNext();
    expect(stage.ids, hasLength(60));
    expect(stage.state.hasMore, isFalse);
  });

  test('a server failure keeps the local plays and is told', () async {
    final api = _Api([_server(1, 10)])..failure = StateError('offline');
    final stage = _Stage(api);
    stage.store.events.add(_heard(2, 5));
    await stage.open();
    expect(stage.ids, ['t2']);
    expect(stage.state.error, isNotNull);

    api.failure = null;
    await stage.history.refresh();
    expect(stage.ids, ['t2', 't1']);
    expect(stage.state.error, isNull);
  });

  test('a refresh brings what was played elsewhere meanwhile', () async {
    final api = _Api([_server(1, 10)]);
    final stage = _Stage(api);
    await stage.open();
    api.server = [_server(2, 1), ...api.server];
    await stage.history.refresh();
    expect(stage.ids, ['t2', 't1']);
  });

  test('another account never sees the plays of the last one', () async {
    final other = _Api([_server(7, 3)]);
    final stage = _Stage(_Api([_server(1, 10)]), other: other);
    stage.store.events.addAll([_heard(2, 5), _heard(8, 4, identity: '2')]);
    await stage.open();
    await stage.hear(3);

    stage.auth.signInAs('other');
    await pumpEventQueue();
    expect(stage.ids, ['t7'], reason: 'its identity is not known yet');

    stage.identity.complete();
    await pumpEventQueue();
    expect(stage.ids, ['t7', 't8']);
  });

  test('an answer for the last account is dropped', () async {
    final api = _Api([_server(1, 10)])..gate = Completer<void>();
    final stage = _Stage(api, other: _Api([_server(7, 3)]));
    await stage.open();
    stage.auth.signInAs('other');
    await pumpEventQueue();
    api.gate!.complete();
    await pumpEventQueue();
    expect(stage.ids, ['t7']);
  });

  test('tracks that could not be read are not taken for removed', () async {
    final api = _Api()..tracksFailure = StateError('offline');
    final stage = _Stage(api);
    stage.store.events.add(_heard(1, 5));
    await stage.open();
    expect(stage.ids, isEmpty);
    expect(stage.state.error, isNotNull);
    expect(stage.state.hasMore, isFalse);

    api.tracksFailure = null;
    await stage.history.refresh();
    expect(stage.ids, ['t1']);
    expect(stage.state.error, isNull);
  });

  test('refreshes do not cut the older pages off', () async {
    final api = _Api([for (var i = 100; i < 200; i++) _server(i, i)]);
    final stage = _Stage(api);
    await stage.open();
    for (final (from, count) in [(30, 30), (5, 25)]) {
      api.server = [
        for (var i = from; i < from + count; i++) _server(i, i),
        ...api.server,
      ];
      await stage.history.refresh();
    }
    while (stage.state.hasMore) {
      await stage.history.loadNext();
    }
    expect(stage.ids, hasLength(155));
  });

  test('what is known is shown while older pages are read', () async {
    final api = _Api([_server(1, 10)])..later = Completer<void>();
    final stage = _Stage(api);
    await stage.open();
    expect(stage.ids, ['t1']);
    api.later!.complete();
  });
}
