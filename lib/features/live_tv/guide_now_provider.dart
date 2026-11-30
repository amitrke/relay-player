import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/guide/guide_now.dart';
import '../whats_on/guide_store.dart';

/// How long Live TV waits, with rows on screen, before it reads the guide.
/// Long enough that opening the tab, loading the list and starting a channel
/// never share the moment with a file scan; short enough to feel like part of
/// the page. Overridden in tests.
final guideNowDelayProvider = Provider<Duration>((ref) => const Duration(seconds: 3));

/// What is on now, for the channel rows of Live TV (§21.6, "What is playing").
///
/// **Lazy in every way it can be**, so that Live TV works exactly as before
/// whether or not this ever finishes:
/// - Nothing happens until a row asks, and only after the rows have stayed on
///   screen for [guideNowDelayProvider]. Leaving the tab first cancels it.
/// - It uses **only a guide that is already on the device**. It never downloads
///   one: a file of tens of megabytes is not something opening a channel list
///   should cost, least of all on mobile data. The guide arrives when What's on
///   fetches it, and from then on this reads the same copy.
/// - The scan runs in its own isolate ([guideIndexFromFile]), one file at a
///   time, so the UI thread does none of the parsing.
/// - A failure is silent: no guide, an unreadable file or an empty result all
///   mean no line under any channel, never an error on the list.
/// - The result is kept for [guideNowKeep] and then dropped, so a long session
///   neither holds it for ever nor reads the file on every visit.
final guideNowIndexProvider = FutureProvider.autoDispose<GuideIndexSet?>((
  ref,
) async {
  final urls = await ref.watch(guideUrlsProvider.future);
  if (urls.isEmpty) return null;

  // A timer that is cancelled with the provider, not a Future.delayed: leaving
  // the tab before the delay is up must leave nothing pending, and the read
  // below never starts.
  var alive = true;
  final waited = Completer<void>();
  final wait = Timer(ref.read(guideNowDelayProvider), waited.complete);
  ref.onDispose(() {
    alive = false;
    wait.cancel();
  });
  await waited.future;
  if (!alive) return null;

  final files = await cachedGuideFiles(urls);
  if (files.isEmpty || !alive) return null;

  final now = DateTime.now();
  final indexes = <GuideIndex>[];
  for (final file in files) {
    try {
      indexes.add(await guideIndexFromFile(file.path, now));
    } catch (_) {
      // An unreadable guide is skipped; the others still answer.
    }
    if (!alive) return null;
  }
  if (indexes.isEmpty) return null;

  final link = ref.keepAlive();
  final timer = Timer(guideNowKeep, link.close);
  ref.onDispose(timer.cancel);
  return GuideIndexSet(indexes);
});

/// How long a read guide is kept before the next visit reads it again.
const guideNowKeep = Duration(minutes: 30);
