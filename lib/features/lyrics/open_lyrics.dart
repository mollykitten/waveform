import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell/nav_history.dart';
import '../../shared/widgets/top_bar.dart';

const lyricsPath = '/lyrics';

/// Opens the lyrics of the playing track, or leaves them for the page before.
void toggleLyrics(BuildContext context, WidgetRef ref, String location) {
  if (location != lyricsPath) {
    context.push(lyricsPath);
  } else if (context.canPop() ||
      ref.read(navHistoryProvider).previous != null) {
    goBack(context, ref);
  } else {
    context.go('/');
  }
}
