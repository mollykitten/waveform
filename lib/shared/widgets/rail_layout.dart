import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/shell/page_frame.dart';
import '../../app/shell/queue_actions.dart';
import '../../app/shell/up_next_section.dart';
import '../../features/player/player_controller.dart';

/// [PageFrame] for the screens that have not been rebuilt yet: a page of at
/// most 960 with what plays next on the right.
class RailLayout extends ConsumerWidget {
  const RailLayout({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(playerControllerProvider.select(queueOrder));
    final queued = ref
        .read(playerControllerProvider.notifier)
        .upcomingTracks
        .isNotEmpty;
    return PageFrame(
      maxWidth: 960,
      rail: queued ? const UpNextSection() : null,
      child: child,
    );
  }
}
