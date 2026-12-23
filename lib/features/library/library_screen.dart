import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell/page_frame.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../shared/ui/ui.dart';
import 'collections_tab.dart';
import 'history_tab.dart';
import 'library_tab.dart';
import 'likes_tab.dart';
import 'widgets/page_parts.dart';

/// `/library`: likes, playlists, albums, followed artists and the history.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key, this.initialTab});

  /// The tab named in the address, `/library?tab=likes`.
  final String? initialTab;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _scroll = ScrollController();
  late LibraryTab _tab = LibraryTab.of(widget.initialTab);

  @override
  void didUpdateWidget(LibraryScreen old) {
    super.didUpdateWidget(old);
    if (widget.initialTab != old.initialTab) {
      _show(LibraryTab.of(widget.initialTab));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show(LibraryTab tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _select(int index) {
    final tab = LibraryTab.values[index];
    _show(tab);
    // The sidebar and the back button go by the address.
    GoRouter.maybeOf(context)?.go('/library?tab=${tab.name}');
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    if (!signedIn) {
      return const PageFrame(
        child: SignedOut(
          icon: WaveIcons.heart,
          title: 'Sign in to see your likes, playlists and history',
        ),
      );
    }
    final likes = _tab == LibraryTab.likes;
    return PageFrame(
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              WaveShape.pagePad,
              pageTop,
              WaveShape.pagePad,
              pageBottom,
            ),
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: likes
                      ? const LikesHeading()
                      : CollectionsHeading(tab: _tab),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: WaveTabs(
                      tabs: [for (final tab in LibraryTab.values) tab.label],
                      current: _tab.index,
                      onSelect: _select,
                    ),
                  ),
                ),
                if (likes)
                  LikesTab(scroll: _scroll)
                else if (_tab == LibraryTab.history)
                  HistoryTab(scroll: _scroll)
                else
                  CollectionsTab(tab: _tab),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
