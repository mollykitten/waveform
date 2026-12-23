import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:waveform_app/app/router.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/app/theme/theme_mode_provider.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/core/storage/prefs_store.dart';
import 'package:waveform_app/features/onboarding/onboarding_gate.dart';
import 'package:waveform_app/features/onboarding/onboarding_screen.dart';
import 'package:waveform_app/features/recommendations/widgets/wave_ribbon.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import '../support/memory_prefs.dart';
import '../support/package_fonts.dart';

void main() {
  setUpAll(loadGeologica);

  late Directory dir;
  late PrefsStore store;
  late MemoryPrefs memory;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('onboarding_test');
    store = PrefsStore(directory: () async => dir);
    memory = MemoryPrefs();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  void useDesktopViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<GoRouter> pumpTour(
    WidgetTester tester,
    OnboardingGate gate, {
    bool reduced = false,
    Size size = const Size(1280, 800),
  }) async {
    useDesktopViewport(tester);
    tester.view.physicalSize = size;
    final router = GoRouter(
      initialLocation: '/',
      refreshListenable: gate,
      redirect: onboardingRedirect(gate),
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('home')),
        GoRoute(path: '/welcome', builder: (_, _) => const OnboardingScreen()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          onboardingGateProvider.overrideWithValue(gate),
          themePrefsStoreProvider.overrideWithValue(memory),
        ],
        child: MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: router,
          builder: (_, child) => MediaQuery(
            data: MediaQueryData(size: size, disableAnimations: reduced),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pump();
    return router;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// The step whose bar is the current one, from 1.
  int step(WidgetTester tester) {
    final bar = tester
        .widgetList<WavePressable>(find.byType(WavePressable))
        .singleWhere(
          (w) => (w.label ?? '').startsWith('Step ') && w.selected == true,
        );
    return int.parse(bar.label!.split(' ')[1]);
  }

  testWidgets('first launch redirects to the onboarding', (tester) async {
    final gate = OnboardingGate(store: memory, seen: false);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate);

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(step(tester), 1);
    expect(find.text('home'), findsNothing);
  });

  testWidgets('a seen onboarding opens straight on /', (tester) async {
    final gate = OnboardingGate(store: memory);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate);

    expect(find.text('home'), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
  });

  testWidgets('the real router guards every route until seen', (tester) async {
    useDesktopViewport(tester);
    onboardingGate.value = false;
    addTearDown(() => onboardingGate.value = true);
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: appRouter)),
    );
    appRouter.go('/library');
    await tester.pump();
    await tester.pump();

    expect(find.byType(OnboardingScreen), findsOneWidget);
  });

  testWidgets('buttons, keys and bars walk the five steps', (tester) async {
    final gate = OnboardingGate(store: memory, seen: false);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate);
    expect(find.text('Back'), findsNothing);

    await tester.tap(find.text('Get started'));
    await settle(tester);
    expect(step(tester), 2);
    await tester.tap(find.text('Browse without an account'));
    await settle(tester);
    expect(step(tester), 3);
    await tester.tap(find.text('Continue'));
    await settle(tester);
    expect(step(tester), 4);
    await tester.tap(find.text('Back'));
    await settle(tester);
    expect(step(tester), 3);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle(tester);
    expect(step(tester), 4);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await settle(tester);
    expect(step(tester), 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(step(tester), 4);

    await tester.tap(find.bySemanticsLabel('Step 5 of 5'));
    await settle(tester);
    expect(find.text('Start listening'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    // Not the way out: the themes stand in a row here.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle(tester);
    expect(step(tester), 5);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a clicked step slides in 24 px, a key opens it at once', (
    tester,
  ) async {
    final gate = OnboardingGate(store: memory, seen: false);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate);
    final title = find.text('Bring your SoundCloud with you');

    await tester.tap(find.text('Get started'));
    await tester.pump();
    final start = tester.getTopLeft(title).dx;
    await tester.pump(const Duration(milliseconds: 280));
    await tester.pump();
    final end = tester.getTopLeft(title).dx;
    expect(start - end, closeTo(24, 0.5));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(tester.getTopLeft(title).dx, end);
  });

  testWidgets('the old step fades in place and takes no clicks', (
    tester,
  ) async {
    final gate = OnboardingGate(store: memory, seen: false);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate);
    final old = find.text('Get started');
    final place = tester.getTopLeft(old);
    await tester.tap(old);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // A pixel or two is the button still coming back from the press.
    expect(tester.getTopLeft(old).dx, closeTo(place.dx, 3));
    expect(old.hitTestable(), findsNothing);
    await settle(tester);
  });

  testWidgets('one wave flows from step 1 into the colours of step 3', (
    tester,
  ) async {
    final gate = OnboardingGate(store: memory, seen: false);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate);
    final wave = tester.state(find.byType(WaveRibbon));
    // The rippling wave of the design, not the calm one of a paused track.
    expect(tester.widget<WaveRibbon>(find.byType(WaveRibbon)).playing, isTrue);
    Color background() =>
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor!;
    expect(background(), WaveColors.dark.bg);

    await tester.tap(find.bySemanticsLabel('Step 3 of 5'));
    await settle(tester);
    expect(tester.state(find.byType(WaveRibbon)), same(wave));
    expect(background(), isNot(WaveColors.dark.bg));

    await tester.tap(find.text('Continue'));
    await settle(tester);
    expect(background(), WaveColors.dark.bg);
  });

  testWidgets('the last step sets the theme', (tester) async {
    final gate = OnboardingGate(store: memory, seen: false);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate);
    await tester.tap(find.bySemanticsLabel('Step 5 of 5'));
    await settle(tester);
    await tester.tap(find.text('Light'));
    await settle(tester);
    expect(memory.values[themeModePrefsKey], 'light');
    // Arrows on a chosen theme move between themes, not steps.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await settle(tester);
    expect(step(tester), 5);
    expect(memory.values[themeModePrefsKey], 'dark');
  });

  testWidgets('every step fits the smallest window', (tester) async {
    final gate = OnboardingGate(store: memory, seen: false);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate, size: const Size(960, 640));
    for (var i = 1; i <= 5; i++) {
      expect(step(tester), i);
      expect(tester.takeException(), isNull, reason: 'step $i');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await settle(tester);
    }
  });

  testWidgets('start listening stores the flag and opens /', (tester) async {
    final gate = OnboardingGate(store: memory, seen: false);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate);
    await tester.tap(find.text('Get started'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Step 5 of 5'));
    await settle(tester);

    await tester.tap(find.text('Start listening'));
    await settle(tester);

    expect(find.text('home'), findsOneWidget);
    expect(gate.value, isTrue);
    expect(memory.values[OnboardingGate.prefsKey], isTrue);
  });

  testWidgets('escape skips and stores the flag', (tester) async {
    final gate = OnboardingGate(store: memory, seen: false);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);

    expect(find.text('home'), findsOneWidget);
    expect(memory.values[OnboardingGate.prefsKey], isTrue);
  });

  testWidgets('reset clears the flag and returns to the tour', (tester) async {
    final gate = OnboardingGate(store: memory);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate);
    expect(find.text('home'), findsOneWidget);

    await gate.reset();
    await settle(tester);

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(memory.values[OnboardingGate.prefsKey], isFalse);
  });

  testWidgets('restore reads the stored flag', (tester) async {
    final gate = OnboardingGate(store: store);
    addTearDown(gate.dispose);
    await tester.runAsync(gate.restore);
    expect(gate.value, isFalse);

    await tester.runAsync(gate.complete);
    final fresh = OnboardingGate(store: store, seen: false);
    addTearDown(fresh.dispose);
    await tester.runAsync(fresh.restore);
    expect(fresh.value, isTrue);
  });

  testWidgets('reduced motion renders every step without animating', (
    tester,
  ) async {
    final gate = OnboardingGate(store: memory, seen: false);
    addTearDown(gate.dispose);
    await pumpTour(tester, gate, reduced: true);

    for (final step in [
      'Get started',
      'Browse without an account',
      'Continue',
      'Continue',
    ]) {
      expect(find.text(step), findsOneWidget);
      await tester.tap(find.text(step));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Start listening'), findsOneWidget);
    // Nothing is left animating: a settle must not time out.
    await tester.pumpAndSettle();
  });
}
