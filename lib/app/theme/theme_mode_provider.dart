import 'dart:async';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/log/talker.dart';
import '../../core/storage/prefs_store.dart';

const themeModePrefsKey = 'themeMode';

final themePrefsStoreProvider = Provider<PrefsStore>(
  (ref) => const PrefsStore(),
);

/// The stored choice, read by `main` before the first frame so that the app
/// never flashes the other theme.
final initialThemeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.system);

/// Reads the stored theme; anything unreadable or unknown means `system`.
Future<ThemeMode> readThemeMode(PrefsStore store) async {
  try {
    final name = await store.readString(themeModePrefsKey);
    return ThemeMode.values.asNameMap()[name] ?? ThemeMode.system;
  } catch (_) {
    return ThemeMode.system;
  }
}

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(initialThemeModeProvider);

  void set(ThemeMode mode) {
    if (state == mode) return;
    state = mode;
    unawaited(_persist(mode));
  }

  Future<void> _persist(ThemeMode mode) async {
    try {
      await ref
          .read(themePrefsStoreProvider)
          .writeString(themeModePrefsKey, mode.name);
    } catch (error, stack) {
      ref.read(talkerProvider).warning('theme mode not saved', error, stack);
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
