import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_motion.dart';
import '../../../app/theme/wave_shape.dart';
import '../../../app/theme/wave_type.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/view_mode.dart';
import '../../auth/login_dialog.dart';

/// Space above the first line and below the last one of a page.
const double pageTop = 10;
const double pageBottom = 40;

const pageSides = EdgeInsets.symmetric(horizontal: WaveShape.pagePad);

/// "1 track", "24 tracks".
String countOf(int count, String one) =>
    count == 1 ? '1 $one' : '$count ${one}s';

/// A length in words: "31 hours", "1 hour 52 minutes", "4 minutes".
String lengthInWords(Duration length) {
  final minutes = (length.inSeconds / 60).round();
  if (minutes >= 600) return countOf((minutes / 60).round(), 'hour');
  final (hours, rest) = (minutes ~/ 60, minutes % 60);
  return [
    if (hours > 0) countOf(hours, 'hour'),
    if (rest > 0 || hours == 0) countOf(rest, 'minute'),
  ].join(' ');
}

/// The name of a page, a line about it and its actions.
class PageHeading extends StatelessWidget {
  const PageHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: 10,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.title,
              ),
            ),
            // A space holds the line while the numbers load.
            Text(
              subtitle ?? ' ',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.body.copyWith(color: context.colors.textMid),
            ),
          ],
        ),
      ),
      ...actions,
    ],
  );
}

/// The way in, in place of a page that needs an account.
class SignedOut extends StatelessWidget {
  const SignedOut({super.key, required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: icon,
    title: title,
    actionLabel: 'Sign in',
    onAction: () => showLoginDialog(context),
  );
}

/// Switches collections between tiles and a list.
class ViewButton extends ConsumerWidget {
  const ViewButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tiles = ref.watch(viewModeProvider) == ViewMode.tiles;
    return WaveIconButton(
      icon: tiles ? WaveIcons.list : WaveIcons.grid,
      label: tiles ? 'Show as a list' : 'Show as tiles',
      onTap: ref.read(viewModeProvider.notifier).toggle,
    );
  }
}

/// One line about something under way or gone wrong, with a way to go on.
class StatusLine extends StatelessWidget {
  const StatusLine({super.key, required this.text, this.onRetry});

  final String text;

  /// Given when it failed; without it the line says that work goes on.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Row(
        spacing: 10,
        children: [
          if (onRetry == null)
            WaveSpinner(color: context.colors.textMid)
          else
            Icon(WaveIcons.warning, size: 16, color: context.colors.textMid),
          Flexible(child: Text(text, style: context.type.numbers)),
          if (onRetry != null)
            WaveButton(label: 'Try again', height: 30, onTap: onRetry),
        ],
      ),
    ),
  );
}

/// In place of what could not be loaded. Riverpod tries again by itself every
/// now and then: the error stays put meanwhile, and only a click shows work,
/// until that try has failed too.
class LoadFailed extends StatefulWidget {
  const LoadFailed({
    super.key,
    required this.title,
    required this.state,
    required this.onRetry,
  });

  final String title;

  /// Of the provider that failed.
  final AsyncValue<Object?> state;
  final VoidCallback onRetry;

  @override
  State<LoadFailed> createState() => _LoadFailedState();
}

class _LoadFailedState extends State<LoadFailed> {
  bool _asked = false;

  @override
  void didUpdateWidget(LoadFailed old) {
    super.didUpdateWidget(old);
    // With tries of its own still to come, Riverpod reports loading all the
    // way through: a new error is what tells that this one is over.
    final failedAgain = !identical(old.state.error, widget.state.error);
    final settled = old.state.isLoading && !widget.state.isLoading;
    if (failedAgain || settled) _asked = false;
  }

  @override
  Widget build(BuildContext context) => _asked
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 80),
          child: Center(
            child: WaveSpinner(color: context.colors.textMid, size: 24),
          ),
        )
      : EmptyState(
          icon: WaveIcons.warning,
          title: widget.title,
          subtitle: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: () {
            setState(() => _asked = true);
            widget.onRetry();
          },
        );
}

/// Fades [sliver] in whenever [id] changes: another tab, content in place of
/// its skeleton.
class SliverSwap extends StatefulWidget {
  const SliverSwap({super.key, required this.id, required this.sliver});

  final Object id;
  final Widget sliver;

  @override
  State<SliverSwap> createState() => _SliverSwapState();
}

class _SliverSwapState extends State<SliverSwap>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, value: 1);
  late final _opacity = CurvedAnimation(
    parent: _controller,
    curve: WaveMotion.easeOut,
  );

  @override
  void didUpdateWidget(SliverSwap old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id || WaveInput.keyboard) return;
    _controller
      ..duration = WaveMotion.fade(context, WaveMotion.swap)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _opacity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SliverFadeTransition(
    opacity: _opacity,
    sliver: KeyedSubtree(key: ValueKey(widget.id), child: widget.sliver),
  );
}

/// The height of a `TrackRow`, which grows with the text size of the system.
/// Long lists give it to the scroll view: a jump then builds only what it
/// lands on.
double trackRowExtent(BuildContext context) =>
    48 * math.max(1, MediaQuery.textScalerOf(context).scale(13) / 13);
