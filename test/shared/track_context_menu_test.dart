import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/reposted_tracks.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/deeplinks/clipboard_watcher.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/start_station.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/track_context_menu.dart';

import '../support/fake_audio_engine.dart';
import '../support/stub_liked_tracks.dart';

const _link = 'https://soundcloud.com/a/b';

Track _track(String id) => Track(
  id: id,
  title: 'Track $id',
  artist: 'Artist',
  durationMs: 100000,
  likes: 0,
  reposts: 0,
  plays: 0,
  waveform: const [],
  permalinkUrl: _link,
);

class _Api extends MockSoundcloudApi {
  final stations = <String>[];

  @override
  Future<List<Track>> allPlaylistTracks(String id) async {
    stations.add(id);
    return [_track('s1'), _track('s2')];
  }
}

class _Likes extends StubLikedTracks {
  @override
  Future<LikeOutcome> toggle(String trackId, {Track? track}) async =>
      LikeOutcome.failed;
}

class _Reposts extends RepostedTracksController {
  @override
  Set<String> build() => const {};
  @override
  Future<LikeOutcome> toggle(String trackId) async => LikeOutcome.failed;
}

class _Watcher implements ClipboardWatcher {
  final seen = <String>[];
  @override
  void markSeen(String url) => seen.add(url);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late _Api api;
  late _Watcher watcher;
  late ProviderContainer container;
  final copied = <String>[];

  setUp(() {
    WaveInput.keyboard = false;
    copied.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null),
  );

  /// Opens the menu of a row, takes the row away and picks [label].
  Future<void> pickWithoutRow(WidgetTester tester, String label) async {
    api = _Api();
    watcher = _Watcher();
    container = ProviderContainer(
      overrides: [
        audioEngineProvider.overrideWithValue(FakeAudioEngine()),
        soundcloudApiProvider.overrideWithValue(api),
        likedTracksProvider.overrideWith(_Likes.new),
        repostedTracksProvider.overrideWith(_Reposts.new),
        clipboardWatcherProvider.overrideWithValue(watcher),
      ],
    );
    addTearDown(container.dispose);
    final there = ValueNotifier(true);
    addTearDown(there.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: there,
              builder: (_, shown, _) => !shown
                  ? const SizedBox()
                  : Consumer(
                      builder: (context, ref, _) => TextButton(
                        onPressed: () => showTrackContextMenu(
                          context: context,
                          ref: ref,
                          track: _track('1'),
                          queue: null,
                          globalPosition: const Offset(100, 100),
                        ),
                        child: const Text('row'),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('row'));
    await tester.pumpAndSettle();
    there.value = false;
    await tester.pump();
    await tester.tap(find.text(label));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('the station starts though the row is gone', (tester) async {
    await pickWithoutRow(tester, 'Start station');
    expect(api.stations, [trackStationId('1')]);
    expect(container.read(playerControllerProvider).track?.id, 's1');
    await close(tester);
  });

  testWidgets('the link is copied though the row is gone', (tester) async {
    await pickWithoutRow(tester, 'Copy link');
    expect(copied, [_link]);
    expect(watcher.seen, [_link]);
    expect(find.text('Link copied'), findsOneWidget);
    await close(tester);
  });

  for (final (label, verb) in [('Like', 'like'), ('Repost', 'repost')]) {
    testWidgets('a failed $verb is told though the row is gone', (
      tester,
    ) async {
      await pickWithoutRow(tester, label);
      expect(find.text("Couldn't save your $verb"), findsOneWidget);
      await close(tester);
    });
  }
}
