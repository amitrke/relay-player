import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_tokens.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/xtream/hidden_words.dart';
import '../../data/xtream/xtream_account_store.dart';
import '../../data/xtream/xtream_client.dart';
import '../player/engine/playback_engine.dart';
import 'channel_checker.dart';
import 'hidden_words_controller.dart';
import 'xtream_controller.dart';
import '../../i18n/strings.g.dart';

/// What the category screen hands over: the categories to check, in the order
/// to show them.
class GroupCheckArgs {
  const GroupCheckArgs({required this.categories});

  final List<XtreamCategory> categories;
}

/// Check every channel of the chosen categories in one run, then keep only the
/// ones that work (2026-11-29).
///
/// **Why this exists.** Checking was per category (channel_picker_screen.dart):
/// choosing "Canada" meant opening eight categories and pressing Check in each.
/// What someone wants after choosing a country is its working channels, so this
/// takes the categories the picker has ticked and runs the same
/// [ChannelChecker] over all of their channels, one after another.
///
/// **It reads channel lists, not the whole line.** Each category's list is
/// fetched on its own, one at a time, which is §4.1's rule (never the whole
/// line at once); the categories are ones the person ticked, so nothing is read
/// that they did not ask for. A category that cannot be read is skipped and
/// said so, with a button to read it again, since a panel that answers with a
/// gateway error for one call often answers the next.
///
/// **Same results as the per-category screen.** They are recorded in
/// [channelChecksProvider], so a category checked here shows its verdicts in
/// the channel picker, and the other way round. Pressing Start checks only the
/// channels with no verdict yet, which makes Stop then Resume cheap and means
/// a category already looked at by hand is not played again.
///
/// **§4's one connection is the constraint, as for the per-category check.**
/// The checker stops before it opens and leaves a gap; the run stops when the
/// app is hidden or the screen leaves. At 4 to 14 s a channel a country of a
/// hundred and fifty channels takes ten to thirty minutes: that is the reason
/// the intro says so, and why results are kept.
///
/// **Keep only the working channels** pops a [KeepWorkingPlan] and changes
/// nothing itself; the category screen applies it as it does the channel
/// picker's result, and writes it when it is left. See [planKeepWorking] for
/// what happens to a category that was not checked all the way through.
class GroupCheckScreen extends ConsumerStatefulWidget {
  const GroupCheckScreen({
    super.key,
    required this.accountId,
    required this.args,
  });

  final String accountId;
  final GroupCheckArgs args;

  @override
  ConsumerState<GroupCheckScreen> createState() => _GroupCheckScreenState();
}

class _GroupCheckScreenState extends ConsumerState<GroupCheckScreen> {
  /// Channels by category id, hidden words applied, as they were read.
  final Map<String, List<XtreamChannel>> _byCategory = {};
  final Set<String> _unread = {};
  bool _loading = true;
  int _loaded = 0;

  ChannelChecker? _checker;
  PlaybackEngine? _engine;
  XtreamChannel? _checking;
  int _checkingOf = 0;
  int _checkingIndex = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _stop);
    unawaited(_load());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _checker?.cancel();
    final engine = _engine;
    if (engine != null) {
      // Stop before dispose: the stop releases the line's one connection (§4).
      unawaited(engine.stop().whenComplete(engine.dispose));
    }
    super.dispose();
  }

  XtreamAccount? get _account {
    for (final a in ref.read(xtreamAccountsProvider)) {
      if (a.id == widget.accountId) return a;
    }
    return null;
  }

  void _stop() => _checker?.cancel();

  /// Reads each category's channels in turn, skipping those already read.
  Future<void> _load() async {
    final account = _account;
    if (account == null) return;
    final hidden = HiddenWords(ref.read(hiddenWordsProvider));
    setState(() {
      _loading = true;
      _unread.clear();
    });
    for (final category in widget.args.categories) {
      if (!mounted) return;
      if (_byCategory.containsKey(category.id)) continue;
      try {
        final channels = await ref.read(
          xtreamCategoryChannelsProvider((account, category.id)).future,
        );
        if (!mounted) return;
        setState(() {
          _byCategory[category.id] = withoutHidden(channels, hidden);
          _loaded++;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _unread.add(category.id);
          _loaded++;
        });
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  ChannelCheck? _checkOf(XtreamChannel c) => ref.read(
    channelChecksProvider,
  )[ChannelChecks.keyOf(widget.accountId, c.streamId)];

  List<XtreamChannel> get _all => [
    for (final category in widget.args.categories)
      ...?_byCategory[category.id],
  ];

  /// Channels with no verdict yet, in the order shown.
  List<XtreamChannel> get _pending => [
    for (final c in _all)
      if (_checkOf(c) == null) c,
  ];

  Future<void> _start() async {
    final account = _account;
    final pending = _pending;
    if (account == null || _checker != null || pending.isEmpty) return;
    final client = await ref.read(xtreamClientProvider(account).future);
    final format = await ref.read(xtreamLiveFormatProvider(account).future);
    if (!mounted) return;
    final engine = _engine ??= ref.read(playbackEngineFactoryProvider)(
      EngineOutput.fast,
    );
    await engine.setVolume(0);
    if (!mounted) return;
    final checker = ChannelChecker(
      engine: engine,
      urlFor: (c) async => client.liveStreamUrl(c.streamId, ext: format),
    );
    final checks = ref.read(channelChecksProvider.notifier);
    setState(() {
      _checker = checker;
      _checkingOf = pending.length;
      _checkingIndex = 0;
    });
    try {
      await checker.run(
        pending,
        onStart: (c, i) {
          if (mounted) {
            setState(() {
              _checking = c;
              _checkingIndex = i;
            });
          }
        },
        onResult: (c, check) => checks.record(account.id, c.streamId, check),
      );
    } finally {
      if (mounted) {
        setState(() {
          _checker = null;
          _checking = null;
        });
      }
    }
  }

  Future<void> _keepWorking(KeepWorkingPlan plan) async {
    final t = RelayTheme.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          tr.xtream.groupCheck.confirmTitle,
          style: TextStyle(
            color: t.ink,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          tr.xtream.groupCheck.confirmBody(
            kept: plan.kept,
            removed: plan.removed,
            dropped: plan.dropped.length,
          ),
          style: TextStyle(color: t.inkDim, fontSize: 14, height: 1.55),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(foregroundColor: t.inkDim),
            child: Text(tr.xtream.groupCheck.cancel),
          ),
          // Initial focus on the safe answer, as the other confirmations here.
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: t.accent,
              foregroundColor: t.accentInk,
            ),
            child: Text(tr.xtream.groupCheck.confirm),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _stop();
    Navigator.of(context).pop<KeepWorkingPlan>(plan);
  }

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    // Rebuild as results come in.
    ref.watch(channelChecksProvider);

    final categories = widget.args.categories;
    final all = _all;
    final pending = _pending;
    final running = _checker != null;
    final plan = planKeepWorking(_byCategory, _checkOf);
    final minutes = (all.length * 8 / 60).ceil().clamp(1, 999);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _stop();
      },
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(
          backgroundColor: t.bg,
          surfaceTintColor: Colors.transparent,
          foregroundColor: t.ink,
          toolbarHeight: f == RelayFormFactor.tv ? 48 : null,
          title: Text(tr.xtream.groupCheck.title),
        ),
        body: categories.isEmpty
            ? Center(
                child: Text(
                  tr.xtream.groupCheck.nothing,
                  style: TextStyle(color: t.inkDim),
                ),
              )
            : ListView(
                padding: RelayLayout.pagePadding(f).copyWith(top: 4, bottom: 28),
                children: [
                  if (_loading)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: t.accent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              tr.xtream.groupCheck.loading(
                                n: (_loaded + 1).clamp(1, categories.length),
                                total: categories.length,
                              ),
                              style: TextStyle(color: t.ink, fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Text(
                      tr.xtream.groupCheck.intro(
                        n: all.length,
                        m: _byCategory.length,
                        minutes: minutes,
                      ),
                      style: TextStyle(
                        color: t.inkDim,
                        fontSize: 13.5,
                        height: 1.5,
                      ),
                    ),
                  if (_unread.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr.xtream.groupCheck.loadFailed(n: _unread.length),
                            style: TextStyle(color: t.inkDim, fontSize: 13),
                          ),
                        ),
                        if (!_loading)
                          RelayTextButton(
                            label: tr.xtream.groupCheck.retry,
                            onPressed: () {
                              _loaded = _byCategory.length;
                              unawaited(_load());
                            },
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (running)
                        RelayButton(
                          label: tr.xtream.check.stop,
                          onPressed: _stop,
                        )
                      else
                        RelayButton(
                          label: all.isNotEmpty && pending.length < all.length
                              ? (pending.isEmpty
                                    ? tr.xtream.groupCheck.start
                                    : tr.xtream.groupCheck.resume(
                                        n: pending.length,
                                      ))
                              : tr.xtream.groupCheck.start,
                          onPressed: _loading || pending.isEmpty
                              ? null
                              : () => unawaited(_start()),
                        ),
                      RelayButton(
                        label: tr.xtream.groupCheck.keep,
                        onPressed: running || !plan.changesAnything
                            ? null
                            : () => unawaited(_keepWorking(plan)),
                      ),
                    ],
                  ),
                  if (!_loading && all.isNotEmpty && pending.isEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      tr.xtream.groupCheck.allDone,
                      style: TextStyle(color: t.ink, fontSize: 13.5),
                    ),
                  ],
                  if (running) _preview(t, f),
                  const SizedBox(height: 14),
                  for (final category in categories)
                    _categoryRow(t, f, category),
                ],
              ),
      ),
    );
  }

  Widget _preview(RelayTokens t, RelayFormFactor f) {
    final width = f == RelayFormFactor.tv ? 288.0 : 176.0;
    final engine = _engine;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: width,
              height: width * 9 / 16,
              color: t.stage,
              child: engine?.buildView(subtitleScale: 1),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr.xtream.check.progress(
                    n: _checkingIndex + 1,
                    total: _checkingOf,
                  ),
                  style: TextStyle(
                    color: t.ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_checking != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _checking!.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.ink, fontSize: 13.5),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  tr.xtream.check.note,
                  style: TextStyle(color: t.inkDim, fontSize: 12.5, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryRow(RelayTokens t, RelayFormFactor f, XtreamCategory c) {
    final channels = _byCategory[c.id];
    final String detail;
    if (channels == null) {
      detail = _unread.contains(c.id) ? '' : '...';
    } else {
      var ok = 0;
      var bad = 0;
      for (final ch in channels) {
        final check = _checkOf(ch);
        if (check == null) continue;
        check.works ? ok++ : bad++;
      }
      detail = tr.xtream.groupCheck.row(
        ok: ok,
        bad: bad,
        left: channels.length - ok - bad,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              c.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: t.ink, fontSize: RelayLayout.bodySize(f)),
            ),
          ),
          const SizedBox(width: 12),
          Text(detail, style: TextStyle(color: t.inkDim, fontSize: 13)),
        ],
      ),
    );
  }
}
