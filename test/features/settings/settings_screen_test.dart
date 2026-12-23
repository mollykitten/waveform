import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/app/theme/appearance_prefs.dart';
import 'package:waveform_app/app/theme/theme_mode_provider.dart';
import 'package:waveform_app/core/api/feeds.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/playback_prefs.dart';
import 'package:waveform_app/core/deeplinks/clipboard_watcher.dart';
import 'package:waveform_app/core/lastfm/lastfm_client.dart';
import 'package:waveform_app/core/lastfm/lastfm_session.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/core/update/update_backend.dart';
import 'package:waveform_app/core/update/update_controller.dart';
import 'package:waveform_app/features/settings/lastfm_setting.dart';
import 'package:waveform_app/features/settings/setting_sections.dart';
import 'package:waveform_app/features/settings/settings_screen.dart';
import 'package:waveform_app/features/settings/theme_picker.dart';
import 'package:waveform_app/shared/models/artist.dart';
import 'package:waveform_app/shared/models/track.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/view_mode.dart';

import '../../support/memory_prefs.dart';
import '../../support/package_fonts.dart';

class _Updates implements UpdateBackend {
  int checks = 0;

  @override
  String? get availableVersion => null;

  @override
  Future<UpdateOutcome> checkInBackground() async => UpdateOutcome.upToDate;

  @override
  Future<UpdateOutcome> checkNow() async {
    checks++;
    return UpdateOutcome.upToDate;
  }
}

const _me = Artist(
  id: '1',
  handle: 'katya',
  name: 'Катя Лунь с очень длинным именем, которое не помещается в строку',
  followers: 0,
);

class _Lastfm extends LastfmClient {
  _Lastfm() : super(Dio());

  @override
  Future<String?> getAuthToken() async => null;
}

void main() {
  late MemoryPrefs prefs;
  late _Updates updates;

  // Widths must be the shipped font's.
  setUpAll(loadGeologica);

  setUp(() {
    prefs = MemoryPrefs();
    updates = _Updates();
  });

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    Size size = const Size(1184, 848),
    bool signedIn = false,
    Widget home = const SettingsScreen(),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        soundcloudApiProvider.overrideWithValue(const MockSoundcloudApi()),
        railProvider.overrideWith(
          (_) => (me: _me, likes: <Track>[], history: <Track>[]),
        ),
        talkerProvider.overrideWithValue(Talker()),
        themePrefsStoreProvider.overrideWithValue(prefs),
        updatePrefsStoreProvider.overrideWithValue(prefs),
        updateBackendProvider.overrideWithValue(updates),
        lastfmClientProvider.overrideWithValue(_Lastfm()),
      ],
    );
    addTearDown(container.dispose);
    if (signedIn) {
      container.read(authControllerProvider.notifier).signIn('2-test-token');
    }
    Widget stub(String name) => Scaffold(body: Text('page $name'));
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(body: home),
        ),
        GoRoute(path: '/logs', builder: (_, _) => stub('logs')),
        GoRoute(path: '/welcome', builder: (_, _) => stub('welcome')),
        GoRoute(path: '/artist/:handle', builder: (_, _) => stub('artist')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    return container;
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  const sections = [
    'Account',
    'Appearance',
    'Playback',
    'Last.fm',
    'Links',
    'Storage',
    'Shortcuts',
    'Updates',
    'About',
  ];

  testWidgets('lists every section on the left and on the page', (
    tester,
  ) async {
    await pump(tester);
    for (final name in sections) {
      // Shortcuts have a Playback group of their own.
      expect(find.text(name), findsAtLeast(2), reason: name);
    }
  });

  testWidgets('a section name scrolls to its section and stays marked', (
    tester,
  ) async {
    await pump(tester, size: const Size(704, 588));
    Finder nav(String name) => find.byWidgetPredicate(
      (w) => w is WavePressable && w.label == name && w.selected == true,
    );
    expect(nav('Account'), findsOneWidget);

    await tester.tap(find.text('Shortcuts').first);
    await tester.pumpAndSettle();
    expect(nav('Shortcuts'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Shortcuts').last).dy, lessThan(80));

    await tester.tap(find.text('About').first);
    await tester.pumpAndSettle();
    expect(nav('About'), findsOneWidget);
    expect(find.text('Source code').hitTestable(), findsOneWidget);

    await tester.drag(find.text('Source code'), const Offset(0, 4000));
    await tester.pumpAndSettle();
    expect(nav('Account'), findsOneWidget);
  });

  testWidgets('arrows walk the section list', (tester) async {
    await pump(tester, size: const Size(704, 588));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(
      find.byWidgetPredicate(
        (w) => w is WavePressable && w.label == 'Playback' && w.selected!,
      ),
      findsOneWidget,
    );
  });

  testWidgets('the theme tiles apply and store the theme', (tester) async {
    final container = await pump(tester);
    expect(container.read(themeModeProvider), ThemeMode.system);
    await tester.tap(find.text('Light'));
    await tester.pump();
    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(prefs.values[themeModePrefsKey], 'light');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.tap(find.text('Dark'));
    await tester.pump();
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  testWidgets('arrows choose the theme from one tab stop', (tester) async {
    final container = await pump(
      tester,
      home: const Center(child: ThemePicker()),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(container.read(themeModeProvider), ThemeMode.dark);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(container.read(themeModeProvider), ThemeMode.light);
  });

  testWidgets('the switches act at once', (tester) async {
    final container = await pump(tester);
    Future<void> flip(String label) async {
      final target = find.byWidgetPredicate(
        (w) => w is WaveSwitch && w.label == label,
      );
      await reveal(tester, target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await flip('Color from the cover');
    expect(container.read(coverColorProvider), isFalse);
    expect(prefs.values[coverColorPrefsKey], isFalse);
    await flip('Reduce motion');
    expect(container.read(reduceMotionProvider), isTrue);
    expect(prefs.values[reduceMotionPrefsKey], isTrue);
    final links = container.read(clipboardWatchEnabledProvider);
    await flip('Offer to open copied links');
    expect(container.read(clipboardWatchEnabledProvider), !links);
  });

  testWidgets('layout and crossfade keep working', (tester) async {
    final container = await pump(tester);
    await reveal(tester, find.text('List'));
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    expect(container.read(viewModeProvider), ViewMode.list);

    expect(find.text('Gapless'), findsOneWidget);
    final slider = find.byType(WaveSlider);
    await reveal(tester, slider);
    await tester.tapAt(tester.getTopRight(slider) + const Offset(-8, 14));
    await tester.pumpAndSettle();
    expect(container.read(playbackPrefsProvider).crossfadeMs, 6000);
    expect(find.text('6 s'), findsOneWidget);
    await tester.tapAt(tester.getCenter(slider) + const Offset(9, 0));
    await tester.pumpAndSettle();
    expect(container.read(playbackPrefsProvider).crossfadeMs % 500, 0);
  });

  testWidgets('the account row signs in and out', (tester) async {
    final container = await pump(tester, signedIn: true);
    expect(find.text('Signed in as @katya'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(container.read(authControllerProvider).isAuthenticated, isFalse);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('the profile opens from the account row', (tester) async {
    await pump(tester, signedIn: true);
    await tester.tap(find.text('Open profile'));
    await tester.pumpAndSettle();
    expect(find.text('page artist'), findsOneWidget);
  });

  testWidgets('updates, logs and the welcome tour are reachable', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Never checked.'), findsOneWidget);
    await reveal(tester, find.text('Check for updates'));
    await tester.tap(find.text('Check for updates'));
    await tester.pumpAndSettle();
    expect(updates.checks, 1);
    expect(find.textContaining('Checked today at'), findsOneWidget);

    final logs = find.byWidgetPredicate(
      (w) => w is WaveButton && w.label == 'Open logs',
    );
    await reveal(tester, logs);
    await tester.tap(logs);
    await tester.pumpAndSettle();
    expect(find.text('page logs'), findsOneWidget);
  });

  testWidgets('fits the smallest window', (tester) async {
    for (final width in [704.0, 584.0]) {
      await pump(tester, size: Size(width, 588), signedIn: true);
      expect(tester.takeException(), isNull, reason: '$width');
    }
  });

  test('says when it last checked for updates', () {
    final now = DateTime(2026, 12, 23, 15);
    String at(DateTime? time) =>
        updateCaption(UpdateState(lastCheck: time), now);
    expect(at(null), 'Never checked.');
    expect(at(DateTime(2026, 12, 23, 14, 5)), 'Checked today at 14:05.');
    expect(at(DateTime(2026, 12, 22, 23, 59)), 'Checked yesterday at 23:59.');
    expect(at(DateTime(2026, 12, 1, 9)), 'Checked on 2026-12-01 at 09:00.');
    expect(
      updateCaption(const UpdateState(available: '0.6.0'), now),
      'Waveform 0.6.0 is available.',
    );
    expect(updateCaption(const UpdateState(checking: true), now), 'Checking…');
  });

  group('Last.fm', () {
    testWidgets('explains a build without a key', (tester) async {
      await pump(tester, home: const LastfmSetting(configured: false));
      expect(find.textContaining('LASTFM_API_KEY'), findsOneWidget);
      expect(find.byType(WaveButton), findsNothing);
    });

    testWidgets('shows the account and disconnects', (tester) async {
      final container = await pump(
        tester,
        home: const LastfmSetting(configured: true),
      );
      container
          .read(lastfmSessionProvider.notifier)
          .set(const LastfmSession(key: 'k', name: 'katya'));
      await tester.pump();
      expect(find.text('Connected as katya.'), findsOneWidget);
      await tester.tap(find.text('Disconnect'));
      await tester.pumpAndSettle();
      expect(container.read(lastfmSessionProvider), isNull);
    });

    testWidgets('reports a failed connection', (tester) async {
      await pump(tester, home: const LastfmSetting(configured: true));
      await tester.tap(find.text('Connect'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text("Couldn't connect to Last.fm"), findsOneWidget);
      expect(find.text('Connect'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });
}
