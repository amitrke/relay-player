import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/xtream/xtream_client.dart';
import '../player/engine/playback_engine.dart';

/// Trying each channel of a category to see which ones play (#48).
///
/// A provider's "USA: News" can hold forty channels of which a dozen show
/// anything, and the only way to know is to play them. This does that for
/// the person: one channel at a time, each played until its picture has run
/// for [ChannelChecker.playFor], or given up on after
/// [ChannelChecker.timeout]. The picker colours and sorts the results and can
/// keep only the ones that worked.
///
/// **§4 is the design constraint, as it is for the player.** On a
/// `max_connections: 1` line there is one stream slot, so:
///
/// - **One channel at a time, stop before open, and a [gap] between.** The
///   same rule and the same reason as the player's zapping and live
///   reconnect (§10): the old connection is released and the panel given a
///   moment to notice before the next is asked for. Never open-then-stop.
/// - **A channel that never yields a frame releases the slot on [timeout].**
///   Which is most of what a dead channel does.
/// - **Nothing else may be playing.** The checker runs from Settings, where
///   the player is not, and the preview it shows *is* the probe, not a second
///   stream beside one. §4's "no preview-while-playing" is about two streams;
///   this is one.
/// - **It stops when the app is hidden** (the screen's job, as §10's lifecycle
///   table has live playback stop and release).
///
/// **"Works" means the position moved, and nothing less (§10).** The engine
/// contract is that the position advances only while frames are presented;
/// an open that was accepted, or a first frame and then a stall, is not a
/// working channel. The one known lie is the Android emulator, whose clock
/// runs over a black picture (CLAUDE.md), so results there say nothing.
///
/// **Not verified against a real panel.** Whether a run of quick opens on one
/// line trips a provider's abuse detection is unknown; [gap] is a guess in
/// the direction of caution. See MANUAL_TESTING.md.
enum ChannelHealth { working, failed }

/// Why a channel did not count as working.
enum ChannelFailure {
  /// No picture within [ChannelChecker.timeout]. The common case.
  timeout,

  /// The engine reported a fatal error.
  error,

  /// The stream ended (the panel closed it) before it had played for long.
  ended,
}

class ChannelCheck {
  const ChannelCheck.working(this.startedIn)
    : health = ChannelHealth.working,
      failure = null;

  const ChannelCheck.failed(ChannelFailure this.failure)
    : health = ChannelHealth.failed,
      startedIn = null;

  final ChannelHealth health;

  /// From asking to play to the picture having run for
  /// [ChannelChecker.playFor]: a rough "how quickly does it tune".
  final Duration? startedIn;
  final ChannelFailure? failure;

  bool get works => health == ChannelHealth.working;
}

/// Runs a check over a list of channels on one [engine].
///
/// The engine is the caller's, so the screen can show its picture as the
/// preview; this class stops it between channels and at the end but never
/// disposes it.
class ChannelChecker {
  ChannelChecker({
    required this.engine,
    required this.urlFor,
    this.playFor = const Duration(seconds: 2),
    this.timeout = const Duration(seconds: 12),
    this.gap = const Duration(milliseconds: 1500),
  });

  final PlaybackEngine engine;

  /// The stream address of a channel. Built at the last moment and never
  /// kept: it holds the line's password (§4, "These URLs never reach a
  /// screen or a log").
  final Future<String> Function(XtreamChannel channel) urlFor;

  /// How long the picture must run before a channel counts as working. Long
  /// enough to catch a stream that sends one frame and stalls, short enough
  /// that forty channels do not take all evening.
  final Duration playFor;

  /// Longer than the player's own first-open limit would suggest is needed,
  /// because a slow panel is not a dead channel, and shorter than the
  /// player's 15 s, because forty channels at 15 s each is ten minutes.
  final Duration timeout;

  /// Between one channel's stop and the next one's open (see the class doc).
  final Duration gap;

  bool _cancelled = false;
  Completer<ChannelCheck?>? _current;

  bool get cancelled => _cancelled;

  /// Stops the run. The channel being tried gets no result, and the engine is
  /// stopped, which is what releases the connection.
  void cancel() {
    _cancelled = true;
    final current = _current;
    if (current != null && !current.isCompleted) current.complete(null);
  }

  /// Checks [channels] in order. [onStart] fires as each one is opened, and
  /// [onResult] once it has a verdict. Returns when every channel has one, or
  /// on [cancel].
  Future<void> run(
    List<XtreamChannel> channels, {
    void Function(XtreamChannel channel, int index)? onStart,
    required void Function(XtreamChannel channel, ChannelCheck check) onResult,
  }) async {
    var first = true;
    try {
      for (final (i, channel) in channels.indexed) {
        if (_cancelled) break;
        // Stop before open, and wait, on every channel but the first.
        await engine.stop();
        if (!first) await Future<void>.delayed(gap);
        first = false;
        if (_cancelled) break;
        onStart?.call(channel, i);
        final check = await _checkOne(channel);
        if (check == null || _cancelled) break;
        onResult(channel, check);
      }
    } finally {
      await engine.stop();
    }
  }

  Future<ChannelCheck?> _checkOne(XtreamChannel channel) async {
    final done = Completer<ChannelCheck?>();
    _current = done;
    final clock = Stopwatch()..start();
    void finish(ChannelCheck check) {
      if (!done.isCompleted) done.complete(check);
    }

    final subs = <StreamSubscription<Object?>>[
      engine.positionStream.listen((p) {
        if (p >= playFor) finish(ChannelCheck.working(clock.elapsed));
      }),
      engine.errorStream.listen((e) {
        if (e.fatal) finish(const ChannelCheck.failed(ChannelFailure.error));
      }),
      engine.completedStream.listen(
        (_) => finish(const ChannelCheck.failed(ChannelFailure.ended)),
      ),
    ];
    final timer = Timer(
      timeout,
      () => finish(const ChannelCheck.failed(ChannelFailure.timeout)),
    );
    try {
      await engine.open(await urlFor(channel));
    } catch (_) {
      finish(const ChannelCheck.failed(ChannelFailure.error));
    }
    try {
      return await done.future;
    } finally {
      timer.cancel();
      for (final s in subs) {
        await s.cancel();
      }
    }
  }
}

/// What the checker found, by `accountId|streamId`, for the life of the
/// process. Kept above the screen so leaving the picker and coming back does
/// not throw a ten-minute run away; not written to disk, because a channel
/// that was dead this evening may well work tomorrow.
final channelChecksProvider =
    NotifierProvider<ChannelChecks, Map<String, ChannelCheck>>(
      ChannelChecks.new,
    );

class ChannelChecks extends Notifier<Map<String, ChannelCheck>> {
  @override
  Map<String, ChannelCheck> build() => const {};

  static String keyOf(String accountId, String streamId) =>
      '$accountId|$streamId';

  void record(String accountId, String streamId, ChannelCheck check) =>
      state = {...state, keyOf(accountId, streamId): check};
}

/// [channels] in the order the picker shows them after a check: the ones that
/// worked, then the ones not yet tried, then the ones that failed. Stable
/// within each, so the panel's own order survives.
List<XtreamChannel> sortByHealth(
  List<XtreamChannel> channels,
  ChannelCheck? Function(XtreamChannel) checkOf,
) {
  int rank(XtreamChannel c) => switch (checkOf(c)?.health) {
    ChannelHealth.working => 0,
    null => 1,
    ChannelHealth.failed => 2,
  };
  final indexed = [...channels.indexed];
  indexed.sort((a, b) {
    final r = rank(a.$2).compareTo(rank(b.$2));
    return r != 0 ? r : a.$1.compareTo(b.$1);
  });
  return [for (final (_, c) in indexed) c];
}

/// What "keep only the working channels" would do to a set of categories, from
/// the results the checker has so far (the group check, 2026-11-29).
///
/// A category is acted on only when **every** channel in it has a verdict.
/// One that was only half checked is left exactly as it is, because the
/// channels not tried yet are unknown, not failed, and removing them on a
/// guess is the one mistake this screen must not make. Of the categories that
/// are fully checked:
/// - all working: the category is kept whole, and any narrowing it had is
///   cleared, so a channel the provider adds later still appears;
/// - some working: narrowed to those, a fixed list (the picker says so);
/// - none working: the category is dropped. An empty narrowing would mean
///   "keep it whole", which is the opposite of what the check found.
class KeepWorkingPlan {
  const KeepWorkingPlan({
    this.picks = const {},
    this.whole = const {},
    this.dropped = const {},
    this.untouched = 0,
    this.kept = 0,
    this.removed = 0,
  });

  /// Category id to the stream ids to keep (a narrowed category).
  final Map<String, List<String>> picks;

  /// Categories that are kept whole: every channel works.
  final Set<String> whole;

  /// Categories to take out of the selection: nothing in them works.
  final Set<String> dropped;

  /// Categories with channels not checked yet, left as they were.
  final int untouched;

  /// Channels kept and removed across the categories acted on.
  final int kept;
  final int removed;

  bool get changesAnything => picks.isNotEmpty || dropped.isNotEmpty;
}

/// [KeepWorkingPlan] for [byCategory] (category id to its channels, hidden words
/// already applied) given [checkOf].
KeepWorkingPlan planKeepWorking(
  Map<String, List<XtreamChannel>> byCategory,
  ChannelCheck? Function(XtreamChannel) checkOf,
) {
  final picks = <String, List<String>>{};
  final whole = <String>{};
  final dropped = <String>{};
  var untouched = 0;
  var kept = 0;
  var removed = 0;
  for (final e in byCategory.entries) {
    final channels = e.value;
    // An empty category has nothing to check and nothing to keep or drop.
    if (channels.isEmpty) continue;
    if (channels.any((c) => checkOf(c) == null)) {
      untouched++;
      continue;
    }
    final ok = [
      for (final c in channels)
        if (checkOf(c)!.works) c.streamId,
    ];
    kept += ok.length;
    removed += channels.length - ok.length;
    if (ok.isEmpty) {
      dropped.add(e.key);
    } else if (ok.length == channels.length) {
      whole.add(e.key);
    } else {
      picks[e.key] = ok;
    }
  }
  return KeepWorkingPlan(
    picks: picks,
    whole: whole,
    dropped: dropped,
    untouched: untouched,
    kept: kept,
    removed: removed,
  );
}
