import 'dart:async';
import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/prefs_store.dart';
import 'theme_mode_provider.dart';

const coverColorPrefsKey = 'coverColor';
const reduceMotionPrefsKey = 'reduceMotion';

/// Stored values, read by `main` before the first frame.
final initialCoverColorProvider = Provider<bool>((ref) => true);
final initialReduceMotionProvider = Provider<bool>((ref) => false);

Future<bool> readCoverColor(PrefsStore store) =>
    _read(store, coverColorPrefsKey, orElse: true);

Future<bool> readReduceMotion(PrefsStore store) =>
    _read(store, reduceMotionPrefsKey, orElse: false);

Future<bool> _read(PrefsStore store, String key, {required bool orElse}) async {
  try {
    return await store.readBool(key) ?? orElse;
  } catch (_) {
    return orElse;
  }
}

/// An on/off appearance setting kept in `prefs.json`.
class PrefSwitch extends Notifier<bool> {
  PrefSwitch(this._key, this._initial);

  final String _key;
  final Provider<bool> _initial;

  @override
  bool build() => ref.watch(_initial);

  void set(bool value) {
    if (state == value) return;
    state = value;
    unawaited(_persist(value));
  }

  Future<void> _persist(bool value) async {
    try {
      await ref.read(themePrefsStoreProvider).writeBool(_key, value);
    } catch (error, stack) {
      log('$_key not saved', error: error, stackTrace: stack);
    }
  }
}

/// "Color from the cover"; on by default.
final coverColorProvider = NotifierProvider<PrefSwitch, bool>(
  () => PrefSwitch(coverColorPrefsKey, initialCoverColorProvider),
);

/// "Reduce motion"; off by default. It only adds to the system setting, see
/// `ReducedMotionScope`.
final reduceMotionProvider = NotifierProvider<PrefSwitch, bool>(
  () => PrefSwitch(reduceMotionPrefsKey, initialReduceMotionProvider),
);
