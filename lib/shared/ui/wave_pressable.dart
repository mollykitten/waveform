import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import 'wave_focus_ring.dart';

/// What an element currently looks like.
@immutable
class WaveStates {
  const WaveStates({
    this.hovered = false,
    this.pressed = false,
    this.focused = false,
    this.disabled = false,
  });

  final bool hovered;
  final bool pressed;
  final bool focused;
  final bool disabled;
}

/// Whether the latest activation came from the keyboard. Keyboard actions are
/// not animated, so elements read this before they move.
///
/// It watches the whole window, so shortcuts outside the kit count too.
abstract final class WaveInput {
  static bool keyboard = false;
  static bool _routed = false;

  /// Starts watching. Every element that reads [keyboard] calls it.
  static void watch() {
    // Removing first keeps one handler however often this is called.
    HardwareKeyboard.instance
      ..removeHandler(_onKey)
      ..addHandler(_onKey);
    if (_routed) return;
    _routed = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  static bool _onKey(KeyEvent event) {
    if (event is! KeyUpEvent) keyboard = true;
    return false;
  }

  static void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) keyboard = false;
  }

  /// Whether a shortcut modifier is held: such a key belongs to the window.
  static bool get modified {
    final keys = HardwareKeyboard.instance;
    return keys.isShiftPressed ||
        keys.isMetaPressed ||
        keys.isControlPressed ||
        keys.isAltPressed;
  }
}

/// Shows the subtree in a fixed state, for the `/kit` screen and its captures.
class WaveForceStates extends InheritedWidget {
  const WaveForceStates({
    super.key,
    this.hovered = false,
    this.pressed = false,
    this.focused = false,
    required super.child,
  });

  final bool hovered;
  final bool pressed;
  final bool focused;

  static WaveForceStates? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WaveForceStates>();

  @override
  bool updateShouldNotify(WaveForceStates old) =>
      old.hovered != hovered ||
      old.pressed != pressed ||
      old.focused != focused;
}

/// The base of everything that can be pressed: pointer and keyboard
/// activation, hover, the focus frame and the press spring.
///
/// The press answers on pointer-down, not on release.
class WavePressable extends StatefulWidget {
  const WavePressable({
    super.key,
    required this.builder,
    required this.onTap,
    this.onSecondaryTap,
    this.label,
    this.selected,
    this.toggled,
    this.scale = 0.97,
    this.radius = WaveShape.radiusControl,
    this.focusNode,
    this.autofocus = false,
    this.skipTraversal = false,
    this.onKeyEvent,
    this.passive = false,
  });

  final Widget Function(BuildContext context, WaveStates states) builder;

  /// Null disables the element.
  final VoidCallback? onTap;

  /// Right click, the menu key or Shift+F10, with a global position.
  final ValueChanged<Offset>? onSecondaryTap;

  /// What a screen reader says. Replaces the semantics of the content.
  final String? label;
  final bool? selected;
  final bool? toggled;

  /// Size while held down; 1 keeps rows and other wide things still.
  final double scale;
  final double radius;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool skipTraversal;

  /// Sees keys before the element does, for arrow navigation.
  final FocusOnKeyEventCallback? onKeyEvent;

  /// A surface around real buttons: it takes the pointer, and the menu key from
  /// inside, but is no Tab stop and no button for a screen reader.
  final bool passive;

  @override
  State<WavePressable> createState() => _WavePressableState();
}

class _WavePressableState extends State<WavePressable>
    with SingleTickerProviderStateMixin {
  /// The innermost pressable under a pointer takes it, so that a button inside
  /// a card does not press the card too.
  static int? _claimedPointer;

  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 600,
  );

  late final AnimationController _press = AnimationController.unbounded(
    vsync: this,
  );
  FocusNode? _ownNode;
  Offset? _downAt;
  bool _hovered = false;
  bool _down = false;

  FocusNode get _node =>
      widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'WavePressable'));

  bool get _enabled => widget.onTap != null;

  @override
  void initState() {
    super.initState();
    WaveInput.watch();
  }

  @override
  void didUpdateWidget(WavePressable old) {
    super.didUpdateWidget(old);
    if (!_enabled && _down) _release();
  }

  @override
  void dispose() {
    _press.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  void _setDown() {
    setState(() => _down = true);
    _press.animateTo(1, duration: WaveMotion.press, curve: Curves.easeOut);
  }

  void _springBack() => _press.animateWith(
    SpringSimulation(_spring, _press.value, 0, _press.velocity),
  );

  /// [completed] finishes a press too quick to have been seen.
  void _release({bool completed = false}) {
    _downAt = null;
    if (!_down) return;
    setState(() => _down = false);
    if (completed && _press.value < 0.6) {
      _press
          .animateTo(1, duration: const Duration(milliseconds: 60))
          .then((_) => _springBack());
    } else {
      _springBack();
    }
  }

  void _pointerDown(PointerDownEvent event) {
    if (_claimedPointer == event.pointer) return;
    WaveInput.keyboard = false;
    if (event.buttons & kSecondaryButton != 0) {
      // Without a menu of its own it leaves the click to the row around it.
      final secondary = widget.onSecondaryTap;
      if (secondary == null) return;
      _claimedPointer = event.pointer;
      secondary(event.position);
      return;
    }
    _claimedPointer = event.pointer;
    if (!_enabled || event.buttons & kPrimaryButton == 0) return;
    _downAt = event.position;
    _setDown();
  }

  void _pointerMove(PointerMoveEvent event) {
    final from = _downAt;
    if (from == null) return;
    if ((event.position - from).distance > kTouchSlop) _release();
  }

  void _tap() {
    WaveInput.keyboard = false;
    widget.onTap?.call();
  }

  void _openSecondary() {
    final box = context.findRenderObject()! as RenderBox;
    widget.onSecondaryTap?.call(
      box.localToGlobal(box.size.center(Offset.zero)),
    );
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final custom = widget.onKeyEvent?.call(node, event);
    if (custom == KeyEventResult.handled) return custom!;
    final active = widget.passive ? node.hasFocus : node.hasPrimaryFocus;
    if (!active || !_enabled) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final menu =
        key == LogicalKeyboardKey.contextMenu ||
        (key == LogicalKeyboardKey.f10 &&
            HardwareKeyboard.instance.isShiftPressed);
    if (menu && widget.onSecondaryTap != null) {
      if (event is KeyDownEvent) {
        WaveInput.keyboard = true;
        _openSecondary();
      }
      return KeyEventResult.handled;
    }
    if (widget.passive) return KeyEventResult.ignored;
    if (key != LogicalKeyboardKey.enter &&
        key != LogicalKeyboardKey.numpadEnter &&
        key != LogicalKeyboardKey.space) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) {
      WaveInput.keyboard = true;
      widget.onTap?.call();
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final forced = WaveForceStates.of(context);
    final states = WaveStates(
      hovered: _enabled && (_hovered || (forced?.hovered ?? false)),
      pressed: _enabled && (_down || (forced?.pressed ?? false)),
      focused:
          _enabled && (_node.hasPrimaryFocus || (forced?.focused ?? false)),
      disabled: !_enabled,
    );
    final held = forced?.pressed ?? false;
    final still = WaveMotion.reduced(context);
    final content = AnimatedBuilder(
      animation: _press,
      builder: (context, child) {
        final depth = held && _enabled ? 1.0 : _press.value;
        return Transform.scale(
          scale: still ? 1 : 1 - (1 - widget.scale) * depth,
          child: child,
        );
      },
      // A forced state belongs to this element, not to the buttons inside it.
      child: forced == null
          ? widget.builder(context, states)
          : WaveForceStates(child: widget.builder(context, states)),
    );
    if (widget.passive) return _interactive(states, content);
    return Semantics(
      container: true,
      explicitChildNodes: widget.label == null,
      button: true,
      enabled: _enabled,
      label: widget.label,
      selected: widget.selected,
      toggled: widget.toggled,
      focusable: _enabled,
      focused: _enabled ? states.focused : null,
      onTap: _enabled ? _tap : null,
      child: _interactive(states, content),
    );
  }

  Widget _interactive(WaveStates states, Widget content) => Focus(
    focusNode: _node,
    autofocus: widget.autofocus,
    canRequestFocus: _enabled && !widget.passive,
    skipTraversal: !_enabled || widget.skipTraversal,
    includeSemantics: false,
    onKeyEvent: _key,
    onFocusChange: (_) => setState(() {}),
    child: WaveFocusRing(
      visible: states.focused,
      radius: widget.radius,
      child: MouseRegion(
        cursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Listener(
          onPointerDown: _pointerDown,
          onPointerMove: _pointerMove,
          onPointerUp: (_) => _release(completed: true),
          onPointerCancel: (_) => _release(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            // A disabled button still takes the tap from what is under it.
            onTap: _enabled ? _tap : () {},
            child: ExcludeSemantics(
              excluding: widget.label != null,
              child: content,
            ),
          ),
        ),
      ),
    ),
  );
}
