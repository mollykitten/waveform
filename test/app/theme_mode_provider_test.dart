import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/theme_mode_provider.dart';
import 'package:waveform_app/core/storage/prefs_store.dart';

void main() {
  late Directory dir;
  late PrefsStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('theme_mode');
    store = PrefsStore(directory: () async => dir);
  });

  tearDown(() => dir.delete(recursive: true));

  ProviderContainer container([ThemeMode? initial]) {
    final c = ProviderContainer(
      overrides: [
        themePrefsStoreProvider.overrideWithValue(store),
        if (initial != null)
          initialThemeModeProvider.overrideWithValue(initial),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('follows the system until a theme is chosen', () async {
    expect(await readThemeMode(store), ThemeMode.system);
    expect(container().read(themeModeProvider), ThemeMode.system);
  });

  test('a chosen theme survives a restart', () async {
    container().read(themeModeProvider.notifier).set(ThemeMode.light);

    expect(await readThemeMode(store), ThemeMode.light);
  });

  test('an unknown stored value falls back to system', () async {
    await store.writeString(themeModePrefsKey, 'sepia');

    expect(await readThemeMode(store), ThemeMode.system);
  });

  test('a broken store falls back to system', () async {
    final broken = PrefsStore(directory: () async => throw StateError('no'));

    expect(await readThemeMode(broken), ThemeMode.system);
  });

  testWidgets('the restored theme is there on the first frame', (tester) async {
    final c = container(ThemeMode.light);
    final frames = <ThemeMode>[];

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: Consumer(
          builder: (_, ref, _) {
            frames.add(ref.watch(themeModeProvider));
            return const SizedBox();
          },
        ),
      ),
    );

    expect(frames, [ThemeMode.light]);
  });
}
