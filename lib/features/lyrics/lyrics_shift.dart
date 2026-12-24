import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/log/talker.dart';
import '../../core/storage/prefs_store.dart';

final lyricsShiftStoreProvider = Provider<PrefsStore>(
  (ref) => const PrefsStore(),
);

/// How much later than written the words of a track come, by its id. Set by
/// hand for lyrics timed for another recording, and remembered.
final lyricsShiftProvider =
    NotifierProvider.family<LyricsShift, Duration, String>(LyricsShift.new);

class LyricsShift extends Notifier<Duration> {
  LyricsShift(this.trackId);

  final String trackId;

  static const step = Duration(milliseconds: 500); // not motion
  static const limit = Duration(seconds: 15); // not motion

  String get _key => 'lyricsShift.$trackId';
  bool _touched = false;

  @override
  Duration build() {
    unawaited(_restore());
    return Duration.zero;
  }

  void later() => _set(state + step);
  void earlier() => _set(state - step);
  void reset() => _set(Duration.zero);

  void _set(Duration shift) {
    if (shift.abs() > limit) return;
    _touched = true;
    state = shift;
    unawaited(_save(shift));
  }

  Future<void> _restore() async {
    try {
      final saved = await ref.read(lyricsShiftStoreProvider).readString(_key);
      final ms = int.tryParse(saved ?? '');
      if (ms == null || _touched || !ref.mounted) return;
      state = Duration(milliseconds: ms);
    } catch (error, stack) {
      _warn(error, stack);
    }
  }

  Future<void> _save(Duration shift) async {
    final store = ref.read(lyricsShiftStoreProvider);
    try {
      await (shift == Duration.zero
          ? store.remove(_key)
          : store.writeString(_key, '${shift.inMilliseconds}'));
    } catch (error, stack) {
      _warn(error, stack);
    }
  }

  void _warn(Object error, StackTrace stack) {
    if (!ref.mounted) return;
    ref.read(talkerProvider).warning('lyrics shift not stored', error, stack);
  }
}
