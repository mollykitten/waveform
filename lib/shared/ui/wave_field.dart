import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import 'wave_focus_ring.dart';
import 'wave_icon_button.dart';
import 'wave_pressable.dart';

/// A one line text field with a clear button.
class WaveField extends StatefulWidget {
  const WaveField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.onSubmitted,
    this.icon,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
  });

  final TextEditingController controller;

  /// Placeholder, and the screen reader name.
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final IconData? icon;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;

  @override
  State<WaveField> createState() => _WaveFieldState();
}

class _WaveFieldState extends State<WaveField> {
  FocusNode? _ownNode;

  FocusNode get _node =>
      widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'WaveField'));

  @override
  void initState() {
    super.initState();
    _node.addListener(_rebuild);
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    _node.removeListener(_rebuild);
    _ownNode?.dispose();
    super.dispose();
  }

  void _clear() {
    widget.controller.clear();
    widget.onChanged?.call('');
    _node.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final forced = WaveForceStates.of(context)?.focused ?? false;
    return Opacity(
      opacity: widget.enabled ? 1 : 0.4,
      child: WaveFocusRing(
        visible: _node.hasFocus || forced,
        radius: WaveShape.radiusControl,
        child: Container(
          height: 36,
          padding: const EdgeInsets.only(left: 12, right: 4),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(WaveShape.radiusControl),
          ),
          child: Row(
            spacing: 10,
            children: [
              if (widget.icon != null)
                Icon(widget.icon, size: 16, color: colors.textMid),
              Expanded(
                child: Material(
                  type: MaterialType.transparency,
                  child: Semantics(
                    label: widget.hint,
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _node,
                      autofocus: widget.autofocus,
                      enabled: widget.enabled,
                      onChanged: widget.onChanged,
                      onSubmitted: widget.onSubmitted,
                      style: type.body,
                      cursorColor: colors.accent,
                      decoration: InputDecoration.collapsed(
                        hintText: widget.hint,
                        hintStyle: type.body.copyWith(color: colors.textMid),
                      ),
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder(
                valueListenable: widget.controller,
                builder: (context, value, _) =>
                    value.text.isEmpty || !widget.enabled
                    ? const SizedBox.shrink()
                    : WaveIconButton(
                        icon: WaveIcons.close,
                        label: 'Clear',
                        size: 14,
                        box: 28,
                        onTap: _clear,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
