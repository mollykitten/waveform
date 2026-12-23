import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../features/auth/login_dialog.dart';
import 'pressable.dart';

/// Заглушка для персональных экранов в разлогиненном состоянии:
/// объяснение + кнопка входа. Не фейкаем личный контент анонимам.
class LoggedOutView extends StatelessWidget {
  const LoggedOutView({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.playerHeight),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline, size: 30, color: context.colors.textLow),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.colors.textHi,
              ),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(
                subtitle,
                textAlign: TextAlign.center,
                style: AppTheme.mono(size: 12, color: context.colors.textMid),
              ),
            ),
            const SizedBox(height: 20),
            Pressable(
              onTap: () => showLoginDialog(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: context.colors.accent,
                  borderRadius: AppTheme.borderRadius,
                ),
                child: Text(
                  'log in',
                  style: AppTheme.mono(
                    size: 12,
                    color: context.colors.bg,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
