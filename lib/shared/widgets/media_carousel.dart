import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../ui/ui.dart';

/// A section that scrolls sideways. The arrows are there only when not
/// everything fits; an edge fades where there is more behind it.
class MediaCarousel extends StatefulWidget {
  const MediaCarousel({
    super.key,
    required this.title,
    required this.height,
    required this.children,
    this.onSeeAll,
  });

  final String title;
  final double height;
  final List<Widget> children;

  /// Shows "See all".
  final VoidCallback? onSeeAll;

  @override
  State<MediaCarousel> createState() => _MediaCarouselState();
}

class _MediaCarouselState extends State<MediaCarousel> {
  final _controller = ScrollController();
  bool _back = false;
  bool _forward = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _measured(ScrollMetrics metrics) {
    final back = metrics.extentBefore > 0.5;
    final forward = metrics.extentAfter > 0.5;
    if (back == _back && forward == _forward) return false;
    void apply() => setState(() {
      _back = back;
      _forward = forward;
    });
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler
        ..addPostFrameCallback((_) {
          if (mounted) apply();
        })
        ..ensureVisualUpdate();
    } else {
      apply();
    }
    return false;
  }

  /// Moves by a page less one tile, so that the last one seen stays in sight.
  void _page(int direction) {
    final position = _controller.position;
    final step = position.viewportDimension - 150 + WaveShape.tileGap * 3;
    final target = (position.pixels + direction * step).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if (WaveInput.keyboard || WaveMotion.reduced(context)) {
      _controller.jumpTo(target);
      return;
    }
    _controller.animateTo(
      target,
      duration: WaveMotion.cover,
      curve: WaveMotion.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionHeader(
        title: widget.title,
        actionLabel: widget.onSeeAll == null ? null : 'See all',
        onAction: widget.onSeeAll,
        trailing: !_back && !_forward
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WaveIconButton(
                    icon: WaveIcons.back,
                    label: 'Scroll back',
                    size: 16,
                    box: 28,
                    onTap: _back ? () => _page(-1) : null,
                  ),
                  WaveIconButton(
                    icon: WaveIcons.forward,
                    label: 'Scroll forward',
                    size: 16,
                    box: 28,
                    onTap: _forward ? () => _page(1) : null,
                  ),
                ],
              ),
      ),
      const SizedBox(height: WaveShape.headerGap),
      SizedBox(
        height: widget.height,
        child: _EdgeFade(
          left: _back,
          right: _forward,
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (event) => _measured(event.metrics),
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (event) => _measured(event.metrics),
              child: ListView.separated(
                controller: _controller,
                scrollDirection: Axis.horizontal,
                itemCount: widget.children.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: WaveShape.tileGap),
                itemBuilder: (_, i) => widget.children[i],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _EdgeFade extends StatelessWidget {
  const _EdgeFade({
    required this.left,
    required this.right,
    required this.child,
  });

  static const _width = 32.0;

  final bool left;
  final bool right;
  final Widget child;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (rect) {
      final edge = (_width / rect.width).clamp(0.0, 0.5);
      return LinearGradient(
        colors: [
          left ? Colors.transparent : Colors.white,
          Colors.white,
          Colors.white,
          right ? Colors.transparent : Colors.white,
        ],
        stops: [0, edge, 1 - edge, 1],
      ).createShader(rect);
    },
    child: child,
  );
}
