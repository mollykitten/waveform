import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:talker_flutter/talker_flutter.dart';

import '../log/talker.dart';
import 'listening_heatmap.dart';
import 'providers.dart';
import 'soundcloud_api.dart';

/// Размер страницы и сколько полных страниц play-history входит в выборку.
const statsPageSize = 50;
const statsMaxPages = 8;

/// Агрегаты по выборке личной истории прослушиваний (`/me/play-history`).
///
/// Это не вся история и не время прослушивания: [totalTrackLength] — сумма
/// полных длительностей сыгранных треков (api не отдаёт, сколько реально
/// прослушано), а выборка ограничена [statsPageSize] × [statsMaxPages] записей.
class ListeningStats {
  const ListeningStats({
    required this.totalPlays,
    required this.uniqueTracks,
    required this.uniqueArtists,
    required this.totalTrackLength,
    required this.topArtists,
    required this.topGenres,
    this.partial = false,
    this.capped = false,
    this.heatmap = const ListeningHeatmap.empty(),
  });

  /// Размер выборки (число записей истории, попавших в агрегат).
  final int totalPlays;
  final int uniqueTracks;
  final int uniqueArtists;
  final Duration totalTrackLength;
  final List<({String name, int count})> topArtists;
  final List<({String genre, int count})> topGenres;

  /// Прослушивания по дням недели и часам; только записи со временем.
  final ListeningHeatmap heatmap;

  /// Одна из следующих страниц не загрузилась: данные неполные.
  final bool partial;

  /// Выборка достигла лимита, а записи старше ещё есть.
  final bool capped;

  /// Максимум записей в выборке.
  static const sampleLimit = statsPageSize * statsMaxPages;

  /// История действительно пуста (сбой первой страницы сюда не попадает —
  /// провайдер падает с ошибкой).
  bool get isEmpty => totalPlays == 0;
}

/// Постранично тянем play-history (до [ListeningStats.sampleLimit] записей),
/// группируем и считаем. Безопасно для анона: `historyPageWithTime` сам возвращает []
/// если нет авторизации.
final statsProvider = FutureProvider<ListeningStats>(
  (ref) => loadListeningStats(
    // Watched: another account, or a new sign-in, means other numbers.
    ref.watch(soundcloudApiProvider),
    ref.read(talkerProvider),
  ),
);

/// Сбой первой страницы пробрасывается (экран покажет ошибку с retry), сбой
/// следующих — отдаёт уже собранное с `partial: true`.
///
/// Страницы идут по `next_href`, и короткая страница — ещё не конец. Повтор
/// уже прочитанной записи (тот же трек в то же время) не считается дважды.
Future<ListeningStats> loadListeningStats(SoundcloudApi api, Talker log) async {
  const limit = ListeningStats.sampleLimit;
  final all = <TimedPlay>[];
  final known = <(String, DateTime)>{};
  final asked = <String?>{};
  String? next;
  var partial = false;
  // Pages come short, so the sample may take more of them than it would full.
  for (var i = 0; i < statsMaxPages * 2 && asked.add(next); i++) {
    try {
      final page = await api.historyPageWithTime(
        limit: statsPageSize,
        nextHref: next,
      );
      next = page.nextHref;
      for (final play in page.plays) {
        final at = play.playedAt;
        if (at == null || known.add((play.track.id, at))) all.add(play);
      }
    } catch (e, st) {
      log.warning('stats: page $i failed', e, st);
      if (i == 0) rethrow;
      partial = true;
      break;
    }
    if (next == null || all.length >= limit) break;
  }
  return _aggregate(
    all.take(limit).toList(),
    partial: partial,
    capped: all.length > limit || (all.length == limit && next != null),
  );
}

ListeningStats _aggregate(
  List<TimedPlay> plays, {
  required bool partial,
  required bool capped,
}) {
  final tracks = [for (final play in plays) play.track];
  if (tracks.isEmpty) {
    return const ListeningStats(
      totalPlays: 0,
      uniqueTracks: 0,
      uniqueArtists: 0,
      totalTrackLength: Duration.zero,
      topArtists: [],
      topGenres: [],
    );
  }
  final uniqueIds = <String>{for (final t in tracks) t.id};
  final artistCounts = <String, int>{};
  final genreCounts = <String, int>{};
  var totalMs = 0;
  for (final t in tracks) {
    totalMs += t.durationMs;
    artistCounts.update(t.artist, (v) => v + 1, ifAbsent: () => 1);
    if (t.genre.isNotEmpty) {
      genreCounts.update(t.genre, (v) => v + 1, ifAbsent: () => 1);
    }
  }
  final artistsSorted = artistCounts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final genresSorted = genreCounts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return ListeningStats(
    totalPlays: tracks.length,
    uniqueTracks: uniqueIds.length,
    uniqueArtists: artistCounts.length,
    totalTrackLength: Duration(milliseconds: totalMs),
    partial: partial,
    capped: capped,
    heatmap: ListeningHeatmap.fromTimes(plays.map((p) => p.playedAt)),
    topArtists: [
      for (final e in artistsSorted.take(10)) (name: e.key, count: e.value),
    ],
    topGenres: [
      for (final e in genresSorted.take(8)) (genre: e.key, count: e.value),
    ],
  );
}
