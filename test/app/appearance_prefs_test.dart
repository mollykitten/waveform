import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/appearance_prefs.dart';
import 'package:waveform_app/app/theme/reduced_motion_scope.dart';
import 'package:waveform_app/app/theme/theme_mode_provider.dart';
import 'package:waveform_app/app/theme/wave_motion.dart';
import 'package:waveform_app/core/storage/prefs_store.dart';

void main() {
  late Directory dir;
  late PrefsStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('appearance');
    store = PrefsStore(directory: () async => dir);
  });

  tearDown(() => dir.delete(recursive: true));

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [themePrefsStoreProvider.overrideWithValue(store)],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('cover colour is on and reduced motion off by default', () async {
    expect(await readCoverColor(store), isTrue);
    expect(await readReduceMotion(store), isFalse);
    expect(container().read(coverColorProvider), isTrue);
    expect(container().read(reduceMotionProvider), isFalse);
  });

  test('both choices survive a restart', () async {
    final c = container();
    c.read(coverColorProvider.notifier).set(false);
    c.read(reduceMotionProvider.notifier).set(true);

    expect(await readCoverColor(store), isFalse);
    expect(await readReduceMotion(store), isTrue);
  });

  test('a broken store gives the defaults', () async {
    final broken = PrefsStore(directory: () async => throw StateError('no'));

    expect(await readCoverColor(broken), isTrue);
    expect(await readReduceMotion(broken), isFalse);
  });

  group('ReducedMotionScope', () {
    Future<bool> reducedUnder(
      WidgetTester tester, {
      required bool system,
      required bool setting,
    }) async {
      late bool reduced;
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [initialReduceMotionProvider.overrideWithValue(setting)],
          child: MediaQuery(
            data: MediaQueryData(disableAnimations: system),
            child: ReducedMotionScope(
              child: Builder(
                builder: (context) {
                  reduced = WaveMotion.reduced(context);
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );
      return reduced;
    }

    testWidgets('only ever adds to the system setting', (tester) async {
      Future<bool> run(bool system, bool setting) =>
          reducedUnder(tester, system: system, setting: setting);

      expect(await run(false, false), isFalse);
      expect(await run(false, true), isTrue);
      expect(await run(true, false), isTrue);
      expect(await run(true, true), isTrue);
    });

    testWidgets('toggling keeps the subtree state', (tester) async {
      final c = container();
      var builds = 0;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: ReducedMotionScope(child: _Counter(() => builds++)),
          ),
        ),
      );
      c.read(reduceMotionProvider.notifier).set(true);
      await tester.pump();

      expect(builds, 1);
    });
  });
}

/// Counts how many times its state is created.
class _Counter extends StatefulWidget {
  const _Counter(this.onInit);

  final VoidCallback onInit;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
