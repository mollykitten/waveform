import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/shared/providers/waveform_samples.dart';
import 'package:waveform_app/shared/widgets/live_waveform.dart';
import 'package:waveform_app/shared/widgets/waveform_view.dart';

class SamplesApi extends MockSoundcloudApi {
  int calls = 0;
  final pending = <String, Completer<List<double>?>>{};
  @override
  Future<List<double>?> fetchWaveform(String url) {
    calls++;
    return (pending[url] ??= Completer<List<double>?>()).future;
  }
}

void main() {
  test(
    'URL provider deduplicates pending requests and session cache',
    () async {
      final api = SamplesApi();
      final container = ProviderContainer(
        overrides: [soundcloudApiProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);
      final a = container.read(waveformSamplesProvider('real').future);
      final b = container.read(waveformSamplesProvider('real').future);
      expect(api.calls, 1);
      api.pending['real']!.complete([.2, .8]);
      expect(await a, [.2, .8]);
      expect(await b, [.2, .8]);
      expect(await container.read(waveformSamplesProvider('real').future), [
        .2,
        .8,
      ]);
      expect(api.calls, 1);
    },
  );

  test('failed and empty responses do not trigger automatic retry', () async {
    final api = SamplesApi();
    final container = ProviderContainer(
      overrides: [soundcloudApiProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    final failed = container.read(waveformSamplesProvider('error').future);
    final assertion = expectLater(failed, throwsStateError);
    api.pending['error']!.completeError(StateError('offline'));
    await assertion;
    final empty = container.read(waveformSamplesProvider('empty').future);
    api.pending['empty']!.complete([]);
    expect(await empty, isNull);
    container.read(waveformSamplesProvider('error'));
    container.read(waveformSamplesProvider('empty'));
    expect(api.calls, 2);
  });

  test('failed URL retries on new demand after all listeners detach', () async {
    final api = SamplesApi();
    final container = ProviderContainer(
      overrides: [soundcloudApiProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    final provider = waveformSamplesProvider('retry');
    final first = container.listen(provider, (_, _) {});
    final second = container.listen(provider, (_, _) {});
    expect(api.calls, 1);
    final failure = expectLater(
      container.read(provider.future),
      throwsStateError,
    );
    api.pending['retry']!.completeError(StateError('temporary failure'));
    await failure;
    await container.pump();
    expect(first.read().hasError, isTrue);
    expect(second.read().hasError, isTrue);
    expect(api.calls, 1);
    first.close();
    await container.pump();
    expect(api.calls, 1);
    second.close();
    await container.pump();
    api.pending['retry'] = Completer<List<double>?>();
    final fresh = container.listen(provider, (_, _) {});
    final duplicate = container.listen(provider, (_, _) {});
    expect(api.calls, 2);
    api.pending['retry']!.complete([.25, .75]);
    expect(await container.read(provider.future), [.25, .75]);
    fresh.close();
    duplicate.close();
    await container.pump();
    expect(await container.read(provider.future), [.25, .75]);
    expect(api.calls, 2);
  });

  test('empty and null responses retry only after demand detaches', () async {
    for (final response in <List<double>?>[null, []]) {
      final api = SamplesApi();
      final container = ProviderContainer(
        overrides: [soundcloudApiProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);
      final provider = waveformSamplesProvider('empty');
      final demand = container.listen(provider, (_, _) {});
      api.pending['empty']!.complete(response);
      expect(await container.read(provider.future), isNull);
      await container.pump();
      expect(api.calls, 1);
      demand.close();
      await container.pump();
      api.pending['empty'] = Completer<List<double>?>();
      final fresh = container.listen(provider, (_, _) {});
      expect(api.calls, 2);
      api.pending['empty']!.complete([.5]);
      expect(await container.read(provider.future), [.5]);
      fresh.close();
    }
  });

  test('inflight URL remains deduplicated across listener gaps', () async {
    final api = SamplesApi();
    final container = ProviderContainer(
      overrides: [soundcloudApiProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    final provider = waveformSamplesProvider('pending');
    final first = container.listen(provider, (_, _) {});
    first.close();
    await container.pump();
    final fresh = container.listen(provider, (_, _) {});
    expect(api.calls, 1);
    api.pending['pending']!.complete([.8]);
    expect(await container.read(provider.future), [.8]);
    fresh.close();
    await container.pump();
    expect(await container.read(provider.future), [.8]);
    expect(api.calls, 1);
  });

  testWidgets('LiveWaveform rests while loading and falls back on errors', (
    tester,
  ) async {
    final api = SamplesApi();
    final container = ProviderContainer(
      overrides: [soundcloudApiProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    Future<void> show(String? url) => tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: LiveWaveform(waveformUrl: url, fallbackBars: const [.3, .4]),
        ),
      ),
    );
    List<double> bars() =>
        tester.widget<WaveformView>(find.byType(WaveformView)).bars;
    await show('old');
    expect(bars(), isEmpty);
    await show('current');
    api.pending['old']!.complete([1, 1]);
    await tester.pump();
    expect(bars(), isEmpty);
    api.pending['current']!.complete([.1, .9]);
    await tester.pump();
    expect(bars(), [.1, .9]);
    await show('error');
    api.pending['error']!.completeError(StateError('offline'));
    await tester.pump();
    expect(bars(), [.3, .4]);
    await show(null);
    expect(bars(), [.3, .4]);
    expect(tester.takeException(), isNull);
  });
}
