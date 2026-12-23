import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/mappers.dart';

void main() {
  const units = {
    'minute': Duration(minutes: 1),
    'hour': Duration(hours: 1),
    'day': Duration(days: 1),
    'week': Duration(days: 7),
    'month': Duration(days: 30),
    'year': Duration(days: 365),
  };

  for (final MapEntry(key: unit, value: length) in units.entries) {
    test('one $unit is singular, two are not', () {
      String ago(int count) => relativeTime(
        DateTime.now()
            .subtract(length * count + const Duration(seconds: 5))
            .toIso8601String(),
      );
      expect(ago(1), '1 $unit ago');
      expect(ago(2), '2 ${unit}s ago');
    });
  }
}
