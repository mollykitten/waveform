import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/features/track/widgets/comments_section.dart';
import 'package:waveform_app/features/track/widgets/related_tracks.dart';
import 'package:waveform_app/features/track/widgets/track_actions.dart';
import 'package:waveform_app/features/track/widgets/track_header.dart';
import 'package:waveform_app/features/track/widgets/track_rail.dart';
import 'package:waveform_app/shared/models/artist.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/models/comment.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/ambient_backdrop.dart';
import 'package:waveform_app/shared/widgets/cover_art.dart';
import 'package:waveform_app/shared/widgets/cover_hero.dart';
import 'package:waveform_app/shared/widgets/go_plus_badge.dart';
import 'package:waveform_app/shared/widgets/selectable_block.dart';
import 'package:waveform_app/shared/widgets/waveform_view.dart';

import '../support/kit_finders.dart';
import '../support/page_harness.dart';

Track _t(
  String id, {
  String? title,
  String description = '',
  bool goPlus = false,
  String? link = 'https://soundcloud.com/a/b',
}) => Track(
  id: id,
  title: title ?? 'Track $id',
  artist: 'Sonya Wert',
  artistPermalink: 'sonya',
  durationMs: 100000,
  likes: 10,
  reposts: 20,
  plays: 341000,
  waveform: const [0.3, 0.5, 0.8, 0.2],
  genre: 'ambient',
  postedAt: '2 hours ago',
  description: description,
  permalinkUrl: link,
  goPlus: goPlus,
  streamCandidates: ['https://stream.invalid/$id'],
);

Comment _c(int n, int seconds) => Comment(
  id: 'c$n',
  author: 'user $n',
  timecodeMs: seconds * 1000,
  text: 'comment $n',
);

const _author = Artist(id: '77', handle: 'sonya', followers: 5);

PageApi _api(TrackDetail detail, {bool authorFails = false}) => PageApi()
  ..onTrack = ((id) async => id == detail.track.id ? detail : detailOf(_t(id)))
  ..onArtist = (_) async {
    if (authorFails) throw StateError('no profile');
    return profileOf(
      _author,
      popular: [detail.track, _t('p1'), _t('p2'), _t('p3'), _t('p4')],
    );
  };

Finder _in(Type type, Finder what) =>
    find.descendant(of: find.byType(type), matching: what);

Finder _play() => _in(TrackHeader, find.byType(WavePlayButton));

void main() {
  testWidgets('shows the track and plays it with its related ones', (
    tester,
  ) async {
    final h = await openPage(
      tester,
      _api(detailOf(_t('1', goPlus: true), related: [_t('2'), _t('3')])),
      '/track/1',
    );
    expect(_in(TrackHeader, find.text('Track 1')), findsOneWidget);
    expect(_in(TrackHeader, find.byType(GoPlusBadge)), findsOneWidget);
    expect(
      find.text('Ambient, posted 2 hours ago, 341K plays'),
      findsOneWidget,
    );
    expect(find.byType(AmbientBackdrop), findsNothing);

    await tester.tap(_play());
    await settle(tester);
    expect(h.player.track?.id, '1');
    expect(h.controls.queueSnapshot.map((t) => t.id), ['1', '2', '3']);
    expect(h.player.isPlaying, isTrue);
    await tester.tap(_play());
    await settle(tester);
    expect(h.player.isPlaying, isFalse);
    await closePage(tester);
  });

  testWidgets('a track that is already queued keeps its queue', (tester) async {
    final h = await openPage(
      tester,
      _api(detailOf(_t('1'), related: [_t('2')])),
      '/track/1',
    );
    h.controls.play(_t('8'), queue: [_t('8'), _t('1'), _t('9')]);
    await settle(tester);
    await tester.tap(_play());
    await settle(tester);
    expect(h.player.track?.id, '1');
    expect(h.controls.queueSnapshot.map((t) => t.id), ['8', '1', '9']);
    await closePage(tester);
  });

  testWidgets('the waveform seeks only the track that plays', (tester) async {
    final h = await openPage(tester, _api(detailOf(_t('1'))), '/track/1');
    WaveformView wave() =>
        tester.widget(_in(TrackHeader, find.byType(WaveformView)));
    expect(wave().onSeek, isNull);
    h.controls.play(_t('1'));
    await settle(tester);
    h.engine.emitPosition(const Duration(seconds: 25));
    await settle(tester);
    expect(wave().progress, 0.25);
    expect(_in(TrackHeader, find.text('0:25')), findsOneWidget);
    expect(_in(TrackHeader, find.text('1:40')), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byWidget(wave())));
    await settle(tester);
    expect(h.engine.lastSeek!.inMilliseconds, closeTo(50000, 500));
    await closePage(tester);
  });

  testWidgets('the page goes along with the player', (tester) async {
    final h = await openPage(tester, _api(detailOf(_t('1'))), '/track/1');
    h.controls.play(_t('1'), queue: [_t('1'), _t('2')]);
    await settle(tester);
    h.controls.next();
    await settle(tester);
    expect(h.path, '/track/2');
    h.controls.play(_t('5'));
    await settle(tester);
    expect(h.path, '/track/5');
    await closePage(tester);
  });

  testWidgets('another page stays when the player moves on', (tester) async {
    final h = await openPage(tester, _api(detailOf(_t('1'))), '/track/1');
    h.controls.play(_t('7'), queue: [_t('7'), _t('8')]);
    await settle(tester);
    h.controls.next();
    await settle(tester);
    expect(h.path, '/track/1');
    await closePage(tester);
  });

  group('comments', () {
    testWidgets('are sorted, folded and light up in time', (tester) async {
      final h = await openPage(
        tester,
        _api(
          detailOf(
            _t('1'),
            comments: [for (var i = 8; i > 0; i--) _c(i, i * 10)],
          ),
        ),
        '/track/1',
        size: const Size(1440, 2400),
      );
      expect(find.text('8 comments'), findsOneWidget);
      expect(find.text('comment 6'), findsOneWidget);
      expect(find.text('comment 7'), findsNothing);
      expect(
        tester.getTopLeft(find.text('comment 1')).dy,
        lessThan(tester.getTopLeft(find.text('comment 2')).dy),
      );
      await tester.tap(find.text('Show 2 more'));
      await settle(tester);
      expect(find.text('comment 8'), findsOneWidget);
      await tester.tap(find.text('Show less'));
      await settle(tester);
      expect(find.text('comment 8'), findsNothing);

      List<bool> lit() => tester
          .widgetList<HoverRow>(_in(CommentsSection, find.byType(HoverRow)))
          .map((row) => row.selected)
          .toList();
      expect(lit(), everyElement(isFalse));
      h.controls.play(_t('1'));
      await settle(tester);
      h.engine.emitPosition(const Duration(seconds: 21));
      await settle(tester);
      expect(lit(), [false, true, false, false, false, false]);
      await closePage(tester);
    });

    testWidgets('a time jumps in the current track', (tester) async {
      final h = await openPage(
        tester,
        _api(detailOf(_t('1'), comments: [_c(1, 14)])),
        '/track/1',
      );
      h.controls.play(_t('1'));
      await settle(tester);
      h.controls.toggle();
      await tester.tap(_in(CommentsSection, find.text('0:14')));
      await settle(tester);
      expect(h.engine.lastSeek, const Duration(seconds: 14));
      expect(h.player.isPlaying, isTrue);
      await closePage(tester);
    });

    testWidgets('a time starts another track there, once it has loaded', (
      tester,
    ) async {
      final h = await openPage(
        tester,
        _api(detailOf(_t('1'), comments: [_c(1, 14)])),
        '/track/1',
      );
      h.controls.play(_t('9'));
      await settle(tester);
      h.engine.emitPosition(const Duration(seconds: 50));
      await settle(tester);
      await tester.tap(_in(CommentsSection, find.text('0:14')));
      await settle(tester);
      expect(h.player.track?.id, '1');
      // Still the old source.
      h.engine.emitPosition(const Duration(seconds: 51));
      await settle(tester);
      expect(h.engine.lastSeek, isNull);
      h.engine.emitPosition(Duration.zero);
      h.engine.emitPosition(const Duration(milliseconds: 200));
      await settle(tester);
      expect(h.engine.lastSeek, const Duration(seconds: 14));
      expect(h.player.position, const Duration(seconds: 14));
      await closePage(tester);
    });

    testWidgets('a second time asked for while loading replaces the first', (
      tester,
    ) async {
      final h = await openPage(
        tester,
        _api(detailOf(_t('1'), comments: [_c(1, 14), _c(2, 40)])),
        '/track/1',
      );
      h.controls.play(_t('9'));
      await settle(tester);
      h.engine.emitPosition(const Duration(seconds: 50));
      await settle(tester);
      await tester.tap(_in(CommentsSection, find.text('0:14')));
      await settle(tester);
      await tester.tap(_in(CommentsSection, find.text('0:40')));
      await settle(tester);
      expect(h.engine.lastSeek, isNull);
      h.engine.emitPosition(const Duration(milliseconds: 200));
      await settle(tester);
      expect(h.engine.lastSeek, const Duration(seconds: 40));
      await closePage(tester);
    });

    testWidgets('a time holds when the source starts over after the seek', (
      tester,
    ) async {
      final h = await openPage(
        tester,
        _api(detailOf(_t('1'), comments: [_c(1, 14)])),
        '/track/1',
      );
      // Not a tick from this one yet.
      h.controls.play(_t('9'));
      await settle(tester);
      Future<void> tick(int ms) async {
        h.engine.emitPosition(Duration(milliseconds: ms));
        await settle(tester);
      }

      await tester.tap(_in(CommentsSection, find.text('0:14')));
      await settle(tester);
      await tick(200);
      expect(h.engine.lastSeek, const Duration(seconds: 14));
      h.engine.lastSeek = null;
      await tick(14200);
      await tick(0);
      await tick(200);
      expect(h.engine.lastSeek, const Duration(seconds: 14));
      // Under way: from here on a restart is meant.
      h.engine.lastSeek = null;
      await tick(16500);
      await tick(200);
      expect(h.engine.lastSeek, isNull);
      await closePage(tester);
    });

    testWidgets('a seek by hand wins over the time that was asked for', (
      tester,
    ) async {
      final h = await openPage(
        tester,
        _api(detailOf(_t('1'), comments: [_c(1, 14)])),
        '/track/1',
      );
      await tester.tap(_in(CommentsSection, find.text('0:14')));
      await settle(tester);
      h.controls.seekFraction(0.5);
      h.engine.emitPosition(const Duration(milliseconds: 200));
      await settle(tester);
      expect(h.engine.lastSeek, const Duration(seconds: 50));
      await closePage(tester);
    });

    testWidgets('a face on the waveform plays from there too', (tester) async {
      final h = await openPage(
        tester,
        _api(detailOf(_t('1'), comments: [_c(1, 40)])),
        '/track/1',
      );
      h.controls.play(_t('1'));
      await settle(tester);
      await tester.tap(_in(TrackHeader, find.byType(WaveAvatar)));
      await settle(tester);
      expect(h.engine.lastSeek, const Duration(seconds: 40));
      await closePage(tester);
    });

    testWidgets('none', (tester) async {
      await openPage(tester, _api(detailOf(_t('1'))), '/track/1');
      expect(find.text('No comments yet'), findsOneWidget);
      await closePage(tester);
    });
  });

  group('actions', () {
    Finder chip(String label) => find.widgetWithText(WaveChip, label);

    testWidgets('like and repost count at once and are written', (
      tester,
    ) async {
      final api = _api(detailOf(_t('1')));
      await openPage(tester, api, '/track/1');
      await tester.tap(chip('10'));
      await settle(tester);
      expect(chip('11'), findsOneWidget);
      expect(tester.widget<WaveChip>(chip('11')).selected, isTrue);
      await tester.tap(chip('20'));
      await settle(tester);
      expect(chip('21'), findsOneWidget);
      expect(api.writes, ['like 1 true', 'repost 1 true']);
      await tester.tap(chip('11'));
      await settle(tester);
      expect(chip('10'), findsOneWidget);
      await closePage(tester);
    });

    testWidgets('a failed write is taken back and told about', (tester) async {
      final api = _api(detailOf(_t('1')))..outcome = LikeOutcome.failed;
      await openPage(tester, api, '/track/1');
      await tester.tap(chip('10'));
      await settle(tester);
      expect(chip('10'), findsOneWidget);
      expect(find.text("Couldn't save your like"), findsOneWidget);
      await tester.tap(chip('20'));
      await settle(tester);
      expect(chip('20'), findsOneWidget);
      expect(api.writes, ['like 1 true', 'repost 1 true']);
      await closePage(tester);
    });

    testWidgets('signed out, they offer to sign in', (tester) async {
      final api = _api(detailOf(_t('1')));
      await openPage(tester, api, '/track/1', signedIn: false);
      for (final button in [
        chip('10'),
        chip('20'),
        _in(TrackActions, find.text('Follow')),
      ]) {
        await tester.tap(button);
        await settle(tester);
        expect(
          find.text('Use your SoundCloud account. A free one is enough.'),
          findsOneWidget,
        );
        Navigator.of(
          tester.element(find.byType(TrackActions)),
          rootNavigator: true,
        ).pop();
        await settle(tester);
      }
      expect(api.writes, isEmpty);
      expect(chip('10'), findsOneWidget);
      await closePage(tester);
    });

    testWidgets('follow the author', (tester) async {
      final api = _api(detailOf(_t('1')));
      await openPage(tester, api, '/track/1');
      await tester.tap(_in(TrackActions, find.text('Follow')));
      await settle(tester);
      expect(api.writes, ['follow 77 true']);
      expect(_in(TrackActions, find.text('Following')), findsOneWidget);
      await closePage(tester);
    });

    testWidgets('no Follow on an own track', (tester) async {
      await openPage(tester, _api(detailOf(_t('1'))), '/track/1', userId: '77');
      expect(find.text('Follow'), findsNothing);
      await closePage(tester);
    });

    testWidgets('copy the link', (tester) async {
      final h = await openPage(tester, _api(detailOf(_t('1'))), '/track/1');
      await tester.tap(chip('Copy link'));
      await settle(tester);
      expect(h.copied, ['https://soundcloud.com/a/b']);
      expect(find.text('Link copied'), findsOneWidget);
      await closePage(tester);
    });

    testWidgets('a track without a link says so', (tester) async {
      final h = await openPage(
        tester,
        _api(detailOf(_t('1', link: null))),
        '/track/1',
      );
      await tester.tap(chip('Copy link'));
      await settle(tester);
      expect(h.copied, isEmpty);
      expect(find.text('This track has no link'), findsOneWidget);
      await tester.tap(iconButton('More').first);
      await settle(tester);
      expect(find.text('Play next'), findsOneWidget);
      expect(find.text('Open on SoundCloud'), findsNothing);
      await closePage(tester);
    });

    testWidgets('more: play next, copy, open', (tester) async {
      final h = await openPage(tester, _api(detailOf(_t('1'))), '/track/1');
      h.controls.play(_t('8'), queue: [_t('8'), _t('9')]);
      await settle(tester);
      await tester.tap(iconButton('More').first);
      await settle(tester);
      expect(find.text('Open on SoundCloud'), findsOneWidget);
      await tester.tap(find.text('Play next'));
      await settle(tester);
      expect(h.controls.upcomingTracks.first.id, '1');
      await closePage(tester);
    });

    testWidgets('start the station', (tester) async {
      final api = _api(detailOf(_t('1')))..station = [_t('1'), _t('s2')];
      final h = await openPage(tester, api, '/track/1');
      await tester.tap(chip('Start station'));
      await settle(tester);
      expect(api.stations, ['soundcloud:system-playlists:track-stations:1']);
      expect(h.controls.queueSnapshot.map((t) => t.id), ['1', 's2']);
      await closePage(tester);
    });

    testWidgets('the artist opens their page', (tester) async {
      final h = await openPage(tester, _api(detailOf(_t('1'))), '/track/1');
      await tester.tap(_in(TrackHeader, find.text('Sonya Wert')));
      await settle(tester);
      expect(h.path, '/artist/sonya');
      await closePage(tester);
    });
  });

  testWidgets('related: play, menu and page', (tester) async {
    final h = await openPage(
      tester,
      _api(detailOf(_t('1'), related: [_t('2'), _t('3')])),
      '/track/1',
    );
    final tile = _in(RelatedTracks, find.text('Track 2'));
    await tester.tap(tile, buttons: kSecondaryButton);
    await settle(tester);
    await tester.tap(find.text('Play').last);
    await settle(tester);
    expect(h.player.track?.id, '2');
    expect(h.controls.queueSnapshot.map((t) => t.id), ['1', '2', '3']);
    await tester.tap(tile);
    await settle(tester);
    expect(h.path, '/track/2');
    await closePage(tester);
  });

  testWidgets('a clicked cover travels to its place on the page', (
    tester,
  ) async {
    await openPage(
      tester,
      _api(detailOf(_t('1'), related: [_t('2')])),
      '/track/1',
    );
    Finder cover() =>
        find.byWidgetPredicate((w) => w is CoverArt && w.seed == '2');
    final from = tester.getRect(_in(RelatedTracks, cover()));
    await tester.tap(_in(RelatedTracks, find.text('Track 2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 120));
    // In flight there is one cover, over both pages.
    final flying = tester.getRect(cover());
    await settle(tester);
    final to = tester.getRect(_in(TrackHeader, cover()));
    expect(flying.width, inExclusiveRange(from.width, to.width));
    expect(flying.top, inExclusiveRange(to.top, from.top));
    await closePage(tester);
  });

  testWidgets('the right column: playlists and more by the author', (
    tester,
  ) async {
    const list = Collection(
      id: 'pl',
      title: 'Night trains',
      subtitle: 'by someone',
      kind: CollectionKind.playlist,
    );
    final api = _api(detailOf(_t('1'), inPlaylists: const [list]));
    final h = await openPage(tester, api, '/track/1');
    expect(find.text('More by Sonya Wert'), findsOneWidget);
    expect(api.profiles, 0);
    // The track of the page is not among them.
    expect(_in(TrackRail, find.text('Track 1')), findsNothing);
    await tester.tap(find.text('Track p1'));
    await settle(tester);
    expect(h.player.track?.id, 'p1');
    expect(h.controls.queueSnapshot.map((t) => t.id), ['p1', 'p2', 'p3', 'p4']);
    await tester.tap(find.text('Night trains'));
    await settle(tester);
    expect(find.text('playlist pl'), findsOneWidget);
    await closePage(tester);
  });

  testWidgets('without the author profile the page still works', (
    tester,
  ) async {
    await openPage(
      tester,
      _api(detailOf(_t('1')), authorFails: true),
      '/track/1',
    );
    expect(_in(TrackHeader, find.text('Track 1')), findsOneWidget);
    expect(find.text('Follow'), findsNothing);
    expect(find.textContaining('More by'), findsNothing);
    await closePage(tester);
  });

  testWidgets('loading: the cover waits in its place, then the page comes', (
    tester,
  ) async {
    final answer = Completer<TrackDetail>();
    final api = _api(detailOf(_t('1')))..onTrack = (_) => answer.future;
    await openPage(tester, api, '/track/1');
    final cover = _in(TrackHeader, find.byType(CoverHero));
    expect(tester.widget<CoverHero>(cover).tag, 'cover-track-1');
    expect(tester.widget<CoverHero>(cover).page, isTrue);
    final place = tester.getRect(cover);
    expect(find.byType(WaveSkeleton), findsWidgets);
    expect(_play(), findsNothing);
    answer.complete(detailOf(_t('1')));
    await settle(tester);
    expect(tester.getRect(cover), place);
    expect(find.byType(WaveSkeleton), findsNothing);
    expect(_play(), findsOneWidget);
    await closePage(tester);
  });

  testWidgets('a failure offers another try', (tester) async {
    var down = true;
    final api = _api(detailOf(_t('1')))
      ..onTrack = (_) async {
        if (down) throw Exception('SECRET');
        return detailOf(_t('1'));
      };
    await openPage(tester, api, '/track/1');
    expect(find.text("Couldn't load this track"), findsOneWidget);
    expect(find.textContaining('SECRET'), findsNothing);
    down = false;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.text("Couldn't load this track"), findsNothing);
    await settle(tester);
    expect(_in(TrackHeader, find.text('Track 1')), findsOneWidget);
    await closePage(tester);
  });

  testWidgets('next to the right column the title keeps its room', (
    tester,
  ) async {
    const title = 'Thirty five letters of a track name';
    await openPage(
      tester,
      _api(detailOf(_t('1', title: title))),
      '/track/1',
      size: const Size(584, 640),
    );
    final text = _in(TrackHeader, find.text(title));
    expect(tester.widget<Text>(text).style!.fontSize, 26);
    expect(tester.getSize(_in(TrackHeader, find.byType(CoverHero))).width, 150);
    expect(
      tester.getSize(_in(TrackHeader, find.byType(WaveformView))).width,
      greaterThanOrEqualTo(360),
    );
    await closePage(tester);
  });

  testWidgets('a long description folds', (tester) async {
    final text = List.generate(12, (i) => 'line $i').join('\n');
    await openPage(
      tester,
      _api(detailOf(_t('1', description: text))),
      '/track/1',
    );
    final block = find.byType(SelectableBlock);
    expect(block, findsNWidgets(2));
    final folded = tester.getSize(block.last).height;
    await tester.tap(find.text('Show more'));
    await settle(tester);
    expect(tester.getSize(block.last).height, greaterThan(folded * 2));
    await tester.tap(find.text('Show less'));
    await settle(tester);
    expect(tester.getSize(block.last).height, folded);
    await closePage(tester);
  });

  for (final size in const [Size(1440, 900), Size(584, 640), Size(704, 640)]) {
    testWidgets('long texts fit at $size', (tester) async {
      final long = 'Very long name of a thing ' * 8;
      await openPage(
        tester,
        _api(
          detailOf(
            _t('1', title: long, description: long * 6),
            comments: [
              Comment(id: 'x', author: long, timecodeMs: 99000, text: long),
            ],
            related: [_t('2', title: long)],
          ),
        ),
        '/track/1',
        size: size,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Up next'), findsNothing);
      await closePage(tester);
    });
  }
}
