import 'package:waveform_app/core/storage/prefs_store.dart';

/// Preferences kept in memory: real file IO never completes in fake async.
class MemoryPrefs extends PrefsStore {
  final values = <String, Object>{};

  @override
  Future<bool?> readBool(String key) async => values[key] as bool?;

  @override
  Future<void> writeBool(String key, bool value) async => values[key] = value;

  @override
  Future<String?> readString(String key) async => values[key] as String?;

  @override
  Future<void> writeString(String key, String value) async =>
      values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);
}
