import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/wave_colors.dart';
import '../../features/queue/queue_panel.dart';
import '../../features/queue/queue_visibility.dart';
import 'shell_layout.dart';
import 'side_panel.dart';

/// A page with the right column of the window.
///
/// [rail] is the column content: a plain column, usually of `RailSection`s.
/// The frame scrolls and pads it. The column has 300 for its content and is
/// left out when the window is narrower than [ShellLayout.railBreakpoint] or
/// [rail] is null. While the queue is open the column shows the queue
/// instead, on any screen wide enough; narrower windows show the queue over
/// the page, which the shell takes care of.
///
/// [child] scrolls itself. [maxWidth] caps its width and centres it in the
/// space left of the column; null lets it fill that space.
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.child, this.rail, this.maxWidth});

  final Widget child;
  final Widget? rail;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: FocusTraversalGroup(child: _page())),
      _RightColumn(rail: rail),
    ],
  );

  Widget _page() {
    final width = maxWidth;
    if (width == null) return child;
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: constraints.maxWidth.clamp(0, width),
          height: constraints.maxHeight,
          child: child,
        ),
      ),
    );
  }
}

class _RightColumn extends ConsumerWidget {
  const _RightColumn({required this.rail});

  final Widget? rail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ShellLayout.hasRailRoom(MediaQuery.sizeOf(context).width)) {
      return const SizedBox.shrink();
    }
    return SidePanelMotion(
      open: ref.watch(queueVisibleProvider),
      builder: _column,
    );
  }

  /// Over a rail the queue slides in; without one the column itself opens. The
  /// tree is the same either way, so an open queue keeps its focus and scroll
  /// when the rail empties under it.
  Widget _column(BuildContext context, Animation<double> shown) {
    final rail = this.rail;
    if (rail == null && shown.isDismissed) return const SizedBox.shrink();
    return ClipRect(
      child: Align(
        alignment: Alignment.centerLeft,
        widthFactor: rail == null ? shown.value : 1,
        child: _Column(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeFocus(
                excluding: !shown.isDismissed,
                child: SingleChildScrollView(
                  primary: false,
                  padding: const EdgeInsets.fromLTRB(
                    ShellLayout.railInset - 1,
                    4,
                    ShellLayout.railInset,
                    32,
                  ),
                  child: rail,
                ),
              ),
              if (!shown.isDismissed)
                SlideFromRight(
                  shown: rail == null ? kAlwaysCompleteAnimation : shown,
                  child: const QueuePanel(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The column itself; the divider is part of its width.
class _Column extends StatelessWidget {
  const _Column({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: ShellLayout.railWidth,
    child: Container(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: context.colors.line)),
      ),
      child: FocusTraversalGroup(child: child),
    ),
  );
}
