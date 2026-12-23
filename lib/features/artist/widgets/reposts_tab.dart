import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_shape.dart';
import '../../../core/api/providers.dart';
import '../../../core/log/talker.dart';
import '../../../shared/models/track.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/track_row.dart';

/// Everything the artist has reposted, a page at a time.
class RepostsTab extends ConsumerStatefulWidget {
  const RepostsTab({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<RepostsTab> createState() => _RepostsTabState();
}

class _RepostsTabState extends ConsumerState<RepostsTab> {
  final _tracks = <Track>[];
  String? _next;
  bool _loading = false;
  bool _failed = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _more() async {
    if (_loading || _done) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await ref
          .read(soundcloudApiProvider)
          .userRepostsPage(widget.userId, nextHref: _next);
      if (!mounted) return;
      setState(() {
        _tracks.addAll(page.tracks);
        _next = page.nextHref;
        _done = page.nextHref == null;
        _loading = false;
      });
    } catch (e, st) {
      if (!mounted) return;
      ref.read(talkerProvider).warning('reposts failed', e, st);
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, track) in _tracks.indexed)
        TrackRow(track: track, queue: _tracks, index: i + 1),
      if (_tracks.isEmpty) _placeholder() else if (!_done) _footer(),
    ],
  );

  Widget _placeholder() {
    if (_failed) {
      return EmptyState(
        icon: WaveIcons.offline,
        title: "Couldn't load the reposts",
        actionLabel: 'Try again',
        onAction: _more,
      );
    }
    if (_loading) return const RowsSkeleton();
    // A page may hold only playlists, with tracks further on.
    return _done
        ? const EmptyState(icon: WaveIcons.repost, title: 'No reposts yet')
        : _footer();
  }

  Widget _footer() => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Center(
      child: WaveButton(
        label: _failed ? 'Try again' : 'Load more',
        loading: _loading,
        onTap: _more,
      ),
    ),
  );
}

/// Stands in for a list of tracks.
class RowsSkeleton extends StatelessWidget {
  const RowsSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      for (var i = 0; i < 5; i++)
        const WaveSkeleton(height: 40, radius: WaveShape.radiusControl),
    ],
  );
}
