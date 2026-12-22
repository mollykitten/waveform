import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/dto/json.dart';
import 'package:waveform_app/core/api/listening_heatmap.dart';

void main() {
  // Даты строятся локальным конструктором: тест не зависит от пояса машины.
  final monday = DateTime(2026, 12, 14);
  final sunday = DateTime(2026, 12, 20);

  test('fixtures are a monday and a sunday', () {
    expect(monday.weekday, DateTime.monday);
    expect(sunday.weekday, DateTime.sunday);
  });

  test('day boundaries land in the first and last hour of each day', () {
    final map = ListeningHeatmap.fromTimes([
      DateTime(2026, 12, 14),
      DateTime(2026, 12, 14, 23, 59, 59, 999),
      DateTime(2026, 12, 15),
      DateTime(2026, 12, 20, 23, 59),
      DateTime(2026, 12, 21),
    ]);

    expect(map.countAt(DateTime.monday, 0), 2);
    expect(map.countAt(DateTime.monday, 23), 1);
    expect(map.countAt(DateTime.tuesday, 0), 1);
    expect(map.countAt(DateTime.sunday, 23), 1);
    expect(map.total, 5);
    expect(map.maxCount, 2);
    expect(map.dayTotal(DateTime.monday), 3);
  });

  test('utc instants are bucketed by local wall clock', () {
    final local = DateTime(2026, 12, 16, 21, 30);
    final map = ListeningHeatmap.fromTimes([local.toUtc()]);

    expect(map.countAt(DateTime.wednesday, 21), 1);
  });

  test('plays without a timestamp stay off the map', () {
    final map = ListeningHeatmap.fromTimes([null, monday, null]);

    expect(map.total, 1);
    expect(map.countAt(DateTime.monday, 0), 1);
  });

  test('busiest is the hottest cell, the earliest one on a tie', () {
    final map = ListeningHeatmap.fromTimes([sunday, monday, sunday, monday]);

    expect(map.busiest, (weekday: DateTime.monday, hour: 0, count: 2));
  });

  test('empty map has no busiest cell', () {
    const map = ListeningHeatmap.empty();

    expect(map.total, 0);
    expect(map.maxCount, 0);
    expect(map.busiest, isNull);
  });

  test('asEpochMs rejects missing and malformed values', () {
    final at = DateTime(2026, 12, 14, 10);

    expect(asEpochMs(at.millisecondsSinceEpoch), at);
    expect(asEpochMs('${at.millisecondsSinceEpoch}'), at);
    for (final bad in [null, 0, -5, '', 'yesterday', true, 9e18]) {
      expect(asEpochMs(bad), isNull, reason: '$bad');
    }
  });
}
