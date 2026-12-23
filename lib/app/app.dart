import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme/app_theme.dart';
import 'theme/appearance_prefs.dart';
import 'theme/reduced_motion_scope.dart';
import 'theme/theme_mode_provider.dart';
import 'theme/wave_motion.dart';

class WaveformApp extends ConsumerWidget {
  const WaveformApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The theme animates above `builder`, out of reach of ReducedMotionScope.
    final still =
        WaveMotion.reduced(context) || ref.watch(reduceMotionProvider);
    return MaterialApp.router(
      title: 'Waveform',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      themeAnimationDuration: still ? Duration.zero : WaveMotion.theme,
      builder: (context, child) => ReducedMotionScope(child: child!),
      routerConfig: appRouter,
    );
  }
}
