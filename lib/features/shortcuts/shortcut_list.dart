import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_type.dart';
import '../../shared/ui/ui.dart';

/// What one shortcut does and the keys for it. More than one entry in [keys]
/// means any of them works.
typedef ShortcutRow = ({List<List<String>> keys, String label});

typedef ShortcutGroup = ({String title, String? hint, List<ShortcutRow> rows});

/// Every shortcut, for the settings page and the overlay on `H`. Keep in step
/// with `lib/app/shortcut_bindings.dart`.
List<ShortcutGroup> shortcutGroups({required bool isMac}) {
  final mod = isMac ? '⌘' : 'Ctrl';
  final shift = isMac ? '⇧' : 'Shift';
  ShortcutRow row(String label, List<String> keys, [List<String>? or]) =>
      (label: label, keys: [keys, ?or]);
  return [
    (
      title: 'Playback',
      hint: null,
      rows: [
        row('Play or pause', ['Space']),
        row('Seek 5 seconds', ['←', '→']),
        row('Previous or next track', [shift, '←', '→']),
        row('Volume', [shift, '↑', '↓']),
        row('Mute', ['M']),
        row('Jump to 0–90%', ['0–9']),
      ],
    ),
    (
      title: 'Playing track',
      hint: null,
      rows: [
        row('Like', ['L']),
        row('Repost', ['R']),
        row('Repeat', [shift, 'L']),
        row('Shuffle', [shift, 'S']),
        row('Lyrics', ['T']),
        row('Go to the track page', ['P']),
      ],
    ),
    (
      title: 'On a track page',
      hint: null,
      rows: [
        row('Play this track', ['↵']),
      ],
    ),
    (
      title: 'Search and queue',
      hint: null,
      rows: [
        row('Command palette', [mod, 'K'], ['S']),
        row('Show queue', ['Q']),
        row('Copy the link', [mod, shift, 'C']),
        row('This list', ['H']),
      ],
    ),
    (
      title: 'In the command palette',
      hint: null,
      rows: [
        row('Move between results', ['↑', '↓']),
        row('Open the selected result', ['↵']),
        row('Close', ['Esc']),
      ],
    ),
    (
      title: 'Go to',
      hint: 'Press G, then the second key.',
      rows: [
        row('Likes', ['G', 'L'], [mod, 'L']),
        row('Feed', ['G', 'S']),
        row('Library', ['G', 'C']),
        row('Profile', ['G', 'P']),
        row('History', ['G', 'H']),
        row('Settings', [mod, ',']),
        row('Logs', [mod, shift, 'L']),
      ],
    ),
  ];
}

/// The groups in two columns, or in one when there is no room.
class ShortcutList extends StatelessWidget {
  const ShortcutList({super.key, required this.isMac});

  final bool isMac;

  static const _twoColumns = 560.0;

  @override
  Widget build(BuildContext context) {
    final groups = shortcutGroups(isMac: isMac);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _twoColumns) return _Column(groups);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 44,
          children: [
            Expanded(child: _Column(groups.sublist(0, 3))),
            Expanded(child: _Column(groups.sublist(3))),
          ],
        );
      },
    );
  }
}

class _Column extends StatelessWidget {
  const _Column(this.groups);

  final List<ShortcutGroup> groups;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 18,
    children: [for (final group in groups) _Group(group)],
  );
}

class _Group extends StatelessWidget {
  const _Group(this.group);

  final ShortcutGroup group;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final hint = group.hint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            group.title,
            style: type.bodyStrong.copyWith(color: context.colors.textMid),
          ),
        ),
        if (hint != null) Text(hint, style: type.small),
        const SizedBox(height: 4),
        for (final row in group.rows) _Row(row),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.row);

  final ShortcutRow row;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 34),
      child: Row(
        spacing: 12,
        children: [
          Expanded(child: Text(row.label, style: context.type.body)),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              for (final (i, combo) in row.keys.indexed) ...[
                if (i > 0) Text('or', style: context.type.small),
                for (final key in combo) WaveKey(label: key),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}
