import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The locations visited in this window and where in them we are.
class NavHistoryState {
  const NavHistoryState({this.entries = const [], this.index = -1});

  final List<String> entries;
  final int index;

  String? get previous => index > 0 ? entries[index - 1] : null;
  String? get next => index + 1 < entries.length ? entries[index + 1] : null;
}

/// Browser-like history for the arrows of the top bar. The router itself
/// forgets the page it leaves with `go`, so the shell reports every location.
class NavHistory extends Notifier<NavHistoryState> {
  static const _limit = 100;

  int _step = 0;

  @override
  NavHistoryState build() => const NavHistoryState();

  /// The next [visited] is a step of this size, not a new place.
  void stepping(int step) => _step = step;

  /// [popped] tells that a page was closed rather than another one opened.
  void visited(String location, {bool popped = false}) {
    final step = _step != 0 ? _step : (popped ? -1 : 0);
    _step = 0;
    final NavHistoryState(:entries, :index) = state;
    if (index >= 0 && entries[index] == location) return;
    final target = index + step;
    if (step != 0 &&
        target >= 0 &&
        target < entries.length &&
        entries[target] == location) {
      state = NavHistoryState(entries: entries, index: target);
      return;
    }
    final kept = [...entries.take(index + 1), location];
    final extra = kept.length > _limit ? kept.length - _limit : 0;
    state = NavHistoryState(
      entries: kept.sublist(extra),
      index: kept.length - extra - 1,
    );
  }
}

final navHistoryProvider = NotifierProvider<NavHistory, NavHistoryState>(
  NavHistory.new,
);
