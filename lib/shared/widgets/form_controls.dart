import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/app_theme.dart';
import '../ui/wave_button.dart';

/// The compact typography used by ordinary form labels and supporting copy.
TextStyle formTextStyle(BuildContext context) =>
    TextStyle(fontSize: 12, height: 1.5, color: context.colors.textMid);
TextStyle formHeadingStyle(BuildContext context) => TextStyle(
  fontSize: 14,
  height: 1.5,
  fontWeight: FontWeight.w600,
  color: context.colors.textHi,
);

/// Visual priority of an action within a form group.
enum FormActionKind { primary, secondary, quiet }

/// `WaveButton` for the screens that are not redone yet.
class FormAction extends StatelessWidget {
  const FormAction({
    super.key,
    required this.label,
    this.onTap,
    this.kind = FormActionKind.secondary,
    this.icon,
    this.busy = false,
    this.busyLabel,
  });

  final String label;
  final VoidCallback? onTap;
  final FormActionKind kind;
  final IconData? icon;
  final bool busy;
  final String? busyLabel;

  @override
  Widget build(BuildContext context) => WaveButton(
    label: busy ? busyLabel ?? label : label,
    icon: icon,
    loading: busy,
    onTap: onTap,
    kind: switch (kind) {
      FormActionKind.primary => WaveButtonKind.primary,
      FormActionKind.secondary => WaveButtonKind.secondary,
      FormActionKind.quiet => WaveButtonKind.quiet,
    },
  );
}

/// A field label stays above the input, including while empty and unfocused.
class FormFieldLabel extends StatelessWidget {
  const FormFieldLabel({super.key, required this.label, required this.child});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: formTextStyle(context)),
      const SizedBox(height: 8),
      Semantics(label: label, child: child),
    ],
  );
}

/// Consistent decoration for multiline and technical form inputs.
InputDecoration formInputDecoration(BuildContext context, {String? hint}) {
  final border = OutlineInputBorder(
    borderRadius: AppTheme.borderRadius,
    borderSide: AppTheme.borderSide(context.colors.line),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(
      fontSize: 13,
      height: 1.5,
      color: context.colors.textMid,
    ),
    counterText: '',
    filled: true,
    fillColor: context.colors.bg,
    isDense: true,
    constraints: const BoxConstraints(minHeight: 40),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: border,
    enabledBorder: border,
    disabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: BorderSide(color: context.colors.accent, width: .5),
    ),
  );
}
