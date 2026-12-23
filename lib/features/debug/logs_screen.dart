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
    final talker = ref.watch(talkerProvider);
    void back() => context.canPop() ? context.pop() : context.go('/');
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): back},
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        // Talker measures its header once and leaves no room for the row of
        // filters that comes with the first record of a kind, so it starts
        // afresh then.
        child: ColoredBox(
          color: colors.bg,
          child: Padding(
            // Below the window buttons, which macOS draws over the page.
            padding: EdgeInsets.only(
              top: Theme.of(context).platform == TargetPlatform.macOS ? 28 : 0,
            ),
            child: TalkerBuilder(
              talker: talker,
              builder: (context, history) => TalkerScreen(
                key: ValueKey(history.any((e) => e.key != null)),
                talker: talker,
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
                  // Only failures keep Talker's red; its neon is unreadable on
                  // white.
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
          ),
        ),
      ),
    );
  }
}
