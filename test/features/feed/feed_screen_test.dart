import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_icons.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/features/feed/feed_screen.dart';
import 'package:waveform_app/features/feed/widgets/feed_post_card.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/cover_art.dart';
import 'package:waveform_app/shared/widgets/live_waveform.dart';
import 'package:waveform_app/shared/widgets/logged_out_view.dart';

import '../../support/kit_finders.dart';
import '../home/home_support.dart';

Finder _inPost(int i, Finder what) =>
    find.descendant(of: find.byType(FeedPostCard).at(i), matching: what);

void main() {
  testWidgets('a post tells who, when and what', (tester) async {
    await pumpHome(tester, const FeedScreen());

    expect(_inPost(1, find.text('Jun Arai')), findsOneWidget);
    expect(_inPost(1, find.text(' reposted 4 hours ago')), findsOneWidget);
    expect(_inPost(1, find.text('Palmares Kid')), findsOneWidget);
    expect(_inPost(1, find.text('6:38')), findsOneWidget);
    expect(_inPost(1, find.text('2.91K')), findsOneWidget);
    expect(_inPost(1, find.text('19')), findsOneWidget);
    expect(_inPost(1, find.text('#ambient, 129K plays')), findsOneWidget);
  });

  testWidgets('plays with the feed as the queue, then pauses', (tester) async {
    final stage = await pumpHome(tester, const FeedScreen());

    await tester.tap(_inPost(1, find.byType(WavePlayButton)));
    await settle(tester);
    expect(stage.player.queue!.map((track) => track.id).take(3), [
      's0',
      's1',
      's5',
    ]);
    await tester.tap(_inPost(1, find.byType(WavePlayButton)));

    expect(stage.player.calls, ['play s1', 'toggle']);
  });

  testWidgets('only the playing post can be sought', (tester) async {
    final stage = await pumpHome(
      tester,
      const FeedScreen(),
      player: PlayerState(track: songs[0], isPlaying: true),
    );

    await tester.tap(_inPost(1, find.byType(LiveWaveform)));
    expect(stage.player.calls, isEmpty);
    await tester.tap(_inPost(0, find.byType(LiveWaveform)));
    await settle(tester);

    expect(stage.player.calls.single, startsWith('seek 0.5'));
  });

  final ways = <(String, Finder Function(), String)>[
    ('the name', () => find.text('Jun Arai'), '/artist/handle-jun-arai'),
    ('the picture', () => find.byType(WaveAvatar), '/artist/handle-jun-arai'),
    (
      'the artist',
      () => find.text('Palmares Kid'),
      '/artist/handle-palmares-kid',
    ),
    ('the title', () => find.text(songs[1].title), '/track/s1'),
    ('the cover', () => find.byType(CoverArt), '/track/s1'),
    ('the comments', () => find.byIcon(WaveIcons.comment), '/track/s1'),
  ];
  for (final (what, target, place) in ways) {
    testWidgets('$what leads to $place', (tester) async {
      final stage = await pumpHome(tester, const FeedScreen());

      await tester.tap(_inPost(1, target()));
      await settle(tester);

      expect(Uri.decodeComponent(stage.place), place);
    });
  }

  for (final (icon, call) in [
    (WaveIcons.heart, 'like s11 true'),
    (WaveIcons.repost, 'repost s11 true'),
  ]) {
    testWidgets('$call is sent and taken back when refused', (tester) async {
      final stage = await pumpHome(tester, const FeedScreen());
      final button = _inPost(6, find.byIcon(icon));
      Finder on() => _inPost(
        6,
        find.byWidgetPredicate((w) => w is WaveChip && w.selected),
      );

      stage.api.outcome = LikeOutcome.failed;
      await tester.tap(button);
      await settle(tester);
      expect(stage.api.asked, contains(call));
      expect(on(), findsNothing);
      expect(_inPost(6, find.text('203')), findsOneWidget);

      stage.api.outcome = LikeOutcome.ok;
      await tester.tap(button);
      await settle(tester);
      expect(on(), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
    });
  }

  testWidgets('the count follows a repost', (tester) async {
    await pumpHome(tester, const FeedScreen());

    await tester.tap(_inPost(0, find.byIcon(WaveIcons.repost)));
    await settle(tester);

    expect(_inPost(0, find.text('204')), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  });

  testWidgets('a like from the menu and from another post count alike', (
    tester,
  ) async {
    final track = song('Kite', 'Jun Arai', id: 'k', likes: 10);
    await pumpHome(
      tester,
      const FeedScreen(),
      api: HomeApi(
        entries: [
          entry(track),
          entry(track, by: 'Marta Quill'),
        ],
      ),
    );

    await tester.tap(_inPost(0, iconButton('More')));
    await settle(tester);
    await tester.tap(find.text('Like'));
    await settle(tester);
    expect(find.text('11'), findsNWidgets(2));

    await tester.tap(_inPost(1, find.byIcon(WaveIcons.heartFill)));
    await settle(tester);
    expect(find.text('10'), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  });

  testWidgets('More opens the menu of the track', (tester) async {
    await pumpHome(tester, const FeedScreen());

    await tester.tap(_inPost(0, iconButton('More')));
    await settle(tester);

    expect(find.text('Copy link'), findsOneWidget);
  });

  testWidgets('tabs split posts and reposts and set the queue', (tester) async {
    final stage = await pumpHome(tester, const FeedScreen());
    expect(find.byType(FeedPostCard), findsNWidgets(posts.length));

    await tester.tap(find.text('Reposts').last);
    await settle(tester);
    expect(find.byType(FeedPostCard), findsNWidgets(2));
    await tester.tap(_inPost(0, find.byType(WavePlayButton)));
    expect(stage.player.queue!.map((track) => track.id), ['s1', 's8']);

    await tester.tap(find.text('Tracks').last);
    await settle(tester);
    expect(find.byType(FeedPostCard), findsNWidgets(5));
  });

  testWidgets('the column counts posts and opens people', (tester) async {
    final stage = await pumpHome(tester, const FeedScreen());
    expect(find.text('Posting most'), findsOneWidget);
    expect(find.text('Friends and artists'), findsOneWidget);
    expect(find.text('2 posts'), findsNWidgets(2));
    expect(find.text('1 post'), findsNWidgets(3));

    await tester.tap(find.text('2 posts').last);
    await settle(tester);

    expect(stage.place, '/artist/handle-jun-arai');
  });

  testWidgets('loads in shape, fails with a way back', (tester) async {
    final gate = Completer<void>();
    final stage = await pumpHome(
      tester,
      const FeedScreen(),
      api: HomeApi(gate: gate, failing: true),
    );
    expect(find.byType(WaveSkeleton), findsWidgets);

    gate.complete();
    await settle(tester);
    expect(find.text("Couldn't load your feed"), findsOneWidget);
    stage.api.failing = false;
    await tester.tap(find.text('Try again'));
    await settle(tester);

    expect(find.byType(FeedPostCard), findsWidgets);
    expect(find.text('Posting most'), findsOneWidget);
  });

  testWidgets('an empty feed can be refreshed', (tester) async {
    final stage = await pumpHome(
      tester,
      const FeedScreen(),
      api: HomeApi(empty: true),
    );
    expect(find.text('Posting most'), findsNothing);

    stage.api.gate = Completer<void>();
    await tester.tap(find.text('Refresh'));
    await settle(tester);
    expect(find.byType(WaveSkeleton), findsWidgets);
    stage.api.gate!.complete();
    await settle(tester);
    expect(find.text('Refresh'), findsOneWidget);

    expect(stage.api.asked.where((what) => what == 'feed'), hasLength(2));
  });

  testWidgets('signed out it invites and never asks for the feed', (
    tester,
  ) async {
    final stage = await pumpHome(tester, const FeedScreen(), signedIn: false);

    expect(find.byType(LoggedOutView), findsOneWidget);
    expect(find.text('Hear from the people you follow'), findsOneWidget);
    expect(stage.api.asked, ['home']);
  });

  testWidgets('fits the smallest window with large text', (tester) async {
    await pumpHome(
      tester,
      const FeedScreen(),
      size: const Size(704, 588),
      textScale: 1.5,
    );

    expect(tester.takeException(), isNull);
  });
}
