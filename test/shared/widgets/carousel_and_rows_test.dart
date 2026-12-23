import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_icons.dart';
import 'package:waveform_app/shared/models/collection.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/async_view.dart';
import 'package:waveform_app/shared/widgets/collection_row.dart';
import 'package:waveform_app/shared/widgets/media_carousel.dart';

import '../ui/support.dart';
import 'support.dart';

void main() {
  group('MediaCarousel', () {
    Widget carousel(int count, {VoidCallback? onSeeAll}) => SizedBox(
      width: 600,
      child: MediaCarousel(
        title: 'Albums',
        height: 100,
        onSeeAll: onSeeAll,
        children: [
          for (var i = 0; i < count; i++)
            SizedBox(width: 150, child: Text('$i')),
        ],
      ),
    );
    double offset(WidgetTester tester) => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;
    WaveIconButton arrow(WidgetTester tester, String label) => tester.widget(
      find.byWidgetPredicate((w) => w is WaveIconButton && w.label == label),
    );

    testWidgets('arrows page through it and stop at the ends', (tester) async {
      await pumpKit(tester, carousel(8));
      await tester.pump();
      expect(arrow(tester, 'Scroll back').onTap, isNull);
      await tester.tap(find.byIcon(WaveIcons.forward));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(offset(tester), inExclusiveRange(0, 498));
      await tester.pumpAndSettle();
      expect(offset(tester), 498);
      expect(arrow(tester, 'Scroll back').onTap, isNotNull);
      await tester.tap(find.byIcon(WaveIcons.forward));
      await tester.pumpAndSettle();
      expect(arrow(tester, 'Scroll forward').onTap, isNull);
    });

    testWidgets('no arrows when everything fits, no dead See all', (
      tester,
    ) async {
      await pumpKit(tester, carousel(2));
      await tester.pump();
      expect(find.byType(WaveIconButton), findsNothing);
      expect(find.text('See all'), findsNothing);
      var opened = 0;
      await pumpKit(tester, carousel(2, onSeeAll: () => opened++));
      await tester.tap(find.text('See all'));
      expect(opened, 1);
    });

    testWidgets('the keyboard and reduced motion jump', (tester) async {
      await pumpKit(tester, carousel(8), reduced: true);
      await tester.pump();
      await tester.tap(find.byIcon(WaveIcons.forward));
      await tester.pump();
      expect(offset(tester), 498);
    });
  });

  group('AsyncView', () {
    Widget view(AsyncValue<String> value, {VoidCallback? onRetry}) => AsyncView(
      value: value,
      onRetry: onRetry,
      skeleton: (_) => const WaveSkeleton(width: 80),
      data: Text.new,
    );

    testWidgets('the skeleton dissolves into the content', (tester) async {
      await pumpKit(tester, view(const AsyncLoading()));
      await tester.pump(const Duration(milliseconds: 400));
      await pumpKit(tester, view(const AsyncData('ready')));
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.byType(WaveSkeleton), findsOneWidget);
      expect(find.text('ready'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(WaveSkeleton), findsNothing);
      // An update in place does not fade.
      await pumpKit(tester, view(const AsyncData('newer')));
      expect(find.text('ready'), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('a failure offers another try and hides the exception', (
      tester,
    ) async {
      var tries = 0;
      await pumpKit(
        tester,
        view(
          AsyncError(StateError('socket'), StackTrace.empty),
          onRetry: () => tries++,
        ),
      );
      expect(find.text("Couldn't load this"), findsOneWidget);
      expect(find.textContaining('socket'), findsNothing);
      await tester.tap(find.text('Try again'));
      expect(tries, 1);
    });
  });

  group('CollectionRow', () {
    const item = Collection(
      id: 'p1',
      title: 'Drums only',
      subtitle: 'Kerstin Vale',
      kind: CollectionKind.playlist,
      trackCount: 18,
    );

    testWidgets('opens the page; its play button plays', (tester) async {
      final stage = await pumpStage(
        tester,
        const SizedBox(width: 500, child: CollectionRow(item: item)),
      );
      expect(find.text('18 tracks'), findsOneWidget);
      stage.api.set = [sample('a'), sample('b')];
      await tester.tap(find.byType(WavePlayPauseIcon));
      await tester.pumpAndSettle();
      expect(stage.player.calls, ['play a']);
      expect(stage.place, '/');
      await tester.tap(find.text('Kerstin Vale'));
      await tester.pumpAndSettle();
      expect(stage.place, '/playlist/p1');
    });
  });

  group('layers', () {
    testWidgets('Tab reaches the button of a toast and comes back', (
      tester,
    ) async {
      late BuildContext at;
      var undone = 0;
      final field = FocusNode();
      final next = FocusNode();
      addTearDown(field.dispose);
      addTearDown(next.dispose);
      await pumpKit(
        tester,
        Builder(
          builder: (context) {
            at = context;
            return Column(
              children: [
                TextField(focusNode: field),
                TextField(focusNode: next),
              ],
            );
          },
        ),
      );
      field.requestFocus();
      await tester.pump();
      showToast(at, 'Removed', action: (label: 'Undo', onTap: () => undone++));
      await tester.pumpAndSettle();
      await tab(tester);
      expect(field.hasFocus, isFalse);
      // Focus keeps the toast.
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Undo'), findsOneWidget);
      await tab(tester);
      expect(field.hasFocus, isTrue);
      await tester.pump(const Duration(seconds: 1));

      // The same toast does not catch Tab twice.
      await tab(tester);
      expect(undone, 0);
      expect(next.hasFocus, isTrue);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('the button of a toast works from the keyboard', (
      tester,
    ) async {
      late BuildContext at;
      var undone = 0;
      final field = FocusNode();
      addTearDown(field.dispose);
      await pumpKit(
        tester,
        Builder(
          builder: (context) {
            at = context;
            return TextField(focusNode: field);
          },
        ),
      );
      field.requestFocus();
      await tester.pump();
      showToast(at, 'Removed', action: (label: 'Undo', onTap: () => undone++));
      await tester.pumpAndSettle();
      await tab(tester);
      await press(tester, LogicalKeyboardKey.enter);
      expect(undone, 1);
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
      expect(field.hasFocus, isTrue);
    });

    testWidgets('a menu closes when the window changes its size', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      late BuildContext at;
      await pumpKit(
        tester,
        Builder(
          builder: (context) {
            at = context;
            return const SizedBox();
          },
        ),
      );
      showWaveMenu(
        at,
        position: const Offset(100, 100),
        entries: const [WaveMenuItem(value: 1, label: 'Play')],
      );
      await tester.pumpAndSettle();
      expect(find.text('Play'), findsOneWidget);
      tester.view.physicalSize = const Size(1500, 1200);
      await tester.pumpAndSettle();
      expect(find.text('Play'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
