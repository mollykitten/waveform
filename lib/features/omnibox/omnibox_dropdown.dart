import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/feeds.dart';
import '../../core/api/providers.dart';
import '../../core/api/soundcloud_api.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../core/cache/image_cache.dart';
import '../../shared/ui/ink.dart' show kFloatingShadow;
import '../../shared/ui/ui.dart';
import '../../shared/widgets/cover_art.dart';
import '../player/player_controller.dart';
import 'omnibox_providers.dart';
import 'recent_queries.dart';

/// The ⌘K palette; the shell puts it over a dimmed window and closes it on a
/// click outside. It opens and closes without animation: people call it all
/// day long. The query outlives it.
class OmniboxDropdown extends ConsumerStatefulWidget {
  const OmniboxDropdown({super.key});

  @override
  ConsumerState<OmniboxDropdown> createState() => _OmniboxDropdownState();
}

class _OmniboxDropdownState extends ConsumerState<OmniboxDropdown> {
  final _focus = FocusNode(debugLabel: 'omnibox-text');
  final _selectedRow = GlobalKey();
  Timer? _debounce;

  /// Index into [_items], moved by ↑/↓ and the pointer.
  int _selected = 0;

  /// What the last build shows, section after section.
  List<_Item> _items = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final field = ref.read(omniboxControllerProvider);
      field.selection = TextSelection(
        baseOffset: 0,
        extentOffset: field.text.length,
      );
      _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    setState(() => _selected = 0);
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 250), // not motion
      () => ref.read(omniboxQueryProvider.notifier).set(text.trim()),
    );
  }

  void _close() => ref.read(omniboxOpenProvider.notifier).close();

  void _navigate(String location) {
    _close();
    context.go(location);
  }

  void _search(String query) {
    ref.read(recentQueriesProvider.notifier).add(query);
    _navigate('/search?q=${Uri.encodeQueryComponent(query)}');
  }

  Future<void> _openLink(String url) async {
    final route = await ref.read(soundcloudApiProvider).resolveUrl(url);
    if (!mounted) return;
    route == null ? _search(url) : _navigate(route);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        _close();
      case LogicalKeyboardKey.arrowDown:
        _move(1);
      case LogicalKeyboardKey.arrowUp:
        _move(-1);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        _activate();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _move(int step) {
    if (_items.isEmpty) return;
    setState(() => _selected = (_selected + step).clamp(0, _items.length - 1));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _selectedRow.currentContext;
      if (row == null || !row.mounted) return;
      for (final policy in [
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ]) {
        Scrollable.ensureVisible(row, alignmentPolicy: policy);
      }
    });
  }

  /// Opens the chosen row. Right after typing the rows still answer the
  /// previous query, so they are worked out again for the text in the field.
  void _activate() {
    var items = _items;
    final text = ref.read(omniboxControllerProvider).text.trim();
    if (text != ref.read(omniboxQueryProvider)) {
      _debounce?.cancel();
      ref.read(omniboxQueryProvider.notifier).set(text);
      items = [for (final s in _sectionsFor(text, null)) ...s.items];
    }
    if (items.isEmpty) return;
    items[_selected.clamp(0, items.length - 1)].onSelect();
  }

  List<_Section> _sectionsFor(String query, SearchResults? results) {
    if (query.isEmpty) {
      return [
        _Section('Recent', [
          for (final recent in ref.read(recentQueriesProvider))
            _Item(
              icon: WaveIcons.history,
              title: recent,
              onSelect: () {
                ref.read(omniboxControllerProvider).text = recent;
                ref.read(omniboxQueryProvider.notifier).set(recent);
                _navigate('/search?q=${Uri.encodeQueryComponent(recent)}');
              },
            ),
        ]),
      ];
    }
    return [
      if (_looksLikeScUrl(query))
        _Section('Link', [
          _Item(
            icon: WaveIcons.link,
            title: 'Open this SoundCloud link',
            onSelect: () => _openLink(query),
          ),
        ]),
      _Section('Go to and do', _actionsFor(query)),
      if (results != null) ...[
        _Section('Tracks', [
          for (final track in results.tracks.take(3))
            _Item(
              cover: CoverArt(
                seed: track.id,
                imageUrl: track.coverUrl,
                size: 34,
              ),
              title: track.title,
              subtitle: track.artist,
              onSelect: () => _navigate('/track/${track.id}'),
            ),
        ]),
        _Section('People and playlists', [
          for (final playlist in results.playlists.take(2))
            _Item(
              cover: CoverArt(
                seed: playlist.id,
                imageUrl: playlist.coverUrl,
                size: 34,
              ),
              title: playlist.title,
              subtitle: playlist.subtitle,
              onSelect: () => _navigate('/playlist/${playlist.id}'),
            ),
          for (final artist in results.artists.take(2))
            _Item(
              cover: CoverArt(
                seed: artist.handle,
                imageUrl: artist.avatarUrl,
                size: 34,
                circular: true,
              ),
              title: artist.name,
              subtitle: '@${artist.handle}',
              onSelect: () =>
                  _navigate('/artist/${Uri.encodeComponent(artist.handle)}'),
            ),
        ]),
      ],
      _Section('', [
        _Item(
          icon: WaveIcons.search,
          title: 'Search SoundCloud for “$query”',
          onSelect: () => _search(query),
        ),
      ]),
    ];
  }

  /// A public soundcloud.com link with something after the domain.
  bool _looksLikeScUrl(String query) {
    final parts = query.toLowerCase().split('soundcloud.com/');
    return parts.length > 1 && parts.last.isNotEmpty;
  }

  /// Commands whose name or synonym contains [query].
  List<_Item> _actionsFor(String query) {
    final needle = query.toLowerCase();
    final mod = Platform.isMacOS ? '⌘' : 'Ctrl';
    final shift = Platform.isMacOS ? '⇧' : 'Shift';
    _Item? action(
      List<String> names,
      IconData icon,
      String title,
      VoidCallback run, {
      List<String> keys = const [],
    }) => names.any((name) => name.contains(needle))
        ? _Item(
            icon: icon,
            title: title,
            keys: keys,
            onSelect: () {
              run();
              _close();
            },
          )
        : null;
    return [
      ?action(
        const ['settings', 'set', 'prefs', 'options', 'config'],
        WaveIcons.settings,
        'Open settings',
        () => context.push('/settings'),
        keys: [mod, ','],
      ),
      ?action(
        const ['logs', 'log', 'talker', 'debug'],
        WaveIcons.logs,
        'Open logs',
        () => context.push('/logs'),
        keys: [mod, shift, 'L'],
      ),
      ?action(
        const ['likes', 'like', 'favorites', 'heart'],
        WaveIcons.heart,
        'Go to likes',
        () => context.go('/library?tab=likes'),
        keys: [mod, 'L'],
      ),
      ?action(
        const ['stats', 'statistics', 'history'],
        WaveIcons.stats,
        'View listening stats',
        () => context.go('/stats'),
      ),
      ?action(
        const ['shuffle'],
        WaveIcons.shuffle,
        'Turn shuffle on or off',
        () => ref.read(playerControllerProvider.notifier).toggleShuffle(),
      ),
      ?action(
        const ['sign out', 'signout', 'logout', 'log out'],
        WaveIcons.logout,
        'Sign out of SoundCloud',
        () => ref.read(authControllerProvider.notifier).signOut(),
      ),
      ?action(
        const ['cache', 'clear cache', 'reset cache', 'covers'],
        WaveIcons.refresh,
        'Clear downloaded covers',
        // Not a tear-off: that would open the cache just to draw the list.
        () => waveformImageCache.emptyCache(),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final field = ref.watch(omniboxControllerProvider);
    final query = ref.watch(omniboxQueryProvider);
    ref.watch(recentQueriesProvider);
    final track = ref.watch(playerControllerProvider.select((s) => s.track));
    final results = query.isEmpty
        ? null
        : ref.watch(searchProvider(query)).asData?.value;
    final sections = [
      for (final section in _sectionsFor(query, results))
        if (section.items.isNotEmpty) section,
    ];
    _items = [for (final section in sections) ...section.items];
    if (_selected >= _items.length) _selected = 0;

    return FocusScope(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        label: 'Command palette',
        child: Container(
          decoration: BoxDecoration(
            color: colors.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: colors.line),
            boxShadow: kFloatingShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: WaveField(
                        controller: field,
                        focusNode: _focus,
                        icon: WaveIcons.search,
                        hint: track == null
                            ? 'Search, paste a link or type a command'
                            : 'Playing: ${track.artist} — ${track.title}',
                        onChanged: _onChanged,
                        onSubmitted: (_) => _activate(),
                      ),
                    ),
                    WavePressable(
                      onTap: _close,
                      label: 'Close',
                      radius: 4,
                      builder: (_, _) => const WaveKey(label: 'Esc'),
                    ),
                  ],
                ),
              ),
              ColoredBox(color: colors.line, child: const SizedBox(height: 1)),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 460),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
                    child: _items.isEmpty ? const _Hint() : _rows(sections),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rows(List<_Section> sections) {
    var index = 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in sections) ...[
          if (section.title.isNotEmpty) _SectionTitle(section.title),
          for (final item in section.items) _row(item, index++),
        ],
      ],
    );
  }

  Widget _row(_Item item, int index) {
    final selected = index == _selected;
    return MouseRegion(
      key: selected ? _selectedRow : null,
      // Not onEnter: rows that appear under a resting pointer must not take
      // the choice from the keyboard.
      onHover: (_) {
        if (_selected != index) setState(() => _selected = index);
      },
      child: _Row(item: item, selected: selected),
    );
  }
}

/// One result: a cover or an icon, a title, and the keys that do the same.
class _Item {
  const _Item({
    this.icon,
    this.cover,
    required this.title,
    this.subtitle,
    this.keys = const [],
    required this.onSelect,
  });

  final IconData? icon;
  final Widget? cover;
  final String title;
  final String? subtitle;
  final List<String> keys;
  final VoidCallback onSelect;
}

class _Section {
  const _Section(this.title, this.items);

  final String title;
  final List<_Item> items;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
    child: Semantics(
      header: true,
      child: Text(title, style: context.type.small),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.item, required this.selected});

  final _Item item;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final subtitle = item.subtitle ?? '';
    return WavePressable(
      onTap: item.onSelect,
      label: subtitle.isEmpty ? item.title : '${item.title}, $subtitle',
      selected: selected,
      scale: 1,
      // The field keeps the focus; arrows choose the row.
      skipTraversal: true,
      builder: (context, _) => Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? colors.surface2 : null,
          borderRadius: BorderRadius.circular(WaveShape.radiusControl),
        ),
        child: Row(
          spacing: 12,
          children: [
            SizedBox.square(
              dimension: 34,
              child:
                  item.cover ??
                  Icon(item.icon, size: 20, color: colors.textMid),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: item.title,
                  style: type.bodyStrong,
                  children: [
                    if (subtitle.isNotEmpty)
                      TextSpan(
                        text: '  $subtitle',
                        style: type.body.copyWith(color: colors.textMid),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (selected)
              const WaveKey(label: '↵')
            else if (item.keys.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [for (final key in item.keys) WaveKey(label: key)],
              ),
          ],
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
    child: Text(
      'Start typing to search SoundCloud, or type "settings", "logs" or '
      '"stats".',
      style: context.type.small,
    ),
  );
}
