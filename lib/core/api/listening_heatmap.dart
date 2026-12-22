/// Прослушивания по дням недели и часам в локальном часовом поясе.
///
/// Дни — как в [DateTime.weekday]: 1 (понедельник) … 7 (воскресенье).
class ListeningHeatmap {
  const ListeningHeatmap._(this._cells);

  const ListeningHeatmap.empty() : _cells = const [];

  /// Записи без времени (`null`) на карту не попадают.
  factory ListeningHeatmap.fromTimes(Iterable<DateTime?> times) {
    final cells = List<int>.filled(days * hours, 0);
    for (final time in times.nonNulls) {
      final local = time.toLocal();
      cells[_index(local.weekday, local.hour)]++;
    }
    return ListeningHeatmap._(cells);
  }

  static const days = 7;
  static const hours = 24;

  final List<int> _cells;

  static int _index(int weekday, int hour) => (weekday - 1) * hours + hour;

  int countAt(int weekday, int hour) =>
      _cells.isEmpty ? 0 : _cells[_index(weekday, hour)];

  int get total => _cells.fold(0, (sum, count) => sum + count);

  int get maxCount => _cells.fold(0, (max, c) => c > max ? c : max);

  int dayTotal(int weekday) => [
    for (var hour = 0; hour < hours; hour++) countAt(weekday, hour),
  ].fold(0, (sum, count) => sum + count);

  /// Самая горячая ячейка; при равенстве — более ранняя по неделе.
  ({int weekday, int hour, int count})? get busiest {
    final max = maxCount;
    if (max == 0) return null;
    final index = _cells.indexOf(max);
    return (weekday: index ~/ hours + 1, hour: index % hours, count: max);
  }
}
