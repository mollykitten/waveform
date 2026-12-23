import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/soundcloud_auth.dart';
import '../storage/token_store.dart';
import 'listening_event.dart';
import 'listening_store_provider.dart';
import 'listening_tracker.dart';
import 'live_plays.dart';
import 'providers.dart';

export 'listening_store_provider.dart' show listeningStoreProvider;
export 'live_plays.dart';

/// Readiness gate only: the token itself never enters listening state or storage.
final listeningStoredAccountPresentProvider = FutureProvider<bool>((ref) async {
  return (await const TokenStore().read())?.isNotEmpty ?? false;
}, retry: (_, _) => null);

class _ObservedAuthenticated extends Notifier<bool> {
  @override
  bool build() {
    ref.listen(authControllerProvider, (_, next) {
      if (next.isAuthenticated) state = true;
    });
    return ref.read(authControllerProvider).isAuthenticated;
  }
}

final _observedAuthenticatedProvider =
    NotifierProvider<_ObservedAuthenticated, bool>(_ObservedAuthenticated.new);

/// Do not mistake auth's initial anonymous state for a restored account.
final listeningPartitionProvider = FutureProvider<String?>((ref) async {
  final authed =
      ref.watch(authControllerProvider.select((a) => a.accountKey)) != null;
  final restored = ref.watch(_observedAuthenticatedProvider);
  if (!authed) {
    if (restored) return 'anonymous';
    final stored = await ref.watch(
      listeningStoredAccountPresentProvider.future,
    );
    if (!ref.mounted || ref.read(authControllerProvider).isAuthenticated) {
      return null;
    }
    return stored ? null : 'anonymous';
  }
  final identity = await ref.watch(listeningIdentityProvider.future);
  if (!ref.mounted ||
      identity == 'anonymous' ||
      !validListeningIdentity(identity)) {
    return null;
  }
  return identity;
}, retry: (_, _) => null);

final livePlaysProvider = Provider<LivePlays>((ref) {
  final plays = LivePlays();
  ref.onDispose(plays.dispose);
  return plays;
});

/// The tracker's monotonic clock; null is the real one.
final listeningClockProvider = Provider<int Function()?>((ref) => null);

/// The player can record immediately without starting identity or network work.
final listeningTrackerProvider = Provider<ListeningTracker>((ref) {
  final store = ref.read(listeningStoreProvider);
  final live = ref.read(livePlaysProvider);
  var disposed = false;
  final tracker = ListeningTracker(
    monotonicMs: ref.read(listeningClockProvider),
    onListened: (sessionId, identity, trackId, startedAt) => live.add(
      sessionId: sessionId,
      identity: identity,
      trackId: trackId,
      startedAt: startedAt,
    ),
    onEvent: (event) {
      // The history must not keep what turned out not to play.
      if (!disposed && event.cause == ListeningTransitionCause.unplayable) {
        live.remove(event.sessionId);
      }
      unawaited(store.append(event));
    },
  );
  ref.onDispose(() {
    disposed = true;
    tracker.finish(ListeningTransitionCause.disposal);
  });
  return tracker;
});

/// AppShell-owned bootstrap. Attribution is cleared synchronously on auth change.
final listeningFeedbackProvider = Provider<void>((ref) {
  final tracker = ref.watch(listeningTrackerProvider);
  final store = ref.read(listeningStoreProvider);
  Timer? identityRetry;
  var retrySeconds = 1;
  ref.listen(authControllerProvider, (previous, next) {
    if (previous?.accountKey != next.accountKey) {
      identityRetry?.cancel();
      retrySeconds = 1;
      tracker.setIdentity(null);
    }
  });
  // Logging out drops that account's seen memory; switching accounts keeps
  // each one's file so A -> B -> A loses nothing. Lives here because
  // AppShell always reads this provider, unlike the recommendations screen.
  String? knownIdentity;
  ref.listen(listeningPartitionProvider, (_, next) {
    final identity = next.asData?.value;
    if (identity != null) {
      final was = knownIdentity;
      knownIdentity = identity == 'anonymous' ? null : identity;
      if (knownIdentity != null) {
        ref.read(seenStoreProvider).reopen(identity);
      }
      if (was != null && identity == 'anonymous') {
        unawaited(ref.read(seenStoreProvider).forget(was));
        unawaited(ref.read(coLikersStoreProvider).forget(was));
      }
    }
    tracker.setIdentity(
      next.isLoading || next.hasError ? null : next.asData?.value,
    );
    identityRetry?.cancel();
    if (next.isLoading) return;
    if (!next.hasError) {
      retrySeconds = 1;
      return;
    }
    final auth = ref.read(authControllerProvider);
    if (!auth.isAuthenticated) return;
    // Retry the upstream lookup: rebuilding the partition alone reuses its error.
    identityRetry = Timer(Duration(seconds: retrySeconds), () {
      if (!ref.mounted ||
          ref.read(authControllerProvider).accountKey != auth.accountKey) {
        return;
      }
      ref.invalidate(listeningIdentityProvider);
    });
    retrySeconds = (retrySeconds * 2).clamp(1, 30);
  }, fireImmediately: true);
  final lifecycle = AppLifecycleListener(
    onExitRequested: () async {
      tracker.finish(ListeningTransitionCause.stopped);
      await store.flush();
      return AppExitResponse.exit;
    },
    onDetach: () {
      tracker.finish(ListeningTransitionCause.disposal);
      unawaited(store.flush());
    },
  );
  ref.onDispose(() {
    identityRetry?.cancel();
    lifecycle.dispose();
    tracker.finish(ListeningTransitionCause.disposal);
    unawaited(store.flush());
  });
});
