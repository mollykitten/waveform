import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/lyrics/lyrics.dart';
import 'package:waveform_app/core/lyrics/lrclib_client.dart';
import 'package:waveform_app/core/lyrics/lyrics_provider.dart';
import 'package:waveform_app/core/storage/prefs_store.dart';
import 'package:waveform_app/features/lyrics/genius_link.dart';
import 'package:waveform_app/features/lyrics/lyrics_screen.dart';
import 'package:waveform_app/features/lyrics/lyrics_shift.dart';
import 'package:waveform_app/features/lyrics/widgets/break_bars.dart';
import 'package:waveform_app/features/lyrics/widgets/lyrics_page.dart';
import 'package:waveform_app/features/lyrics/widgets/sung_text.dart';
import 'package:waveform_app/features/lyrics/widgets/synced_lyrics.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import '../../shared/widgets/support.dart' show ApiStub, sample;
import '../../support/page_stage.dart';

class _Source implements LyricsSource {
  _Source(this.answer);
  FutureOr<Lyrics?> Function() answer;
  int asked = 0;

  @override
  Future<Lyrics?> find(LyricsKey track) async {
    asked++;
    return answer();
  }
}

/// Forty lines of four seconds; the third is a break.
final _timed = Lyrics(
  synced: true,
  lines: [
    for (var i = 0; i < 40; i++)
      LyricLine(
        i == 2 ? '' : 'made up line $i',
        start: Duration(seconds: 4 * i + 4),
        end: Duration(seconds: 4 * i + 8),
        words: [
          if (i == 1)
            for (final (n, (from, to)) in [(0, 4), (5, 7)].indexed)
              LyricWord(
                from: from,
                to: to,
                start: Duration(seconds: 8 + n),
                end: Duration(seconds: 9 + n),
              ),
        ],
      ),
  ],
);

const _fromGenius = Lyrics(lines: [LyricLine('words of genius')]);

/// Preferences in memory.
class _Prefs extends PrefsStore {
  final saved = <String, String>{};

  @override
  Future<String?> readString(String key) async => saved[key];
  @override
  Future<void> writeString(String key, String value) async =>
      saved[key] = value;
  @override
  Future<void> remove(String key) async => saved.remove(key);
}

void main() {
  final track = sample('one');

  Future<(PageStage, _Source)> open(
    WidgetTester tester,
    FutureOr<Lyrics?> Function() answer, {
    bool playing = true,
    Size size = const Size(1440, 900),
    List<Override> overrides = const [],
  }) async {
    final source = _Source(answer);
    final stage = await pumpPage(
      tester,
      location: '/lyrics',
      path: '/lyrics',
      build: (_) => const LyricsScreen(),
      api: ApiStub(),
      size: size,
      overrides: [lyricsSourceProvider.overrideWithValue(source), ...overrides],
    );
    if (playing) {
      stage.player.play(track);
      // Paused, so that the test alone moves the time.
      stage.player.toggle();
      await settlePage(tester);
    }
    return (stage, source);
  }

  /// The text of the line that is lit, or null.
  String? lit(WidgetTester tester) => tester
      .widgetList<SungText>(find.byType(SungText))
      .where((text) => text.light.value == 1)
      .map((text) => text.line.text)
      .singleOrNull;

  testWidgets('says so when nothing plays and asks nobody', (tester) async {
    final (_, source) = await open(tester, () => _timed, playing: false);
    expect(find.text('Nothing is playing'), findsOneWidget);
    expect(source.asked, 0);
  });

  testWidgets('the line being sung is lit at the reading height', (
    tester,
  ) async {
    final (stage, _) = await open(tester, () => _timed);
    expect(lit(tester), isNull);

    stage.player.tick(const Duration(seconds: 4 * 20 + 5));
    await settlePage(tester);

    expect(lit(tester), 'made up line 20');
    final top = tester.getTopLeft(find.text('made up line 20')).dy;
    expect(top, closeTo(900 * LyricsPage.readingHeight, 40));
  });

  testWidgets('a change that is not about time leaves the light alone', (
    tester,
  ) async {
    final (stage, _) = await open(tester, () => _timed);
    stage.player.tick(const Duration(milliseconds: 11500));
    stage.player.toggle();
    await tester.pump();
    // The line at 12 s comes up although the player last said 11.5 s.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    Duration now() => tester
        .widgetList<SungText>(find.byType(SungText))
        .map((text) => text.position.value)
        .followedBy(
          tester
              .widgetList<BreakBars>(find.byType(BreakBars))
              .map((bars) => bars.position.value),
        )
        .reduce((a, b) => a > b ? a : b);
    final before = now();
    expect(before, greaterThan(const Duration(seconds: 12)));

    stage.player.setVolume(0.3);
    await tester.pump();
    expect(now(), greaterThanOrEqualTo(before));
    stage.player.toggle();
    await tester.pump();
  });

  testWidgets('only the lit line follows the time', (tester) async {
    final (stage, _) = await open(tester, () => _timed);
    stage.player.tick(const Duration(seconds: 4 * 20 + 5));
    await settlePage(tester);
    final following = tester
        .widgetList<SungText>(find.byType(SungText))
        .where((text) => text.position.value > Duration.zero);
    expect(following.map((text) => text.line.text), ['made up line 20']);
  });

  testWidgets('a repeat goes back to the first lines', (tester) async {
    final (stage, _) = await open(tester, () => _timed);
    stage.player.tick(const Duration(seconds: 4 * 20 + 5));
    await settlePage(tester);
    stage.player.tick(const Duration(seconds: 5));
    await settlePage(tester);
    expect(lit(tester), 'made up line 0');
  });

  testWidgets('asks nobody while another page covers it', (tester) async {
    final (stage, source) = await open(tester, () => _timed);
    expect(source.asked, 1);
    unawaited(stage.router.push('/track/x'));
    await settlePage(tester);
    stage.player.pick(sample('two'));
    await settlePage(tester);
    expect(source.asked, 1);

    stage.router.pop();
    await settlePage(tester);
    expect(source.asked, 2);
  });

  testWidgets('a break shows the bars', (tester) async {
    await open(tester, () => _timed);
    expect(find.byType(BreakBars), findsOneWidget);
    expect(find.bySemanticsLabel('Instrumental break'), findsOneWidget);
  });

  testWidgets('words light up without an error at any moment', (tester) async {
    final (stage, _) = await open(tester, () => _timed);
    for (var ms = 7500; ms < 13000; ms += 125) {
      stage.player.tick(Duration(milliseconds: ms));
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a press on a line plays from there', (tester) async {
    final (stage, _) = await open(tester, () => _timed);
    await tester.tap(find.text('made up line 1'));
    await settlePage(tester);
    final fraction = 8000 / track.durationMs;
    expect(stage.player.calls.last, 'seek ${fraction.toStringAsFixed(2)}');
  });

  testWidgets('scrolling by hand stops the following until asked', (
    tester,
  ) async {
    final (stage, _) = await open(tester, () => _timed);
    bool offered() => tester
        .widget<WaveReveal>(
          find.descendant(
            of: find.byType(SyncedLyrics),
            matching: find.byType(WaveReveal),
          ),
        )
        .visible;
    double scrolled() => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(LyricsPage),
            matching: find.byType(Scrollable),
          ),
        )
        .position
        .pixels;
    expect(offered(), isFalse);

    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    pointer.hover(const Offset(400, 400));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 900)));
    await settlePage(tester);
    expect(offered(), isTrue);
    final byHand = scrolled();
    expect(byHand, 900);

    stage.player.tick(const Duration(seconds: 9));
    await settlePage(tester);
    expect(scrolled(), byHand);

    await tester.tap(find.text('Follow the song'));
    await settlePage(tester);
    expect(offered(), isFalse);
    expect(scrolled(), lessThan(byHand));
  });

  testWidgets('lyrics without timing are plain text', (tester) async {
    await open(
      tester,
      () => const Lyrics(lines: [LyricLine('one'), LyricLine('two')]),
    );
    expect(find.text('one\ntwo'), findsOneWidget);
    expect(find.byType(SyncedLyrics), findsNothing);
  });

  testWidgets('offers Genius when there are none', (tester) async {
    await open(tester, () => null);
    expect(find.text('No lyrics for this track'), findsOneWidget);
    expect(find.text('Search Genius'), findsOneWidget);
  });

  testWidgets('searches Genius in a window for an unknown song', (
    tester,
  ) async {
    final opened = <Uri>[];
    await open(
      tester,
      () => null,
      overrides: [
        geniusPageProvider.overrideWith((ref, key) => null),
        geniusWindowProvider.overrideWithValue((uri) async => opened.add(uri)),
      ],
    );
    await tester.tap(find.text('Search Genius'));
    await settlePage(tester);
    expect(opened, [geniusSearchUrl(track)]);
  });

  testWidgets('opens the page when Genius does not give the words', (
    tester,
  ) async {
    final page = Uri.parse('https://genius.com/right');
    final opened = <Uri>[];
    await open(
      tester,
      () => null,
      overrides: [
        geniusPageProvider.overrideWith((ref, key) => page),
        geniusLyricsProvider.overrideWith((ref, key) => throw 'a check'),
        geniusWindowProvider.overrideWithValue((uri) async => opened.add(uri)),
      ],
    );
    await tester.tap(find.text('Read on Genius'));
    await settlePage(tester);
    expect(opened, [page]);
  });

  testWidgets('Genius is not asked while there are lyrics', (tester) async {
    var asked = 0;
    await open(
      tester,
      () => _timed,
      overrides: [
        geniusPageProvider.overrideWith((ref, key) {
          asked++;
          return null;
        }),
      ],
    );
    expect(asked, 0);
  });

  testWidgets('an instrumental track says so', (tester) async {
    await open(tester, () => const Lyrics.instrumental());
    expect(find.text('This one is instrumental'), findsOneWidget);
  });

  testWidgets('a failure can be tried again', (tester) async {
    final (_, source) = await open(tester, () => throw Exception('offline'));
    expect(find.text("Couldn't load the lyrics"), findsOneWidget);
    source.answer = () => _timed;
    await tester.tap(find.text('Try again'));
    await settlePage(tester);
    expect(find.byType(SyncedLyrics), findsOneWidget);
    expect(source.asked, 2);
  });

  testWidgets('another track brings its own lyrics', (tester) async {
    final (stage, source) = await open(tester, () => _timed);
    source.answer = () => const Lyrics(lines: [LyricLine('other words')]);
    stage.player.pick(sample('two'));
    await settlePage(tester);
    expect(find.text('other words'), findsOneWidget);
    expect(find.byType(SyncedLyrics), findsNothing);
  });

  for (final size in const [Size(700, 560), Size(1200, 800)]) {
    testWidgets('fits $size', (tester) async {
      await open(tester, () => _timed, size: size);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('shows the words of Genius when LRCLIB has none', (tester) async {
    await open(
      tester,
      () => null,
      overrides: [geniusLyricsProvider.overrideWith((ref, key) => _fromGenius)],
    );
    expect(find.text('words of genius'), findsOneWidget);
    expect(find.text('Genius'), findsOneWidget);
    expect(find.text('Back to LRCLIB'), findsNothing);
  });

  testWidgets('wrong words can be swapped for those of Genius', (tester) async {
    await open(
      tester,
      () => const Lyrics(lines: [LyricLine('wrong words')]),
      overrides: [geniusLyricsProvider.overrideWith((ref, key) => _fromGenius)],
    );
    await tester.tap(find.text('Try Genius'));
    await settlePage(tester);
    expect(find.text('words of genius'), findsOneWidget);

    await tester.tap(find.text('Back to LRCLIB'));
    await settlePage(tester);
    expect(find.text('wrong words'), findsOneWidget);
  });

  testWidgets('words for another length can be moved, and stay so', (
    tester,
  ) async {
    final prefs = _Prefs();
    final (stage, _) = await open(
      tester,
      () => Lyrics(lines: _timed.lines, synced: true, offLength: true),
      overrides: [lyricsShiftStoreProvider.overrideWithValue(prefs)],
    );
    stage.player.tick(const Duration(seconds: 4 * 20 + 5));
    await settlePage(tester);
    expect(lit(tester), 'made up line 20');

    // Line 20 starts at 84 s, now at 85.5 s.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.bySemanticsLabel('Words later'));
      await settlePage(tester);
    }
    expect(find.text('1.5 s later'), findsOneWidget);
    expect(lit(tester), 'made up line 19');
    expect(prefs.saved, {'lyricsShift.one': '1500'});

    await tester.tap(find.text('made up line 20'));
    await settlePage(tester);
    final fraction = 85500 / track.durationMs;
    expect(stage.player.calls.last, 'seek ${fraction.toStringAsFixed(2)}');

    await tester.tap(find.text('1.5 s later'));
    await settlePage(tester);
    expect(find.text('As written'), findsOneWidget);
    expect(prefs.saved, isEmpty);
  });

  testWidgets('a remembered shift comes back', (tester) async {
    final prefs = _Prefs()..saved['lyricsShift.one'] = '-2000';
    await open(
      tester,
      () => Lyrics(lines: _timed.lines, synced: true, offLength: true),
      overrides: [lyricsShiftStoreProvider.overrideWithValue(prefs)],
    );
    expect(find.text('2 s earlier'), findsOneWidget);
  });

  testWidgets('exact timings have nothing to move', (tester) async {
    await open(tester, () => _timed);
    expect(find.bySemanticsLabel('Words later'), findsNothing);
  });

  testWidgets('Genius can be asked again after a failure', (tester) async {
    var asked = 0;
    final opened = <Uri>[];
    await open(
      tester,
      () => const Lyrics(lines: [LyricLine('wrong words')]),
      overrides: [
        geniusPageProvider.overrideWith(
          (ref, key) => Uri.parse('https://genius.com/right'),
        ),
        geniusLyricsProvider.overrideWith(
          (ref, key) async => asked++ == 0 ? throw 'offline' : _fromGenius,
        ),
        geniusWindowProvider.overrideWithValue((uri) async => opened.add(uri)),
      ],
    );
    await tester.tap(find.text('Try Genius'));
    await settlePage(tester);
    expect(opened, hasLength(1));

    await tester.tap(find.text('Try Genius'));
    await settlePage(tester);
    expect(find.text('words of genius'), findsOneWidget);
    expect(opened, hasLength(1));
  });

  testWidgets('another track does not leave the asking behind', (tester) async {
    final answer = Completer<Lyrics?>();
    final (stage, _) = await open(
      tester,
      () => const Lyrics(lines: [LyricLine('wrong words')]),
      overrides: [
        geniusLyricsProvider.overrideWith((ref, key) => answer.future),
      ],
    );
    await tester.tap(find.text('Try Genius'));
    await tester.pump();
    expect(find.text('Asking Genius…'), findsOneWidget);
    stage.player.pick(sample('two'));
    await settlePage(tester);
    answer.complete(_fromGenius);
    await settlePage(tester);
    expect(find.text('wrong words'), findsOneWidget);

    stage.player.pick(track);
    await settlePage(tester);
    expect(find.text('Try Genius'), findsOneWidget);
  });

  testWidgets('a line after the end of the track does not end it', (
    tester,
  ) async {
    final (stage, _) = await open(
      tester,
      () => Lyrics(
        synced: true,
        offLength: true,
        lines: [
          LyricLine(
            'late',
            start: Duration(milliseconds: 2 * track.durationMs),
          ),
        ],
      ),
      overrides: [lyricsShiftStoreProvider.overrideWithValue(_Prefs())],
    );
    final before = [...stage.player.calls];
    await tester.tap(find.text('late'));
    await settlePage(tester);
    expect(stage.player.calls, before);
  });
}
