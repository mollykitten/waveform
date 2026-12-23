import 'package:flutter/material.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_type.dart';

const stepPadding = EdgeInsets.symmetric(horizontal: 40);

class StepTitle extends StatelessWidget {
  const StepTitle(this.text, {super.key, this.size = 40, this.align});

  final String text;
  final double size;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      textAlign: align,
      style: context.type.display.copyWith(fontSize: size),
    ),
  );
}

class StepText extends StatelessWidget {
  const StepText(this.text, {super.key, this.align});

  final String text;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 440),
    child: Text(
      text,
      textAlign: align,
      style: context.type.body.copyWith(
        fontSize: 16,
        height: 1.5,
        color: context.colors.textMid,
      ),
    ),
  );
}

/// What to do on the left, a picture of it on the right.
class TwoColumns extends StatelessWidget {
  const TwoColumns({super.key, required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: stepPadding,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1008),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              Expanded(child: left),
              SizedBox(width: constraints.maxWidth < 1000 ? 48 : 88),
              Expanded(child: right),
            ],
          ),
        ),
      ),
    ),
  );
}
