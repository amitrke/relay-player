import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/guide/guide_now.dart';
import '../../data/guide/xmltv_guide.dart' show isPlaceholderTitle;
import '../../data/xtream/xtream_account_store.dart';
import '../../data/xtream/xtream_client.dart';
import '../advanced_sources/xtream_controller.dart';

/// The panel's own guide, for Live TV rows, the channel guide, the guide grid
/// and catch-up (architecture.md §5, "A panel with its own guide",
/// 2026-12-08).
///
/// Most panels have none (§5: Phase 0's answered empty for every channel), so
/// the shape of this file is about not asking: a guide call per row on a
/// panel with no guide would be hundreds of requests for nothing, on a line
/// that may allow one connection (§4). Hence, in order:
///
/// 1. **Detection, per account** ([panelGuideAvailableProvider]): a few tagged
///    channels are asked once; one answer with listings is enough. A "no" is
///    held for the session, and both answers are asked again after
///    [panelGuideRecheck].
/// 2. **Only tagged channels are asked.** A channel with no `epg_channel_id`
///    answered `{"epg_listings":[]}` on the panel measured, so asking is a
///    wasted call. That is one panel's behaviour, taken as the rule because
///    the cost of being wrong is a missing line, not a wrong one.
/// 3. **Two at a time** ([_limiter]), and only for a row that has stayed on
///    screen for [panelGuideDelayProvider]: a fast scroll asks nothing.
/// 4. **Held until the programme on now ends**, at most [panelGuideKeep].
///
/// Whether a guide call counts against a one-stream line is still not
/// settled (PHASE0_FINDINGS.md, Q8): with the line's one stream held by the
/// app, guide calls answered while a second stream was refused, which is good
/// evidence that they do not, but whether they ever disturb the stream that
/// is playing has not been watched for.
///
/// Every failure is silent: no guide is a normal state, never an error.

/// How long a row must stay built before it asks. Overridden in tests.
final panelGuideDelayProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 800),
);

/// How long a channel's answer is kept at most.
const panelGuideKeep = Duration(minutes: 30);

/// How long a detection answer stands before it is asked again.
const panelGuideRecheck = Duration(hours: 12);

/// How many tagged channels detection asks before it says "no guide".
const panelGuideProbes = 5;

/// At most two guide calls in flight, for the whole app.
final _limiter = _Limiter(2);

class _Limiter {
  _Limiter(this.max);

  final int max;
  int _running = 0;
  final _waiting = <Completer<void>>[];

  Future<T> run<T>(Future<T> Function() task) async {
    if (_running >= max) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    _running++;
    try {
      return await task();
    } finally {
      _running--;
      if (_waiting.isNotEmpty) _waiting.removeAt(0).complete();
    }
  }
}

/// Whether [account]'s panel has a guide at all. Never throws.
final panelGuideAvailableProvider =
    FutureProvider.family<bool, XtreamAccount>((ref, account) async {
      final timer = Timer(panelGuideRecheck, ref.invalidateSelf);
      ref.onDispose(timer.cancel);
      try {
        final channels = await ref.watch(
          xtreamChannelsProvider(account).future,
        );
        final tagged = [
          for (final c in channels)
            if (c.epgChannelId != null) c,
        ];
        if (tagged.isEmpty) return false;
        final client = await ref.watch(xtreamClientProvider(account).future);
        // Spread over the list rather than its first few: one category of
        // event channels with ids and no listings would otherwise decide it.
        final step = (tagged.length / panelGuideProbes).ceil().clamp(1, 1 << 30);
        for (var i = 0; i < tagged.length; i += step) {
          final list = await _limiter.run(
            () => client.shortEpg(tagged[i].streamId, limit: 1),
          );
          if (list.isNotEmpty) return true;
        }
        return false;
      } catch (_) {
        return false;
      }
    });

/// Key for one channel's short guide: account, stream id, and how many
/// programmes from now (3 for a row, more for the grid).
typedef PanelGuideKey = ({XtreamAccount account, String streamId, int limit});

/// What is on one channel from now, from the panel's guide; empty when there
/// is none. Lazy and cached as described in the file doc. Never throws.
final panelShortEpgProvider = FutureProvider.autoDispose
    .family<List<XtreamProgramme>, PanelGuideKey>((ref, key) async {
      // A cancellable wait, so a row scrolled past before it is up asks
      // nothing (the same pattern as guideNowIndexProvider).
      var alive = true;
      final waited = Completer<void>();
      final wait = Timer(ref.read(panelGuideDelayProvider), waited.complete);
      ref.onDispose(() {
        alive = false;
        wait.cancel();
      });
      await waited.future;
      if (!alive) return const [];

      if (!await ref.read(panelGuideAvailableProvider(key.account).future)) {
        return const [];
      }
      if (!alive) return const [];
      List<XtreamProgramme> list;
      try {
        final client = await ref.read(
          xtreamClientProvider(key.account).future,
        );
        if (!alive) return const [];
        list = await _limiter.run(
          () => client.shortEpg(key.streamId, limit: key.limit),
        );
      } catch (_) {
        return const [];
      }

      // Held until the programme on now ends, so the line moves on when the
      // schedule does, and never longer than panelGuideKeep.
      final now = DateTime.now().toUtc();
      final ends = list
          .map((p) => p.stop)
          .where((t) => t.isAfter(now))
          .fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);
      var keep = ends == null ? panelGuideKeep : ends.difference(now);
      if (keep > panelGuideKeep) keep = panelGuideKeep;
      if (keep < const Duration(minutes: 1)) keep = const Duration(minutes: 1);
      final link = ref.keepAlive();
      final timer = Timer(keep, link.close);
      ref.onDispose(timer.cancel);
      return list;
    });

/// One channel's whole guide (past and future, with catch-up marks), for the
/// channel guide screen. Asked only for the channel the person opened.
final panelFullEpgProvider = FutureProvider.autoDispose
    .family<List<XtreamProgramme>, ({XtreamAccount account, String streamId})>(
      (ref, key) async {
        final client = await ref.watch(
          xtreamClientProvider(key.account).future,
        );
        return _limiter.run(() => client.fullEpg(key.streamId));
      },
    );

/// The programme on now on [list] at [at], placeholders skipped, as the row's
/// [GuideNow]. Null when nothing real is on.
GuideNow? panelNowOf(List<XtreamProgramme> list, DateTime at) {
  for (final p in list) {
    if (p.start.isAfter(at) || !p.stop.isAfter(at)) continue;
    if (isPlaceholderTitle(p.title)) return null;
    return GuideNow(title: p.title, start: p.start, stop: p.stop);
  }
  return null;
}
