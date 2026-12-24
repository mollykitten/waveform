import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:window_manager/window_manager.dart';

import '../../core/api/feeds.dart';
import '../../core/api/me_likes.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../features/player/widgets/sidebar_player.dart';
import '../../shared/format.dart';
import '../../shared/models/collection.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/cover_art.dart';
import '../../shared/widgets/cover_tone.dart';
import '../../shared/widgets/wave_logo.dart';
import '../theme/wave_colors.dart';
import '../theme/wave_icons.dart';
import '../theme/wave_type.dart';
import 'shell_layout.dart';

/// Navigation, the library and the player, in the colours of the cover.
class Sidebar extends StatelessWidget {
  const Sidebar({super.key, required this.uri});

  /// Where the window is, with its query.
  final Uri uri;

  /// Tab places of the navigation and of the player: the player comes after
  /// the page although it sits in this column.
  static const navigationOrder = NumericFocusOrder(1);
  static const playerOrder = NumericFocusOrder(4);

  @override
  Widget build(BuildContext context) {
    // The mark keeps its orange on any cover.
    final accent = context.colors.accent;
    return SizedBox(
      width: ShellLayout.sidebarWidth,
      child: CoverTone(
        child: Builder(
          builder: (context) => ColoredBox(
            color: context.colors.bg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TitleZone(logoColor: accent),
                Expanded(
                  child: FocusTraversalOrder(
                    order: navigationOrder,
                    child: FocusTraversalGroup(child: _Navigation(uri: uri)),
                  ),
                ),
                FocusTraversalOrder(
                  order: playerOrder,
                  child: FocusTraversalGroup(
                    child: SidebarPlayer(
                      showCover: uri.path != '/recommendations',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The strip the window is dragged by. macOS puts its own buttons over it.
class _TitleZone extends StatelessWidget {
  const _TitleZone({required this.logoColor});

  final Color logoColor;

  @override
  Widget build(BuildContext context) {
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    return SizedBox(
      height: ShellLayout.barHeight,
      child: DragToMoveArea(
        child: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(
              left: mac ? ShellLayout.macButtonsWidth : 20,
            ),
            child: WaveLogo(color: logoColor),
          ),
        ),
      ),
    );
  }
}

class _Navigation extends ConsumerWidget {
  const _Navigation({required this.uri});

  final Uri uri;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    final me = signedIn ? ref.watch(railProvider).asData?.value.me : null;
    // The profile also counts likes that can no longer be read. Once the list
    // was read to the end, its length is what the likes page says too.
    final likesRead = signedIn
        ? ref.watch(
            meLikesPagedProvider.select(
              (likes) => likes.hasMore || likes.error != null
                  ? null
                  : likes.tracks.length,
            ),
          )
        : null;
    final tall =
        MediaQuery.sizeOf(context).height >= ShellLayout.playlistsBreakpoint;
    final playlists = signedIn && tall
        ? ref.watch(libraryProvider).asData?.value.playlists ??
              const <Collection>[]
        : const <Collection>[];
    final tab = uri.path == '/library'
        ? uri.queryParameters['tab'] ?? 'likes'
        : null;

    Widget library(String id, String label, IconData icon, [int? count]) =>
        _NavItem(
          label: label,
          icon: icon,
          count: count,
          selected: tab == id,
          onTap: () => context.go('/library?tab=$id'),
        );
    Widget page(String path, String label, IconData icon) => _NavItem(
      label: label,
      icon: icon,
      selected: uri.path == path,
      onTap: () => context.go(path),
    );

    return ListView(
      primary: false,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      children: [
        page('/', 'Home', WaveIcons.home),
        page('/feed', 'Feed', WaveIcons.feed),
        page('/recommendations', 'My wave', WaveIcons.wave),
        page('/stats', 'Stats', WaveIcons.stats),
        const _Heading('Library'),
        library('likes', 'Likes', WaveIcons.heart, likesRead ?? me?.likesCount),
        library(
          'playlists',
          'Playlists',
          WaveIcons.playlist,
          me?.playlistCount,
        ),
        library('albums', 'Albums', WaveIcons.album),
        library('following', 'Following', WaveIcons.user, me?.followingsCount),
        library('history', 'History', WaveIcons.history),
        if (playlists.isNotEmpty) const _Heading('Playlists'),
        for (final playlist in playlists)
          _PlaylistItem(
            playlist: playlist,
            selected:
                uri.pathSegments.length == 2 &&
                uri.pathSegments.first == 'playlist' &&
                uri.pathSegments.last == playlist.id,
          ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    height: 28,
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.symmetric(horizontal: 10),
    alignment: Alignment.centerLeft,
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: context.type.bodyStrong.copyWith(
          fontSize: 13,
          color: context.colors.textMid,
        ),
      ),
    ),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  /// Left out when unknown or zero.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final count = this.count ?? 0;
    return HoverRow(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      selected: selected,
      onTap: onTap,
      semanticLabel: count > 0 ? '$label, $count' : label,
      child: Row(
        children: [
          Icon(icon, size: 18, color: context.colors.textHi),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: selected ? context.type.bodyStrong : context.type.body,
            ),
          ),
          if (count > 0) Text(Fmt.count(count), style: context.type.numbers),
        ],
      ),
    );
  }
}

class _PlaylistItem extends StatelessWidget {
  const _PlaylistItem({required this.playlist, required this.selected});

  final Collection playlist;
  final bool selected;

  @override
  Widget build(BuildContext context) => HoverRow(
    height: 32,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    selected: selected,
    semanticLabel: playlist.title,
    onTap: () => context.go('/playlist/${playlist.id}'),
    child: Row(
      spacing: 11,
      children: [
        CoverArt(
          seed: playlist.coverSeed,
          imageUrl: playlist.coverUrl,
          size: 24,
        ),
        Expanded(
          child: Text(
            playlist.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.body,
          ),
        ),
      ],
    ),
  );
}
