import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell/queue_actions.dart';
import '../../app/shell/rail_section.dart';
import '../../app/shell/shell_layout.dart';
import '../../app/shell/track_line.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../core/recommendations/models.dart';
import '../../core/recommendations/wave_sources.dart';
import '../../shared/models/track.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/track_context_menu.dart';
import '../player/player_controller.dart';
import '../recommendations/wave_controller.dart';
import 'queue_row.dart';
import 'queue_visibility.dart';

/// Everything that plays now and next. Fills the place it is given: the right
/// column or the panel over a narrow window.
class QueuePanel extends ConsumerStatefulWidget {
  const QueuePanel({super.key});

  @override
  ConsumerState<QueuePanel> createState() => _QueuePanelState();
}

class _QueuePanelState extends ConsumerState<QueuePanel> {
  /// Focus of each row, kept so that moving or removing one leaves the
  /// keyboard somewhere sensible.
  final Map<String, FocusNode> _rowFocus = {};
  final FocusNode _emptyFocus = FocusNode(
    debugLabel: 'queue empty',
    skipTraversal: true,
  );

  /// Removed rows that are still folding away.
  final Set<String> _leaving = {};
  Set<String> _liveIds = const {};
  late final PlayerController _player = ref.read(
    playerControllerProvider.notifier,
  );

  @override
  void dispose() {
    // Closing the panel midway must not bring a removed track back.
    final leaving = {..._leaving};
    if (leaving.isNotEmpty) {
      Future.microtask(() => leaving.forEach(_player.removeFromQueue));
    }
    for (final node in _rowFocus.values) {
      node.dispose();
    }
    _emptyFocus.dispose();
    super.dispose();
  }

  FocusNode _focusFor(String id) =>
      _rowFocus.putIfAbsent(id, () => FocusNode(debugLabel: 'queue row $id'));

  void _pruneFocus(Set<String> liveIds) {
    _liveIds = liveIds;
    _leaving.retainAll(liveIds);
    if (_rowFocus.keys.every(liveIds.contains)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Against the current list: a track may have come back by now.
      final stale = _rowFocus.keys.where((id) => !_liveIds.contains(id));
      for (final id in stale.toList()) {
        _rowFocus.remove(id)?.dispose();
      }
    });
  }

  void _afterMutation(VoidCallback focusStep) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) focusStep();
    });
  }

  void _move(List<Track> upcoming, int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= upcoming.length) return;
    final id = upcoming[index].id;
    // As in a reorderable list, "after" an item is its index plus one.
    _player.reorderUpcoming(index, delta < 0 ? target : target + 1);
    _afterMutation(() {
      // A button that went disabled at the edge drops the focus.
      final focused = FocusManager.instance.primaryFocus;
      if (focused == null ||
          !focused.canRequestFocus ||
          focused.context == null) {
        _rowFocus[id]?.requestFocus();
      }
    });
  }

  void _remove(List<Track> upcoming, int index) {
    final id = upcoming[index].id;
    if (!WaveInput.keyboard) {
      setState(() => _leaving.add(id));
      return;
    }
    final neighbour = index + 1 < upcoming.length
        ? upcoming[index + 1].id
        : (index > 0 ? upcoming[index - 1].id : null);
    _player.removeFromQueue(id);
    _afterMutation(() {
      final node = neighbour == null ? _emptyFocus : _rowFocus[neighbour];
      node?.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(playerControllerProvider.select(queueOrder));
    final current = ref.read(playerControllerProvider).track;
    final upcoming = _player.upcomingTracks;
    _pruneFocus({for (final track in upcoming) track.id});

    final sources = ref.watch(waveSourcesProvider);
    // The wave is the tail of the queue; what was queued by hand comes first.
    var split = upcoming.length;
    while (split > 0 && sources.containsKey(upcoming[split - 1].id)) {
      split--;
    }

    return ColoredBox(
      color: context.colors.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(onClose: ref.read(queueVisibleProvider.notifier).hide),
          Expanded(
            child: CustomScrollView(
              primary: false,
              slivers: [
                if (current != null)
                  _padded(SliverToBoxAdapter(child: _Current(track: current))),
                if (upcoming.isEmpty)
                  _padded(
                    SliverToBoxAdapter(
                      child: _Empty(
                        focusNode: _emptyFocus,
                        playing: current != null,
                      ),
                    ),
                  ),
                if (split > 0) ...[
                  _padded(
                    SliverToBoxAdapter(
                      child: _GroupHeader(
                        title: 'Next up',
                        actionLabel: 'Clear',
                        onAction: () => clearUpcoming(ref),
                      ),
                    ),
                  ),
                  _padded(_rows(upcoming, 0, split, const {})),
                ],
                if (split < upcoming.length) ..._wave(upcoming, split, sources),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _wave(
    List<Track> upcoming,
    int from,
    Map<String, WaveSource> sources,
  ) {
    final reasons = {
      for (final track in upcoming.skip(from)) sources[track.id]!,
    };
    // One reason for all is said once; otherwise each row has its own.
    final shared = reasons.length == 1 ? reasons.single : null;
    return [
      _padded(
        SliverToBoxAdapter(
          child: _GroupHeader(
            title: 'Then from My wave',
            note: shared == null ? null : _sentence(waveReason(shared)),
            actionLabel: 'Stop My wave',
            onAction: ref.read(waveControllerProvider.notifier).cancel,
          ),
        ),
      ),
      _padded(
        _rows(upcoming, from, upcoming.length, {
          if (shared == null)
            for (final track in upcoming.skip(from))
              track.id: waveReason(sources[track.id]!),
        }),
      ),
    ];
  }

  Widget _rows(
    List<Track> upcoming,
    int from,
    int to,
    Map<String, String> notes,
  ) => SliverReorderableList(
    itemCount: to - from,
    onReorder: (old, target) =>
        _player.reorderUpcoming(from + old, from + target),
    proxyDecorator: (child, _, _) => DefaultTextStyle(
      style: context.type.body,
      child: QueueRowLifted(child: child),
    ),
    itemBuilder: (context, i) {
      final index = from + i;
      final track = upcoming[index];
      return WaveReveal(
        key: ValueKey('q-${track.id}'),
        visible: !_leaving.contains(track.id),
        style: WaveRevealStyle.collapse,
        onHidden: () => _player.removeFromQueue(track.id),
        child: QueueRow(
          track: track,
          dragIndex: i,
          note: notes[track.id],
          focusNode: _focusFor(track.id),
          onPlay: () => playFromQueue(ref, track),
          onMenu: (position) => showTrackContextMenu(
            context: this.context,
            ref: ref,
            track: track,
            queue: _player.queueSnapshot,
            globalPosition: position,
          ),
          onMoveUp: index == 0 ? null : () => _move(upcoming, index, -1),
          onMoveDown: index == upcoming.length - 1
              ? null
              : () => _move(upcoming, index, 1),
          onRemove: () => _remove(upcoming, index),
        ),
      );
    },
  );
}

Widget _padded(Widget sliver) => SliverPadding(
  padding: const EdgeInsets.symmetric(horizontal: ShellLayout.railInset),
  sliver: sliver,
);

/// Why the wave picked a track, short enough to follow the artist's name.
String waveReason(WaveSource source) => switch (source) {
  WaveSource.related => 'close to what you play',
  WaveSource.stream => 'from your stream',
  WaveSource.coLikers => 'liked by people like you',
};

String _sentence(String text) => text[0].toUpperCase() + text.substring(1);

class _Header extends StatelessWidget {
  const _Header({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      ShellLayout.railInset + ShellLayout.rowInset,
      4,
      ShellLayout.railInset + 4,
      6,
    ),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text('Queue', style: context.type.section),
          ),
        ),
        WaveIconButton(
          icon: WaveIcons.close,
          label: 'Close queue',
          size: 18,
          box: 28,
          onTap: onClose,
        ),
      ],
    ),
  );
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
    this.note,
  });

  final String title;
  final String? note;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      ShellLayout.rowInset,
      RailSection.gapBelow - 2,
      ShellLayout.rowInset,
      6,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: title,
          actionLabel: actionLabel,
          onAction: onAction,
        ),
        if (note case final note?) Text(note, style: context.type.small),
      ],
    ),
  );
}

class _Current extends ConsumerWidget {
  const _Current({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(
      playerControllerProvider.select((p) => p.isPlaying),
    );
    return HoverRow(
      selected: true,
      height: 60,
      onTap: () => context.push('/track/${track.id}'),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: WaveSwap(
              id: track.id,
              child: TrackLine(track: track, cover: 44),
            ),
          ),
          Icon(
            playing ? WaveIcons.wave : WaveIcons.pause,
            size: 20,
            semanticLabel: playing ? 'Playing now' : 'Paused',
            color: playing ? context.colors.accent : context.colors.textMid,
          ),
        ],
      ),
    );
  }
}

class _Empty extends ConsumerWidget {
  const _Empty({required this.focusNode, required this.playing});

  final FocusNode focusNode;
  final bool playing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    final searching = ref.watch(
      waveControllerProvider.select((wave) => wave.discovering),
    );
    return Focus(
      focusNode: focusNode,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          ShellLayout.rowInset,
          playing ? RailSection.gapBelow : 4,
          ShellLayout.rowInset,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 14,
          children: [
            Text(
              playing
                  ? 'Nothing comes after this track. Add one with a right '
                        'click, or let My wave pick.'
                  : 'The queue is empty. Play something and what follows '
                        'shows up here.',
              style: context.type.body.copyWith(color: context.colors.textMid),
            ),
            if (signedIn)
              WaveButton(
                label: 'Start My wave',
                icon: WaveIcons.wave,
                loading: searching,
                onTap: ref.read(waveControllerProvider.notifier).start,
              ),
          ],
        ),
      ),
    );
  }
}
