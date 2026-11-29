import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/xtream/hidden_words.dart';
import '../../data/xtream/xtream_account_store.dart';
import '../../data/xtream/xtream_client.dart';
import '../player/engine/playback_engine.dart';
import 'channel_checker.dart';
import 'hidden_words_controller.dart';
import 'xtream_controller.dart';
import '../../i18n/strings.g.dart';

/// What the category screen hands over: which category, and what is already
/// picked from it.
class ChannelPickerArgs {
  const ChannelPickerArgs({required this.name, required this.picked});

  final String name;
  final List<String> picked;
}

/// Pick a few channels from inside one live category.
///
/// A whole category is often more than anyone wants: "USA: News" is the right
/// category and nine of its channels are the wrong ones. This narrows it. It pops
/// a `List<String>` of stream ids to keep, or an empty list for "keep the whole
/// category"; backing out pops nothing and changes nothing. The category screen
/// holds the result and writes it when it is left, so nothing is written from
/// here.
///
/// Live only, because a live category holds a modest number of channels. A movie
/// category can hold thousands of titles and wants a different screen.
///
/// **The two choices are said out loud (2026-11-03).** "Whole category" was a
/// chip beside the search box that left the screen when pressed, and a count
/// such as "3 of 120" sat next to it; what the difference meant was nowhere.
/// It matters, because a narrowed category is a fixed list: a channel the
/// provider adds later does not appear until it is ticked here. So the screen
/// now opens on the two choices with that sentence under each, and the list
/// shows a whole category as everything ticked; unticking one there starts a
/// narrowed list from all the others, which is what someone doing it means.
/// The model is unchanged: an empty list is still the whole category.
///
/// **The two choices became one line (#48, 2026-11-28).** With Select all and
/// Clear beside the list they said nothing the ticks did not: "Only the ones
/// I tick, 25 of 25" was saved exactly as "Whole category", since every
/// channel ticked has always been stored as whole. What they were added for,
/// saying what happens to channels added later, is now one line above the
/// list that changes with the ticks, and the list gets the room back, which
/// matters most on a TV.
///
/// **Back keeps the choice (#48, 2026-11-28).** Backing out used to pop
/// nothing, so ticking three channels and pressing Back, which is what a
/// remote invites, threw the three away. Back now hands over the same result
/// as Done whenever something was changed; the category screen saves it as
/// it leaves (category_picker_screen.dart). Nothing ticked at all is still
/// not a result: it is not a way to say "drop this category", and treating it
/// as "keep the whole category" would be the opposite of what was done.
///
/// **Check channels (#48).** Plays each channel in turn, with the one being
/// tried shown small above the list, and marks which ones gave a picture; see
/// channel_checker.dart for how that respects §4's one connection.
///
/// **Looking at the results (#48, 2026-11-28).** Once anything has been
/// checked, *All / Working / Not working* above the list narrows it to one
/// kind of result, and Check then runs over what is shown, so a second look
/// at only the failures is one tap. Each row also has a play button that
/// opens the channel in the player, so a verdict can be confirmed by eye
/// rather than taken on trust. It is off while a check runs: the check holds
/// the line's one connection (§4), and the player would need it too.
class ChannelPickerScreen extends ConsumerStatefulWidget {
  const ChannelPickerScreen({
    super.key,
    required this.accountId,
    required this.categoryId,
    required this.args,
  });

  final String accountId;
  final String categoryId;
  final ChannelPickerArgs args;

  @override
  ConsumerState<ChannelPickerScreen> createState() =>
      _ChannelPickerScreenState();
}

class _ChannelPickerScreenState extends ConsumerState<ChannelPickerScreen> {
  final _search = TextEditingController();
  late Set<String> _picked = {...widget.args.picked};

  /// Keep the whole category: what an empty [ChannelPickerArgs.picked] meant
  /// all along, now a choice of its own on screen.
  late bool _whole = widget.args.picked.isEmpty;
  String _query = '';

  /// Whether anything was ticked, unticked or switched, so Back hands a result
  /// over only when there is one.
  bool _changed = false;

  /// The run in progress, and the engine whose picture is its preview. The
  /// engine is made on the first check and kept until the screen goes, so a
  /// second run does not pay for a new decoder.
  ChannelChecker? _checker;
  PlaybackEngine? _engine;
  XtreamChannel? _checking;
  int _checkingIndex = 0;
  int _checkingOf = 0;
  late final AppLifecycleListener _lifecycle;

  /// Which results the list shows. Offered once anything has been checked.
  _ResultFilter _filter = _ResultFilter.all;

  @override
  void initState() {
    super.initState();
    // Hidden means nobody is watching the preview, and §10's lifecycle rule
    // for live is to stop and release; a check holds the same connection.
    _lifecycle = AppLifecycleListener(onHide: _stopCheck);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _checker?.cancel();
    final engine = _engine;
    if (engine != null) {
      // Stop before dispose, as the player does on every exit: the
      // connection is released by the stop, and §4 has only one.
      unawaited(engine.stop().whenComplete(engine.dispose));
    }
    _search.dispose();
    super.dispose();
  }

  void _stopCheck() {
    _checker?.cancel();
  }

  Future<void> _check(
    XtreamAccount account,
    List<XtreamChannel> channels,
  ) async {
    if (_checker != null || channels.isEmpty) return;
    final client = await ref.read(xtreamClientProvider(account).future);
    final format = await ref.read(xtreamLiveFormatProvider(account).future);
    if (!mounted) return;
    final engine = _engine ??= ref.read(playbackEngineFactoryProvider)(
      EngineOutput.fast,
    );
    // Muted: forty channels of sound, a few seconds each, helps nobody.
    await engine.setVolume(0);
    if (!mounted) return;
    final checker = ChannelChecker(
      engine: engine,
      urlFor: (c) async => client.liveStreamUrl(c.streamId, ext: format),
    );
    final checks = ref.read(channelChecksProvider.notifier);
    setState(() {
      _checker = checker;
      _checkingOf = channels.length;
    });
    try {
      await checker.run(
        channels,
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

  ChannelCheck? _checkOf(XtreamChannel c) => ref.read(
    channelChecksProvider,
  )[ChannelChecks.keyOf(widget.accountId, c.streamId)];

  /// What Done, or Back after a change, hands over; null for no change.
  List<String>? _result(List<XtreamChannel>? all) {
    if (all == null) return null;
    if (_whole || all.every((c) => _picked.contains(c.streamId))) {
      return const [];
    }
    return _picked.isEmpty ? null : _picked.toList();
  }

  Widget _filterRow() {
    final f = RelayLayout.of(context);
    Widget chip(_ResultFilter value, String label) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: _Chip(
        label: label,
        on: _filter == value,
        onTap: () => setState(() => _filter = value),
      ),
    );
    return Padding(
      padding: RelayLayout.pagePadding(f).copyWith(top: 4, bottom: 4),
      child: Wrap(
        runSpacing: 8,
        children: [
          chip(_ResultFilter.all, tr.xtream.check.showAll),
          chip(_ResultFilter.working, tr.xtream.check.showWorking),
          chip(_ResultFilter.failed, tr.xtream.check.showFailed),
        ],
      ),
    );
  }

  /// The channel being tried, small, with where the run has got to.
  Widget _preview() {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final width = f == RelayFormFactor.tv ? 288.0 : 176.0;
    final engine = _engine;
    return Padding(
      padding: RelayLayout.pagePadding(f).copyWith(top: 4, bottom: 8),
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
                  style: TextStyle(
                    color: t.inkDim,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  XtreamAccount? get _account {
    for (final a in ref.read(xtreamAccountsProvider)) {
      if (a.id == widget.accountId) return a;
    }
    return null;
  }

  void _toggle(XtreamChannel c, List<XtreamChannel> all) => setState(() {
    _changed = true;
    if (_whole) {
      // Every channel was in; unticking one keeps the rest.
      _whole = false;
      _picked = {for (final x in all) x.streamId}..remove(c.streamId);
      return;
    }
    final next = {..._picked};
    if (!next.add(c.streamId)) next.remove(c.streamId);
    _picked = next;
  });

  /// Everything picked, or nothing, both mean the whole category. Picking every
  /// channel is stored as "whole" so that a channel the panel adds later is not
  /// silently left out.
  void _done(List<XtreamChannel> all) {
    _stopCheck();
    Navigator.of(context).pop<List<String>>(_result(all));
  }

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final account = _account;

    if (account == null) {
      return Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(backgroundColor: t.bg, foregroundColor: t.ink),
        body: Center(child: Text(tr.xtream.lineGone)),
      );
    }

    final channels = ref.watch(
      xtreamCategoryChannelsProvider((account, widget.categoryId)),
    );
    // Rebuild as results come in.
    ref.watch(channelChecksProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _stopCheck();
        final all = channels.value;
        Navigator.of(context).pop<List<String>>(
          _changed && all != null
              ? _result(
                  withoutHidden(
                    all,
                    HiddenWords(ref.read(hiddenWordsProvider)),
                  ),
                )
              : null,
        );
      },
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(
          backgroundColor: t.bg,
          surfaceTintColor: Colors.transparent,
          foregroundColor: t.ink,
          toolbarHeight: f == RelayFormFactor.tv ? 48 : null,
          title: Text(
            widget.args.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            TextButton(
              // With nothing picked there is nothing to keep, which is not what
              // anyone means; Select all is the way to ask for everything.
              onPressed: channels.value == null || (!_whole && _picked.isEmpty)
                  ? null
                  : () => _done(channels.value!),
              child: Text(
                tr.xtream.channels.done,
                style: TextStyle(
                  color: !_whole && _picked.isEmpty ? t.inkDim : t.accent,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: channels.when(
          loading: () =>
              Center(child: CircularProgressIndicator(color: t.accent)),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                '$e',
                textAlign: TextAlign.center,
                style: TextStyle(color: t.inkDim, height: 1.5),
              ),
            ),
          ),
          data: (everything) {
            // The ones hidden by the user's words are not offered, so the count
            // and "Select all" cover what Live TV would show.
            final all = withoutHidden(
              everything,
              HiddenWords(ref.watch(hiddenWordsProvider)),
            );
            final needle = _query.toLowerCase();
            final matching = _query.isEmpty
                ? all
                : [
                    for (final c in all)
                      if (c.name.toLowerCase().contains(needle)) c,
                  ];
            // Sorted by result only once a run is over: rows moving under a
            // remote's focus while it runs would lose the viewer's place.
            final sorted = _checker == null
                ? sortByHealth(matching, _checkOf)
                : matching;
            final anyChecked = all.any((c) => _checkOf(c) != null);
            final shown = !anyChecked || _filter == _ResultFilter.all
                ? sorted
                : [
                    for (final c in sorted)
                      if (_checkOf(c)?.works ==
                          (_filter == _ResultFilter.working))
                        c,
                  ];
            final working = [
              for (final c in all)
                if (_checkOf(c)?.works ?? false) c,
            ];
            // Every channel ticked is the whole category, however it got
            // there, which is how [_result] saves it.
            final allTicked =
                _whole || all.every((c) => _picked.contains(c.streamId));
            return Column(
              children: [
                // One line in place of the two choices that sat here from
                // 2026-11-03 to 2026-11-28 (see the class doc): what the ticks
                // mean for channels the provider adds later.
                Padding(
                  padding: RelayLayout.pagePadding(f)
                      .copyWith(top: 4, bottom: 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      allTicked
                          ? tr.xtream.channels.allTicked(n: all.length)
                          : tr.xtream.channels.someTicked(
                              picked: _picked.length,
                              total: all.length,
                            ),
                      style: TextStyle(
                        color: t.inkDim,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: RelayLayout.pagePadding(f)
                      .copyWith(top: 4, bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: RelayTypeOnSelect(
                          builder: (context, readOnly, onTap) => TextField(
                            readOnly: readOnly,
                            onTap: onTap,
                            controller: _search,
                            onChanged: (v) => setState(() => _query = v),
                            style: TextStyle(color: t.ink),
                            decoration: InputDecoration(
                              hintText: tr.xtream.channels.search,
                              hintStyle: TextStyle(color: t.inkDim),
                              prefixIcon: Icon(
                                Icons.search,
                                color: t.inkDim,
                                size: 19,
                              ),
                              filled: true,
                              fillColor: t.surface,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: t.line),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: t.line),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: t.accent),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: RelayLayout.pagePadding(f)
                      .copyWith(top: 0, bottom: 4),
                  child: Wrap(
                    // Wraps on a phone: with Check and Keep beside Select all and
                    // Clear the row is wider than a narrow screen.
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Chip(
                        label: _query.isEmpty
                            ? tr.xtream.picker.selectAll
                            : tr.xtream.channels.selectShown,
                        onTap: () => setState(() {
                          _picked = {
                            if (!_whole) ..._picked,
                            if (_whole)
                              for (final c in all) c.streamId,
                            for (final c in shown) c.streamId,
                          };
                          _whole = false;
                          _changed = true;
                        }),
                      ),
                      _Chip(
                        label: _query.isEmpty
                            ? tr.xtream.channels.clear
                            : tr.xtream.channels.clearShown,
                        onTap: () => setState(() {
                          final drop = {for (final c in shown) c.streamId};
                          final from = _whole
                              ? {for (final c in all) c.streamId}
                              : _picked;
                          _picked = from
                              .where((id) => !drop.contains(id))
                              .toSet();
                          _whole = false;
                          _changed = true;
                        }),
                      ),
                      // Checks what is shown, so a search narrows the run.
                      _Chip(
                        label: _checker != null
                            ? tr.xtream.check.stop
                            : tr.xtream.check.start(n: shown.length),
                        onTap: shown.isEmpty
                            ? null
                            : () => _checker != null
                                  ? _stopCheck()
                                  : unawaited(_check(account, shown)),
                      ),
                      if (_checker == null && working.isNotEmpty) ...[
                        _Chip(
                          label: tr.xtream.check.keepWorking(n: working.length),
                          onTap: () => setState(() {
                            _whole = false;
                            _changed = true;
                            _picked = {for (final c in working) c.streamId};
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
                if (anyChecked) _filterRow(),
                if (_checker != null) _preview(),
                Expanded(
                  child: shown.isEmpty
                      ? Center(
                          child: Text(
                            all.isEmpty
                                ? tr.xtream.channels.none
                                : tr.xtream.picker.noMatch(query: _query),
                            style: TextStyle(color: t.inkDim),
                          ),
                        )
                      : ListView.builder(
                          padding: RelayLayout.pagePadding(f)
                              .copyWith(top: 0, bottom: 28),
                          itemCount: shown.length,
                          itemBuilder: (context, i) {
                            final c = shown[i];
                            final on = _whole || _picked.contains(c.streamId);
                            final check = _checkOf(c);
                            // The toggle and the play button are siblings,
                            // as in the category list, so a remote reaches
                            // each on its own with Right.
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: RelayTappable(
                                      borderRadius: 10,
                                      onTap: () => _toggle(c, all),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              on
                                                  ? Icons.check_box
                                                  : Icons
                                                        .check_box_outline_blank,
                                              color: on ? t.accent : t.inkDim,
                                            ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Text(
                                                c.name,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: check?.works == false
                                                      ? t.inkDim
                                                      : t.ink,
                                                  fontSize:
                                                      RelayLayout.bodySize(f),
                                                ),
                                              ),
                                            ),
                                            if (identical(c, _checking))
                                              SizedBox.square(
                                                dimension: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: t.accent,
                                                    ),
                                              )
                                            else if (check != null)
                                              _Health(check: check),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  _PlayButton(
                                    name: c.name,
                                    onTap: _checker != null
                                        ? null
                                        : () => context.push(
                                            '/live/${account.id}/${c.streamId}',
                                            extra: c.name,
                                          ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A check's verdict at the end of a row.
///
/// Shape and words as well as colour: the theme has no green or red (eight
/// tokens, relay_tokens.dart), and colour alone would say nothing to someone
/// who cannot tell them apart. Working is the accent with a tick and how long
/// it took to tune; failed is dimmed with a cross and why.
class _Health extends StatelessWidget {
  const _Health({required this.check});

  final ChannelCheck check;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final works = check.works;
    final label = works
        ? tr.xtream.check.works(
            seconds: (check.startedIn!.inMilliseconds / 1000).toStringAsFixed(
              1,
            ),
          )
        : switch (check.failure!) {
            ChannelFailure.timeout => tr.xtream.check.noPicture,
            ChannelFailure.error => tr.xtream.check.failed,
            ChannelFailure.ended => tr.xtream.check.ended,
          };
    final color = works ? t.accent : t.inkDim;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          works ? Icons.check_circle : Icons.cancel_outlined,
          size: 18,
          color: color,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12.5,
            fontWeight: works ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

/// Which results the list shows.
enum _ResultFilter { all, working, failed }

/// Opens a channel in the player, to see for oneself what the check said.
/// Disabled (null [onTap]) while a check holds the connection.
class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.name, required this.onTap});

  final String name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final icon = Padding(
      padding: const EdgeInsets.all(10),
      child: Icon(
        Icons.play_circle_outline,
        color: onTap == null ? t.line : t.accent,
      ),
    );
    return Tooltip(
      message: tr.xtream.check.play(name: name),
      child: onTap == null
          ? Semantics(enabled: false, child: icon)
          : RelayTappable(borderRadius: 22, onTap: onTap!, child: icon),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.onTap, this.on = false});

  final String label;

  /// Drawn as selected: the result filter's current choice.
  final bool on;

  /// Null makes it a plain label: the "3 of 120" count.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final size = f == RelayFormFactor.tv ? 15.0 : 13.0;
    final body = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: on ? t.accent.withValues(alpha: 0.18) : t.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: on ? t.accent : t.line),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: onTap == null ? t.inkDim : t.ink,
          fontSize: size,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    if (onTap == null) return body;
    return Semantics(
      selected: on,
      child: RelayTappable(borderRadius: 20, onTap: onTap!, child: body),
    );
  }
}
