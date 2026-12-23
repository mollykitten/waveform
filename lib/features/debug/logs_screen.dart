import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:talker_flutter/talker_flutter.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../core/log/talker.dart';
import '../../shared/ui/ui.dart';

/// `/logs`: requests, errors and state changes, shown by Talker in our
/// colours. Esc goes back.
class LogsScreen extends ConsumerWidget {
  const LogsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    void back() => context.canPop() ? context.pop() : context.go('/');
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): back},
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: TalkerScreen(
          talker: ref.watch(talkerProvider),
          appBarTitle: 'Logs',
          appBarLeading: Center(
            child: WaveIconButton(
              icon: WaveIcons.back,
              label: 'Back',
              onTap: back,
            ),
          ),
          theme: TalkerScreenTheme(
            backgroundColor: colors.bg,
            cardColor: colors.surface,
            textColor: colors.textHi,
            // Only failures keep Talker's red; its neon is unreadable on white.
            logColors: {
              TalkerKey.warning: colors.textHi,
              for (final key in const [
                TalkerKey.info,
                TalkerKey.debug,
                TalkerKey.verbose,
                TalkerKey.httpRequest,
                TalkerKey.httpResponse,
                TalkerKey.route,
              ])
                key: colors.textMid,
            },
          ),
        ),
      ),
    );
  }
}
