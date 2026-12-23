import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/features/debug/logs_screen.dart';

void main() {
  testWidgets('shows the log in our colours and leaves on Esc', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('page home')),
        GoRoute(path: '/logs', builder: (_, _) => const LogsScreen()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          talkerProvider.overrideWithValue(Talker()..info('GET /me')),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    router.push('/logs');
    await tester.pumpAndSettle();
    expect(find.text('Logs'), findsOneWidget);
    expect(find.textContaining('GET /me'), findsOneWidget);
    expect(
      tester
          .widget<TalkerScreen>(find.byType(TalkerScreen))
          .theme
          .backgroundColor,
      WaveColors.light.bg,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('page home'), findsOneWidget);
  });

  testWidgets('the header has room for the first filter to appear', (
    tester,
  ) async {
    // A record without a key brings no filter, the next one does.
    final talker = Talker()..logCustom(TalkerLog('plain'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [talkerProvider.overrideWithValue(talker)],
        child: MaterialApp(theme: AppTheme.dark, home: const LogsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    talker.info('GET /me');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('GET /me'), findsOneWidget);
  });
}
