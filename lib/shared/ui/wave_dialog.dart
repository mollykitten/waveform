import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import 'ink.dart';
import 'wave_button.dart';
import 'wave_pressable.dart';

/// A button of a dialog; pressing it closes the dialog with [value].
class WaveDialogAction<T> {
  const WaveDialogAction({
    required this.label,
    this.value,
    this.kind = WaveButtonKind.secondary,
  });

  final String label;
  final T? value;
  final WaveButtonKind kind;
}

/// A modal dialog. Completes with the value of the pressed action, or null
/// after Esc or a click outside.
Future<T?> showWaveDialog<T>(
  BuildContext context, {
  required String title,
  String? message,
  WidgetBuilder? content,
  List<WaveDialogAction<T>> actions = const [],
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _DialogRoute<T>(
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      animate: !WaveInput.keyboard,
      still: WaveMotion.reduced(context),
      builder: (context) => _Dialog<T>(
        title: title,
        message: message,
        content: content,
        actions: actions,
      ),
    ),
  );
}

class _DialogRoute<T> extends PopupRoute<T> {
  _DialogRoute({
    required this.themes,
    required this.animate,
    required this.still,
    required this.builder,
  });

  final CapturedThemes themes;
  final bool animate;
  final bool still;
  final WidgetBuilder builder;

  @override
  Color get barrierColor => const Color(0x73000000);

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Dismiss';

  @override
  Duration get transitionDuration => !animate
      ? Duration.zero
      : still
      ? WaveMotion.hover
      : WaveMotion.page;

  @override
  Duration get reverseTransitionDuration =>
      animate ? WaveMotion.hover : Duration.zero;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(Builder(builder: builder));

  /// A dialog has no trigger to grow from: it stays in the middle.
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: WaveMotion.easeOut,
      reverseCurve: WaveMotion.easeOut.flipped,
    );
    return FadeTransition(
      opacity: curved,
      child: WaveMotion.reduced(context)
          ? child
          : ScaleTransition(
              scale: Tween(begin: 0.97, end: 1.0).animate(curved),
              child: child,
            ),
    );
  }
}

class _Dialog<T> extends StatelessWidget {
  const _Dialog({
    required this.title,
    required this.message,
    required this.content,
    required this.actions,
  });

  final String title;
  final String? message;
  final WidgetBuilder? content;
  final List<WaveDialogAction<T>> actions;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(WaveShape.pagePad),
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: title,
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                width: 420,
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.line),
                  boxShadow: kFloatingShadow,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Text(title, style: context.type.section),
                      if (message != null)
                        Text(
                          message!,
                          style: context.type.body.copyWith(
                            color: colors.textMid,
                          ),
                        ),
                      if (content != null) content!(context),
                      if (actions.isNotEmpty)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final action in actions)
                                WaveButton(
                                  label: action.label,
                                  kind: action.kind,
                                  onTap: () =>
                                      Navigator.of(context).pop(action.value),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
