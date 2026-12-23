import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/recommendations/listening_event.dart';
import '../../core/recommendations/listening_store_provider.dart';
import '../../core/recommendations/models.dart';
import '../../core/recommendations/providers.dart';
import '../../shared/ui/ui.dart';

typedef SourceTally = ({int listened, int skipped});

/// Local listening facts of my wave tracks, tallied per source: a listen is
/// positive evidence, a skip negative; neutral transitions are not counted.
final waveSourceSummaryProvider =
    FutureProvider.autoDispose<Map<WaveSource, SourceTally>>((ref) async {
      final identity = await ref.watch(listeningIdentityProvider.future);
      if (identity == 'anonymous') return const {};
      final tally = <WaveSource, SourceTally>{};
      for (final event
          in await ref.watch(listeningStoreProvider).read(identity)) {
        final source = event.source;
        if (source == null) continue;
        final now = tally[source] ?? (listened: 0, skipped: 0);
        tally[source] = switch (event.evidence) {
          ListeningEvidence.positive => (
            listened: now.listened + 1,
            skipped: now.skipped,
          ),
          ListeningEvidence.negative => (
            listened: now.listened,
            skipped: now.skipped + 1,
          ),
          ListeningEvidence.neutral => now,
        };
      }
      return tally;
    });

/// How the tracks of each source of my wave went down; hidden until my wave has
/// produced any facts.
class WaveSourceSummary extends ConsumerWidget {
  const WaveSourceSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tally = ref.watch(waveSourceSummaryProvider).value ?? const {};
    if (tally.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'My wave'),
        const SizedBox(height: WaveShape.headerGap),
        for (final MapEntry(key: source, value: count) in tally.entries)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Row(
              spacing: 12,
              children: [
                Expanded(child: Text(_label(source), style: context.type.body)),
                Text(
                  '${count.listened} listened, ${count.skipped} skipped',
                  style: context.type.numbers,
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _label(WaveSource source) => switch (source) {
    WaveSource.related => 'Related tracks',
    WaveSource.stream => 'Your stream',
    WaveSource.coLikers => 'People with similar likes',
  };
}
