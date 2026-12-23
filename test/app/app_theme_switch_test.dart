import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/app.dart';
import 'package:waveform_app/app/router.dart';
import 'package:waveform_app/app/theme/appearance_prefs.dart';
import 'package:waveform_app/app/theme/theme_mode_provider.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/log/talker.dart';

import '../support/fake_audio_engine.dart';

class _MemoryTheme extends ThemeModeController {
  @override
  void set(ThemeMode mode) => state = mode;
}

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    required ThemeMode mode,
    bool reduce = false,
  }) async {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    appRouter.go('/');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          soundcloudApiProvider.overrideWithValue(const MockSoundcloudApi()),
          audioEngineProvider.overrideWithValue(FakeAudioEngine()),
          talkerProvider.overrideWithValue(Talker()),
          initialThemeModeProvider.overrideWithValue(mode),
          initialReduceMotionProvider.overrideWithValue(reduce),
          themeModeProvider.overrideWith(_MemoryTheme.new),
        ],
        child: const WaveformApp(),
      ),
    );
    return ProviderScope.containerOf(tester.element(find.byType(WaveformApp)));
  }

  WaveColors shown(WidgetTester tester) =>
      tester.element(find.byType(Navigator).first).colors;

  Future<void> finish(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 1));

  testWidgets('the first frame already has the stored theme', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pump(tester, mode: ThemeMode.dark);
    expect(shown(tester), WaveColors.dark);
    await finish(tester);
  });

  testWidgets('system follows the platform', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pump(tester, mode: ThemeMode.system);
    expect(shown(tester), WaveColors.dark);
    await finish(tester);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pump();
    await finish(tester);
    expect(shown(tester), WaveColors.light);
  });

  testWidgets('switching fades over 300 ms', (tester) async {
    final container = await pump(tester, mode: ThemeMode.dark);
    await finish(tester);
    container.read(themeModeProvider.notifier).set(ThemeMode.light);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(shown(tester), isNot(WaveColors.dark));
    expect(shown(tester), isNot(WaveColors.light));
    await tester.pump(const Duration(milliseconds: 160));
    expect(shown(tester), WaveColors.light);
    await finish(tester);
  });

  testWidgets('reduced motion switches at once', (tester) async {
    final container = await pump(tester, mode: ThemeMode.dark, reduce: true);
    await finish(tester);
    expect(
      MediaQuery.disableAnimationsOf(
        tester.element(find.byType(Navigator).first),
      ),
      isTrue,
    );
    container.read(themeModeProvider.notifier).set(ThemeMode.light);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(shown(tester), WaveColors.light);
    await finish(tester);
  });
}
