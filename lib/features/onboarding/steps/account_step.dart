import 'package:flutter/material.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_shape.dart';
import '../../../app/theme/wave_type.dart';
import '../../../shared/ui/ui.dart';
import 'step_layout.dart';

/// Step 2: sign in, or look around without an account.
class AccountStep extends StatelessWidget {
  const AccountStep({super.key, required this.onSignIn, required this.onSkip});

  final VoidCallback onSignIn;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) => TwoColumns(
    left: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StepTitle('Bring your SoundCloud with you'),
        const SizedBox(height: 16),
        const StepText(
          'Sign in once. Your stream, likes, playlists and follows appear '
          'here, and the sign-in stays on this computer.',
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            WaveButton(
              label: 'Sign in with SoundCloud',
              kind: WaveButtonKind.primary,
              height: 44,
              onTap: onSignIn,
            ),
            WaveButton(
              label: 'Browse without an account',
              height: 44,
              onTap: onSkip,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text('You can sign in later from Settings.', style: context.type.small),
      ],
    ),
    right: const ExcludeSemantics(child: _LibraryOutline()),
  );
}

/// What signing in fills: places without a single made-up number.
class _LibraryOutline extends StatelessWidget {
  const _LibraryOutline();

  static const _rows = [
    (WaveIcons.home, 'Stream', 120.0),
    (WaveIcons.heart, 'Likes', 64.0),
    (WaveIcons.playlist, 'Playlists', 92.0),
    (WaveIcons.album, 'Albums', 76.0),
    (WaveIcons.user, 'Following', 48.0),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(WaveShape.radiusPanel),
      ),
      child: Column(
        children: [
          Row(
            spacing: 14,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.surface2,
                  shape: BoxShape.circle,
                ),
                child: Icon(WaveIcons.user, size: 20, color: colors.textMid),
              ),
              Expanded(child: Text('Your profile', style: type.bodyStrong)),
            ],
          ),
          const SizedBox(height: 14),
          for (final (icon, label, width) in _rows)
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  Icon(icon, size: 20, color: colors.textHi),
                  const SizedBox(width: 14),
                  Expanded(child: Text(label, style: type.bodyStrong)),
                  Container(
                    width: width,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors.surface2,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
