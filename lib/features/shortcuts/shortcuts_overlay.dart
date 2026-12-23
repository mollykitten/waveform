import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../shared/ui/ink.dart' show kFloatingShadow;
import '../../shared/ui/ui.dart';
import 'shortcut_list.dart';

class ShortcutsOverlayOpen extends Notifier<bool> {
  @override
  bool build() => false;
  void open() => state = true;
  void close() => state = false;
}

final shortcutsOverlayOpenProvider =
    NotifierProvider<ShortcutsOverlayOpen, bool>(ShortcutsOverlayOpen.new);

/// Every shortcut over a dimmed window. Opened with `H`, so it does not
/// animate; `H`, Esc or a click outside closes it.
class ShortcutsOverlay extends ConsumerStatefulWidget {
  const ShortcutsOverlay({super.key});

  @override
  ConsumerState<ShortcutsOverlay> createState() => _ShortcutsOverlayState();
}

class _ShortcutsOverlayState extends ConsumerState<ShortcutsOverlay> {
  static const _line = 60.0;

  final _focus = FocusNode(debugLabel: 'shortcuts-list', skipTraversal: true);
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // The shell already holds the focus, so autofocus would do nothing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _close() => ref.read(shortcutsOverlayOpenProvider.notifier).close();

  void _scrollBy(double delta) {
    final position = _scroll.position;
    _scroll.jumpTo(
      (position.pixels + delta).clamp(0.0, position.maxScrollExtent),
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || WaveInput.modified) {
      return KeyEventResult.ignored;
    }
    final page = _scroll.position.viewportDimension - _line;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape || LogicalKeyboardKey.keyH:
        // A held H would close it and open it again without end.
        if (event is KeyDownEvent) _close();
      case LogicalKeyboardKey.arrowDown:
        _scrollBy(_line);
      case LogicalKeyboardKey.arrowUp:
        _scrollBy(-_line);
      case LogicalKeyboardKey.pageDown:
        _scrollBy(page);
      case LogicalKeyboardKey.pageUp:
        _scrollBy(-page);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => FocusScope(
    onKeyEvent: _onKey,
    child: Stack(
      children: [
        Positioned.fill(
          child: ModalBarrier(
            color: Theme.of(context).colorScheme.scrim.withValues(alpha: 0.45),
            onDismiss: _close,
            semanticsLabel: 'Close',
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(WaveShape.pagePad),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Semantics(
                scopesRoute: true,
                explicitChildNodes: true,
                label: 'Keyboard shortcuts',
                child: Focus(focusNode: _focus, child: _panel(context)),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _panel(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: context.colors.bg,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: context.colors.line),
      boxShadow: kFloatingShadow,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Text('Keyboard shortcuts', style: context.type.section),
              ),
              WaveIconButton(
                icon: WaveIcons.close,
                label: 'Close',
                onTap: _close,
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: ShortcutList(isMac: Platform.isMacOS),
          ),
        ),
      ],
    ),
  );
}
