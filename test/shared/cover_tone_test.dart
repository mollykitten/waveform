import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:talker_riverpod_logger/talker_riverpod_logger.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/app/theme/wave_type.dart';
import 'package:waveform_app/core/cover/cover_palette.dart';
import 'package:waveform_app/core/cover/cover_providers.dart';
import 'package:waveform_app/core/cover/cover_seed.dart';
import 'package:waveform_app/main.dart';
import 'package:waveform_app/shared/widgets/cover_tone.dart';

const _red = CoverSeed(0.47, 0.15);
const _blue = CoverSeed(4.6, 0.12);

const _a = 'https://example.test/a.jpg?token=secret';
const _b = 'https://example.test/b.jpg';

/// The url of the "playing cover", driven by the test.
class _Url extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? url) => state = url;
}

final _urlProvider = NotifierProvider<_Url, String?>(_Url.new);

class _Probe {
  late WaveColors colors;
  late TextStyle small;
  late ThemeData theme;
}

class _Harness {
  _Harness(this.load);

  /// Answers each load of a cover's seed.
  final Future<CoverSeed?> Function(String url) load;
  final probe = _Probe();
  late final ProviderContainer container = ProviderContainer(
    overrides: [
      coverToneUrlProvider.overrideWith((ref) => ref.watch(_urlProvider)),
      coverSeedProvider.overrideWith((ref, url) => load(url)),
    ],
  );

  Future<void> pump(
    WidgetTester tester, {
    WaveColors theme = WaveColors.dark,
    Brightness brightness = Brightness.dark,
    bool reduced = false,
    bool active = true,
  }) => tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        themeAnimationDuration: Duration.zero,
        theme: ThemeData(brightness: brightness, extensions: [theme]),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: child!,
        ),
        home: CoverTone(
          active: active,
          child: Builder(
            builder: (context) {
              probe.colors = context.colors;
              probe.small = context.type.small;
              probe.theme = Theme.of(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    ),
  );

  void play(String? url) => container.read(_urlProvider.notifier).set(url);
}

_Harness _harness(Future<CoverSeed?> Function(String url) load) {
  final harness = _Harness(load);
  addTearDown(harness.container.dispose);
  return harness;
}

Matcher _tinted(CoverSeed seed, [Brightness brightness = Brightness.dark]) {
  final p = coverPalette(seed, brightness);
  return equals(
    WaveColors(
      bg: p.cover,
      surface: p.coverSurface,
      surface2: p.coverLine,
      line: p.coverLine,
      waveLow: p.coverLine,
      textHi: p.coverHi,
      accent: p.coverHi,
      textMid: p.coverMid,
      wave: p.coverWave,
    ),
  );
}

WaveColors _neutral(WaveColors base) => base.copyWith(
  bg: base.surface,
  surface: base.surface2,
  surface2: base.surface2,
);

void main() {
  testWidgets('without a track the column sits on surface', (tester) async {
    final h = _harness((_) async => _red);
    await h.pump(tester);

    expect(h.probe.colors, _neutral(WaveColors.dark));
  });

  testWidgets('the cover palette reaches context.colors and type', (
    tester,
  ) async {
    final h = _harness((_) async => _red);
    await h.pump(tester);
    h.play(_a);
    await tester.pumpAndSettle();

    expect(h.probe.colors, _tinted(_red));
    expect(h.probe.small.color, h.probe.colors.textMid);
  });

  testWidgets('it follows the cover only while active', (tester) async {
    final h = _harness((_) async => _red);
    h.play(_a);
    await h.pump(tester, active: false);
    await tester.pumpAndSettle();
    expect(h.probe.colors, WaveColors.dark);

    await h.pump(tester);
    await tester.pump(const Duration(milliseconds: 60));
    expect(h.probe.colors, isNot(WaveColors.dark));
    expect(h.probe.colors, isNot(_tinted(_red)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(h.probe.colors, _tinted(_red));

    await h.pump(tester, active: false);
    await tester.pumpAndSettle();
    expect(h.probe.colors, WaveColors.dark);
  });

  testWidgets('Material parts take the cover palette too', (tester) async {
    final h = _harness((_) async => _red);
    await h.pump(tester);
    h.play(_a);
    await tester.pumpAndSettle();

    final theme = h.probe.theme;
    final colors = h.probe.colors;
    expect(theme.popupMenuTheme.color, colors.surface2);
    expect(theme.scrollbarTheme.thumbColor!.resolve({}), colors.wave);
    expect(theme.textSelectionTheme.cursorColor, colors.accent);
    expect(theme.tooltipTheme.textStyle!.color, colors.textHi);
  });

  testWidgets('a light theme takes the light palette', (tester) async {
    final h = _harness((_) async => _red);
    h.play(_a);
    await h.pump(tester, theme: WaveColors.light, brightness: Brightness.light);
    await tester.pumpAndSettle();

    expect(h.probe.colors, _tinted(_red, Brightness.light));
  });

  testWidgets('the colour takes 400 ms to change', (tester) async {
    final h = _harness((url) async => url == _a ? _red : _blue);
    h.play(_a);
    await h.pump(tester);
    await tester.pumpAndSettle();

    h.play(_b);
    // One frame to ask for the new seed, one to start moving to it.
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(h.probe.colors, isNot(_tinted(_red)));
    expect(h.probe.colors, isNot(_tinted(_blue)));
    await tester.pump(const Duration(milliseconds: 310));
    expect(h.probe.colors, _tinted(_blue));
  });

  testWidgets('reduced motion has no in-between frames', (tester) async {
    final h = _harness((url) async => url == _a ? _red : _blue);
    h.play(_a);
    await h.pump(tester, reduced: true);
    await tester.pumpAndSettle();

    h.play(_b);
    final seen = <WaveColors>{};
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      seen.add(h.probe.colors);
    }

    expect(seen.length, lessThanOrEqualTo(2));
    expect(h.probe.colors, _tinted(_blue));
    expect(seen.difference({h.probe.colors}), everyElement(_tinted(_red)));
  });

  testWidgets('the old colour stays while the next one is computed', (
    tester,
  ) async {
    final next = Completer<CoverSeed?>();
    final h = _harness((url) async => url == _a ? _red : next.future);
    h.play(_a);
    await h.pump(tester);
    await tester.pumpAndSettle();

    h.play(_b);
    await tester.pumpAndSettle();
    expect(h.probe.colors, _tinted(_red));

    next.complete(_blue);
    await tester.pumpAndSettle();
    expect(h.probe.colors, _tinted(_blue));
  });

  testWidgets('switching the setting off removes the tint', (tester) async {
    final h = _harness((_) async => _red);
    h.play(_a);
    await h.pump(tester);
    await tester.pumpAndSettle();

    h.container.read(coverColorProvider.notifier).set(false);
    await tester.pumpAndSettle();

    expect(h.probe.colors, _neutral(WaveColors.dark));
  });

  testWidgets('a failed cover is retried until the network is back', (
    tester,
  ) async {
    var online = false;
    var loads = 0;
    final h = _harness((_) async {
      loads++;
      return online ? _red : null;
    });
    h.play(_a);
    await h.pump(tester);
    await tester.pumpAndSettle();
    expect(h.probe.colors, _neutral(WaveColors.dark));

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(loads, 2);

    online = true;
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(loads, 3);
    expect(h.probe.colors, _tinted(_red));

    await tester.pump(const Duration(minutes: 10));
    expect(loads, 3);
  });

  Future<String> providerLog(
    bool Function(ProviderBase<Object?>)? filter,
  ) async {
    final talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
    final container = ProviderContainer(
      observers: [
        TalkerRiverpodObserver(
          talker: talker,
          settings: TalkerRiverpodLoggerSettings(providerFilter: filter),
        ),
      ],
      overrides: [
        coverSeedProvider.overrideWith((ref, url) async => _red),
        coverToneUrlProvider.overrideWith((ref) => _a),
      ],
    );
    addTearDown(container.dispose);

    await container.read(coverSeedProvider(_a).future);
    container.read(coverToneUrlProvider);
    container.read(_urlProvider);

    return talker.history.map((e) => e.generateTextMessage()).join('\n');
  }

  test('cover urls stay out of the provider log', () async {
    // Control: unfiltered, the observer does write the url.
    expect(await providerLog(null), contains('example.test'));

    final log = await providerLog(isLoggedProvider);
    expect(log, isNotEmpty);
    expect(log, isNot(contains('example.test')));
  });

  testWidgets('a theme change moves the tint instead of jumping', (
    tester,
  ) async {
    final h = _harness((_) async => _red);
    h.play(_a);
    await h.pump(tester);
    await tester.pumpAndSettle();

    await h.pump(tester, theme: WaveColors.light, brightness: Brightness.light);
    await tester.pump(const Duration(milliseconds: 100));

    expect(h.probe.colors, isNot(_tinted(_red)));
    expect(h.probe.colors, isNot(_tinted(_red, Brightness.light)));
    await tester.pumpAndSettle();
    expect(h.probe.colors, _tinted(_red, Brightness.light));
  });
}
