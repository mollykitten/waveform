import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../app/shell/page_frame.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/lastfm/lastfm_constants.dart';
import '../../shared/ui/ui.dart';
import 'lastfm_setting.dart';
import 'setting_sections.dart';

/// The sections in order: name and content.
final _sections = <(String, Widget)>[
  ('Account', const AccountSettings()),
  ('Appearance', const AppearanceSettings()),
  ('Playback', const PlaybackSettings()),
  ('Last.fm', LastfmSetting(configured: lastfmConfigured)),
  ('Links', const LinkSettings()),
  ('Storage', const StorageSettings()),
  ('Shortcuts', const ShortcutSettings()),
  ('Updates', const UpdateSettings()),
  ('About', const AboutSettings()),
];

/// `/settings`: one long page with its sections listed on the left.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _top = 10.0;
  static const _titleHeight = 36.0;
  static const _titleGap = 22.0;

  final _scroll = ScrollController();
  final _anchors = [for (final _ in _sections) GlobalKey()];
  int _current = 0;

  /// Set by a click on the list: the last sections cannot reach the top of the
  /// window, so the choice holds until the page is scrolled by hand.
  bool _chosen = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  double _offsetOf(int index) {
    final box = _anchors[index].currentContext!.findRenderObject()!;
    return RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
  }

  void _open(int index) {
    setState(() {
      _current = index;
      _chosen = true;
    });
    final target = (_offsetOf(index) - _top).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    final duration = WaveInput.keyboard
        ? Duration.zero
        : WaveMotion.move(context, WaveMotion.panel);
    if (duration == Duration.zero) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(
        target,
        duration: duration,
        curve: WaveMotion.easeInOut,
      );
    }
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is UserScrollNotification &&
        notification.direction != ScrollDirection.idle) {
      _chosen = false;
    }
    if (_chosen || notification is! ScrollUpdateNotification) return false;
    final metrics = notification.metrics;
    var current = 0;
    if (metrics.extentAfter < 1) {
      current = _sections.length - 1;
    } else {
      for (var i = 1; i < _sections.length; i++) {
        if (_offsetOf(i) <= metrics.pixels + 80) current = i;
      }
    }
    if (current != _current) setState(() => _current = current);
    return false;
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    child: NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(
          WaveShape.pagePad,
          _top,
          WaveShape.pagePad,
          40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: _titleHeight,
              child: Semantics(
                header: true,
                child: Text('Settings', style: context.type.title),
              ),
            ),
            const SizedBox(height: _titleGap),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 44,
              children: [
                // Stays in view while the page moves under it.
                AnimatedBuilder(
                  animation: _scroll,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(
                      0,
                      math.max(
                        0,
                        (_scroll.hasClients ? _scroll.offset : 0) -
                            _titleHeight -
                            _titleGap,
                      ),
                    ),
                    child: child,
                  ),
                  child: _SectionList(current: _current, onOpen: _open),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 34,
                        children: [
                          for (final (i, (name, content)) in _sections.indexed)
                            Column(
                              key: _anchors[i],
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 10,
                              children: [
                                SectionHeader(title: name),
                                content,
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// The names of the sections. One tab stop; arrows move between them.
class _SectionList extends StatefulWidget {
  const _SectionList({required this.current, required this.onOpen});

  final int current;
  final ValueChanged<int> onOpen;

  @override
  State<_SectionList> createState() => _SectionListState();
}

class _SectionListState extends State<_SectionList> {
  final _nodes = [
    for (final (name, _) in _sections) FocusNode(debugLabel: 'settings $name'),
  ];

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult _onKey(int index, KeyEvent event) {
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowDown => 1,
      _ => 0,
    };
    if (step == 0 || WaveInput.modified) return KeyEventResult.ignored;
    if (event is! KeyUpEvent) {
      final next = (index + step).clamp(0, _sections.length - 1);
      WaveInput.keyboard = true;
      _nodes[next].requestFocus();
      widget.onOpen(next);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'Settings sections',
    child: SizedBox(
      width: 168,
      child: Column(
        spacing: 2,
        children: [
          for (final (i, (name, _)) in _sections.indexed)
            WavePressable(
              onTap: () => widget.onOpen(i),
              label: name,
              selected: i == widget.current,
              scale: 1,
              focusNode: _nodes[i],
              skipTraversal: i != widget.current,
              onKeyEvent: (_, event) => _onKey(i, event),
              builder: (context, states) => _SectionName(
                name: name,
                selected: i == widget.current,
                hovered: states.hovered,
              ),
            ),
        ],
      ),
    ),
  );
}

class _SectionName extends StatelessWidget {
  const _SectionName({
    required this.name,
    required this.selected,
    required this.hovered,
  });

  final String name;
  final bool selected;
  final bool hovered;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    return AnimatedContainer(
      duration: WaveMotion.fade(context, WaveMotion.hover),
      height: 34,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: selected || hovered
            ? colors.surface
            : colors.surface.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(WaveShape.radiusControl),
      ),
      child: Text(name, style: selected ? type.bodyStrong : type.body),
    );
  }
}
