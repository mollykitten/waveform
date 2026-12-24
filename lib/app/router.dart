import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/artist/artist_screen.dart';
import '../features/debug/logs_screen.dart';
import '../features/feed/feed_screen.dart';
import '../features/home/home_screen.dart';
import '../features/library/library_screen.dart';
import '../features/lyrics/lyrics_screen.dart';
import '../features/lyrics/open_lyrics.dart';
import '../features/onboarding/onboarding_gate.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/playlist/playlist_screen.dart';
import '../features/recommendations/recommendations_screen.dart';
import '../features/search/search_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/stats/stats_screen.dart';
import '../features/track/track_screen.dart';
import '../shared/ui/kit_screen.dart';
import '../shared/ui/ui.dart';
import 'app_shell.dart';
import 'theme/wave_motion.dart';

/// The old screen goes first and the new one comes after it: a screen has no
/// background of its own, so two at once would show through each other.
final _enter = CurveTween(
  curve: const Interval(0.35, 1, curve: WaveMotion.easeOut),
);
final _leave = Tween<double>(
  begin: 1,
  end: 0,
).chain(CurveTween(curve: const Interval(0, 0.35)));

/// A screen in the shell. The key makes every move between two screens a
/// transition; without it a menu item would swap them in place.
CustomTransitionPage<void> _page(
  BuildContext context,
  GoRouterState state,
  Widget child,
) {
  final duration = _transition(MediaQuery.disableAnimationsOf(context));
  return AppTransitionPage(
    key: state.pageKey,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (context, animation, secondary, child) {
      final still = MediaQuery.disableAnimationsOf(context);
      const shown = AlwaysStoppedAnimation(1.0);
      return FadeTransition(
        opacity: still ? shown : secondary.drive(_leave),
        child: FadeTransition(
          opacity: still ? shown : animation.drive(_enter),
          child: child,
        ),
      );
    },
  );
}

/// What a key asked for does not animate.
Duration _transition(bool reduced) =>
    reduced || WaveInput.keyboard ? Duration.zero : WaveMotion.page;

/// Tabs of the library that are gone, and what opens instead.
const _movedTabs = {'overview': 'likes', 'stations': 'playlists'};

String? _redirectMovedTab(BuildContext context, GoRouterState state) {
  final tab = _movedTabs[state.uri.queryParameters['tab']];
  return tab == null ? null : '/library?tab=$tab';
}

/// Keeps route animation timing in sync with accessibility preference changes.
class AppTransitionPage extends CustomTransitionPage<void> {
  const AppTransitionPage({
    required super.child,
    required super.transitionsBuilder,
    required super.transitionDuration,
    required super.reverseTransitionDuration,
    super.key,
  });

  @override
  Route<void> createRoute(BuildContext context) => _AppTransitionRoute(this);
}

class _AppTransitionRoute extends PageRouteBuilder<void> {
  _AppTransitionRoute(AppTransitionPage page)
    : super(
        settings: page,
        transitionDuration: page.transitionDuration,
        reverseTransitionDuration: page.reverseTransitionDuration,
        pageBuilder: (_, _, _) => page.child,
      );

  AppTransitionPage get _page => settings as AppTransitionPage;

  /// The way back is asked for later than the page was opened.
  @override
  bool didPop(void result) {
    if (WaveInput.keyboard) controller?.reverseDuration = Duration.zero;
    return super.didPop(result);
  }

  @override
  void changedInternalState() {
    controller?.duration = _page.transitionDuration;
    controller?.reverseDuration = _page.reverseTransitionDuration;
    super.changedInternalState();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Semantics(
    scopesRoute: true,
    explicitChildNodes: true,
    child: _page.child,
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _page.transitionsBuilder(context, animation, secondaryAnimation, child);
}

final appRouter = GoRouter(
  // START позволяет открыть приложение сразу на нужном экране (deep-link / скриншоты).
  initialLocation: const String.fromEnvironment('START', defaultValue: '/'),
  refreshListenable: onboardingGate,
  redirect: onboardingRedirect(onboardingGate),
  routes: [
    ShellRoute(
      builder: (context, state, child) =>
          AppShell(uri: state.uri, child: child),
      routes: [
        GoRoute(
          path: '/',
          pageBuilder: (c, s) => _page(c, s, const HomeScreen()),
        ),
        GoRoute(
          path: '/recommendations',
          pageBuilder: (c, s) => _page(c, s, const RecommendationsScreen()),
        ),
        GoRoute(
          path: lyricsPath,
          pageBuilder: (c, s) => _page(c, s, const LyricsScreen()),
        ),
        GoRoute(
          path: '/feed',
          pageBuilder: (c, s) => _page(c, s, const FeedScreen()),
        ),
        GoRoute(
          path: '/library',
          redirect: _redirectMovedTab,
          pageBuilder: (c, s) => _page(
            c,
            s,
            LibraryScreen(initialTab: s.uri.queryParameters['tab']),
          ),
        ),
        GoRoute(
          path: '/track/:id',
          pageBuilder: (c, s) =>
              _page(c, s, TrackScreen(trackId: s.pathParameters['id']!)),
        ),
        GoRoute(
          path: '/artist/:handle',
          pageBuilder: (c, s) => _page(
            c,
            s,
            ArtistScreen(
              handle: Uri.decodeComponent(s.pathParameters['handle']!),
            ),
          ),
        ),
        GoRoute(
          path: '/search',
          pageBuilder: (c, s) => _page(
            c,
            s,
            SearchScreen(query: s.uri.queryParameters['q'] ?? ''),
          ),
        ),
        GoRoute(
          path: '/playlist/:id',
          pageBuilder: (c, s) =>
              _page(c, s, PlaylistScreen(id: s.pathParameters['id']!)),
        ),
        GoRoute(
          path: '/settings',
          pageBuilder: (c, s) => _page(c, s, const SettingsScreen()),
        ),
        GoRoute(
          path: '/stats',
          pageBuilder: (c, s) => _page(c, s, const StatsScreen()),
        ),
      ],
    ),
    // Онбординг первого запуска — вне shell, на весь экран.
    GoRoute(
      path: '/welcome',
      pageBuilder: (c, s) => _page(c, s, const OnboardingScreen()),
    ),
    // Экран логов — вне shell (на весь экран, без TopBar/плеера).
    GoRoute(path: '/logs', builder: (c, s) => const LogsScreen()),
    if (kDebugMode) GoRoute(path: '/kit', builder: (c, s) => const KitScreen()),
  ],
);
