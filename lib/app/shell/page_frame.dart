import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/wave_colors.dart';
import '../../features/queue/queue_panel.dart';
import '../../features/queue/queue_visibility.dart';
import 'shell_layout.dart';

/// A page with the right column of the window.
///
/// [rail] is the column content: a plain column, usually of `RailSection`s.
/// The frame scrolls and pads it. The column is 300 wide and is left out when
/// the window is narrower than [ShellLayout.railBreakpoint] or there is
/// nothing to put in it. While the queue is open the column shows the queue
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
      Expanded(child: _page()),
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

/// How many page frames are on screen, so the shell knows whether the current
/// page hosts the queue itself.
class PageFrameRegistry extends ValueNotifier<int> {
  PageFrameRegistry() : super(0);

  bool _disposed = false;

  /// Frames register while building, so listeners hear about it afterwards.
  void _change(int delta) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) value += delta;
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Makes a [PageFrameRegistry] visible to the pages under it.
class PageFrameScope extends InheritedWidget {
  const PageFrameScope({
    super.key,
    required this.registry,
    required super.child,
  });

  final PageFrameRegistry registry;

  @override
  bool updateShouldNotify(PageFrameScope oldWidget) =>
      registry != oldWidget.registry;
}

class _RightColumn extends ConsumerStatefulWidget {
  const _RightColumn({required this.rail});

  final Widget? rail;

  @override
  ConsumerState<_RightColumn> createState() => _RightColumnState();
}

class _RightColumnState extends ConsumerState<_RightColumn> {
  PageFrameRegistry? _registry;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A page covered by another one is off stage and must not count.
    final onStage = TickerMode.valuesOf(context).enabled;
    final registry = onStage
        ? context.dependOnInheritedWidgetOfExactType<PageFrameScope>()?.registry
        : null;
    if (registry == _registry) return;
    _registry?._change(-1);
    registry?._change(1);
    _registry = registry;
  }

  @override
  void dispose() {
    _registry?._change(-1);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = ShellLayout.hasRailRoom(MediaQuery.sizeOf(context).width);
    final queueOpen = ref.watch(queueVisibleProvider);
    final rail = widget.rail;
    if (!wide || (!queueOpen && rail == null)) return const SizedBox.shrink();
    // The divider is part of the column's width.
    return SizedBox(
      width: ShellLayout.railWidth,
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: context.colors.line)),
        ),
        child: queueOpen
            ? const QueuePanel()
            : SingleChildScrollView(
                primary: false,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                child: rail,
              ),
      ),
    );
  }
}
