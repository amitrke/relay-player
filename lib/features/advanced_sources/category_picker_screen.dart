import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_tokens.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/xtream/category_facets.dart';
import '../../data/xtream/category_groups.dart';
import '../../data/xtream/category_language.dart';
import '../../data/xtream/hidden_words.dart';
import '../../data/xtream/xtream_account_store.dart';
import '../../data/xtream/xtream_client.dart';
import 'channel_checker.dart';
import 'channel_picker_screen.dart';
import 'group_check_screen.dart';
import '../settings/settings_controller.dart';
import 'hidden_words_controller.dart';
import 'hidden_words_sheet.dart';
import 'setup_steps.dart';
import 'xtream_controller.dart';
import '../../i18n/strings.g.dart';

/// §4.1 — choose which categories to keep, before any stream list is fetched.
///
/// The ordering is the whole point: categories are small, stream lists are not
/// (Phase 0 measured 5.3 MB live / 26.2 MB VOD on a real panel). Selecting here
/// means the bulk is never transferred, so the saving is bandwidth and memory,
/// not just storage.
///
/// Selection is **opt-in**. With 706 categories on a real panel, defaulting to
/// everything would download the exact payload this design exists to avoid —
/// and would open on a screen full of brand-named categories, which §1.6 calls
/// out as a store-screenshot hazard.
///
/// **Browsed by group, not as one list.** Until 2026-10-09 this was a flat list
/// of every category with a text box above it. On a TV that was three visible
/// rows of 466 and a keyboard to get anywhere. It now opens on a short list of
/// groups, found from the names (see [groupCategories]), each of which opens to
/// its own categories, with a switch to show only what is already chosen. Typing
/// a search still works across everything.
///
/// **It opens on "What do you watch?" (2026-11-03).** Chips for countries and
/// languages, and for live channels kinds of channel, set the selection in a
/// few taps ([categoriesForFacets]); the group list above is still all here,
/// one press away as Fine-tune. Until then setting up a subscription ended
/// on hundreds of categories with Pattern and Hide words beside them, which is
/// where it read as a tool for experts. The chips are a bulk selector in the
/// §4.1 sense: they set ticks the person can see and change, nothing is
/// chosen until one is tapped, and leaving the screen is what commits. They open
/// first in setup and when nothing is chosen yet; someone coming back to
/// adjust a choice they made by hand lands on the list, as before.
///
/// **Saved on the way out, not by a Save button (#48, 2026-11-28).** Until
/// then nothing was written until Save, and leaving any other way (Back, the
/// remote's Back, Home) silently threw the choice away: someone tidying their
/// channels reasonably took the ticks for the choice itself. Now the choice
/// is written when the screen goes, however it goes, and when the app is
/// hidden while it is open; the button says Done and only leaves.
///
/// Why on the way out and not on every tap: each save makes a new account,
/// and Live TV refetches the chosen categories' channels for a new account
/// (xtream_controller.dart). A tap-by-tap save would have the Live TV tab,
/// still alive under Settings, ask the panel for every chosen category on
/// every tick. One write per visit costs what Save always did. The price is
/// that there is no longer a way to back out of a change except by undoing
/// it, which the issue asked for.
///
/// **Search can look for channels, not only categories (#48).** For live,
/// a second chip under the search box switches it to channel names across
/// every category the hidden words leave in, and ticking a channel keeps it
/// as the channel picker would. It is the one place the app fetches every
/// channel on the line at once; see [XtreamClient.allLiveStreams].
class CategoryPickerScreen extends ConsumerStatefulWidget {
  const CategoryPickerScreen({
    super.key,
    required this.accountId,
    required this.catalogue,
    this.setup = false,
  });

  final String accountId;
  final XtreamCatalogue catalogue;

  /// Step 3 of setting up a subscription ([SetupSteps]): opens on "What do
  /// you watch?" whatever is already chosen, and Continue goes on to the review.
  final bool setup;

  @override
  ConsumerState<CategoryPickerScreen> createState() =>
      _CategoryPickerScreenState();
}

class _CategoryPickerScreenState extends ConsumerState<CategoryPickerScreen> {
  final _search = TextEditingController();
  final _pattern = TextEditingController();
  final _scroll = ScrollController();

  Set<String>? _selected;

  /// Channels kept from a live category, by category id; see
  /// [XtreamAccount.liveChannelPicks]. Held here until the screen is left, like
  /// the selection.
  Map<String, List<String>>? _picks;
  String _query = '';
  String? _patternError;

  /// The group being looked into, or null on the list of groups.
  CategoryGroup? _open;
  bool _selectedOnly = false;
  bool _showPattern = false;

  /// Reveal the categories the hidden words would leave out.
  bool _showHidden = false;

  /// Said once after adding a word, when it un-ticked something.
  String? _note;

  /// On the group list (and everything under it) rather than the chips.
  late bool _fineTune;

  /// Whether the screen opened on the chips, so Back from Fine-tune goes back
  /// to them rather than leaving.
  late final bool _chipsFirst;

  /// The chips that are on. Region and kind codes from category_facets.dart.
  final Set<String> _regions = {};
  final Set<String> _kinds = {};
  bool _allRegions = false;
  bool _allLanguages = false;

  /// Set when the selection is changed by hand in Fine-tune, so a chip tapped
  /// afterwards asks before replacing it.
  bool _handEdited = false;

  /// The chips have been set from the selection already chosen (see
  /// [_seedFacets]).
  bool _facetsSeeded = false;

  /// Something has changed since the last write. Set by every change to
  /// [_selected] or [_picks]; cleared by [_persist].
  bool _dirty = false;

  /// Search channel names instead of category names (live only).
  bool _channelSearch = false;

  /// The account as the screen opened, for the providers this screen watches.
  /// [XtreamAccount] has no value equality, so after a save the fresh one is
  /// a different key, and watching by it would refetch the category list
  /// (and on a channel search, every channel on the line) mid-screen.
  XtreamAccount? _opened;

  /// What [_persist] writes on top of; the last account it wrote, after the
  /// first. Held, with the notifier, so a write from [dispose] needs no
  /// `ref`, which is not usable by then.
  XtreamAccount? _base;
  late final XtreamAccountsController _accounts;

  /// The category list as last shown, for the order and names a write keeps.
  List<XtreamCategory>? _lastList;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _accounts = ref.read(xtreamAccountsProvider.notifier);
    _opened = _base = _account;
    final chosen = _account?.categoriesFor(widget.catalogue) ?? const [];
    _chipsFirst = widget.setup || chosen.isEmpty;
    _fineTune = !_chipsFirst;
    // Hidden can be the last thing that happens before the system ends the
    // process, so it is a way out of the screen too.
    _lifecycle = AppLifecycleListener(onHide: () => unawaited(_persist()));
  }

  // Grouping is not free on hundreds of names, so it is done once per list.
  List<XtreamCategory>? _groupedFrom;
  String _groupedWords = '';
  bool _groupedShowing = false;
  List<CategoryGroup> _groups = const [];

  @override
  void dispose() {
    _lifecycle.dispose();
    // The way out that is not a pop (setup's replacement, a route reset).
    // Deferred past the teardown: a provider may not change while the tree
    // is being built or unmounted, and the write ends in one. A pop has
    // already written by now, so this usually finds nothing to do.
    //
    // Logged rather than thrown if it fails: nothing is left on screen to
    // say so, and the one case seen is the whole provider scope going at
    // once (a test's teardown, an app being torn down), where there is
    // nowhere left to write to anyway.
    scheduleMicrotask(
      () => _persist().catchError(
        (Object e) => debugPrint('Category picker: last write failed: $e'),
      ),
    );
    _search.dispose();
    _pattern.dispose();
    _scroll.dispose();
    super.dispose();
  }

  XtreamAccount? get _account {
    for (final account in ref.read(xtreamAccountsProvider)) {
      if (account.id == widget.accountId) return account;
    }
    return null;
  }

  List<CategoryGroup> _groupsOf(
    List<XtreamCategory> all,
    List<XtreamCategory> visible,
    String wordsKey,
  ) {
    if (!identical(_groupedFrom, all) ||
        _groupedWords != wordsKey ||
        _groupedShowing != _showHidden) {
      _groupedFrom = all;
      _groupedWords = wordsKey;
      _groupedShowing = _showHidden;
      _groups = groupCategories(visible);
    }
    return _groups;
  }

  /// Applies [_pattern] to the selection rather than replacing it (§4.1): a
  /// bulk selector acts on what is already chosen, and the user sees the
  /// resulting checkboxes before committing.
  void _applyPattern(List<XtreamCategory> categories, {required bool select}) {
    final raw = _pattern.text.trim();
    if (raw.isEmpty) return;

    bool Function(String) matches;
    try {
      final regex = RegExp(raw, caseSensitive: false);
      matches = (name) => regex.hasMatch(name);
    } on FormatException {
      // An invalid pattern must never fail anything — it matches nothing and
      // says so (§4.1).
      final lower = raw.toLowerCase();
      matches = (name) => name.toLowerCase().contains(lower);
    }

    final next = {..._current};
    var hits = 0;
    for (final category in categories) {
      if (!matches(category.name)) continue;
      hits++;
      if (select) {
        next.add(category.id);
      } else {
        next.remove(category.id);
      }
    }
    setState(() {
      _selected = next;
      _handEdited = true;
      _dirty = true;
      _patternError = hits == 0 ? tr.xtream.picker.patternNone : null;
    });
  }

  Set<String> get _current =>
      _selected ?? {...?_account?.categoriesFor(widget.catalogue)};

  Map<String, List<String>> get _currentPicks =>
      _picks ?? {...?_account?.liveChannelPicks};

  bool get _isLive => widget.catalogue == XtreamCatalogue.live;

  /// Opens the channels of [category]. Picking any chooses the category as well:
  /// asking for three of its channels is asking for it. Every channel ticked in
  /// the picker comes back as an empty list and clears the narrowing.
  Future<void> _pickChannels(XtreamCategory category) async {
    final account = _account;
    if (account == null) return;
    final result = await context.push<List<String>>(
      '/advanced/xtream/${account.id}/channels/${category.id}',
      extra: ChannelPickerArgs(
        name: category.name,
        picked: _currentPicks[category.id] ?? const [],
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      final picks = {..._currentPicks};
      if (result.isEmpty) {
        picks.remove(category.id);
      } else {
        picks[category.id] = result;
      }
      _picks = picks;
      _selected = {..._current, category.id};
      _handEdited = true;
      _dirty = true;
    });
  }

  void _toggle(XtreamCategory category) => setState(() {
    final next = {..._current};
    if (!next.add(category.id)) next.remove(category.id);
    _selected = next;
    _handEdited = true;
    _dirty = true;
  });

  void _setAll(Iterable<XtreamCategory> categories, {required bool on}) =>
      setState(() {
        final next = {..._current};
        for (final c in categories) {
          if (on) {
            next.add(c.id);
          } else {
            next.remove(c.id);
          }
        }
        _selected = next;
        _handEdited = true;
        _dirty = true;
      });

  /// Switches the chips on for the places whose categories are *all* chosen, so
  /// someone coming back to a choice made earlier (USA, Canada and India, say)
  /// sees those chips on rather than a screen that looks untouched, and can add
  /// a country with one tap. Until 2026-11-29 the chips were reachable only on
  /// the way in, and a returning person got the list alone.
  ///
  /// Whether the selection is exactly what those chips reach decides if the
  /// next chip asks before replacing it: a category ticked on its own, or a
  /// place only partly chosen, is not something a chip can stand for, and
  /// replacing it silently would be the surprise [_confirmReplace] exists to
  /// prevent. Only when no chip is on yet, so a person's own chips are never
  /// overwritten by a guess.
  void _seedFacets(List<XtreamCategory> visible) {
    if (_regions.isNotEmpty || _kinds.isNotEmpty) return;
    if (_facetsSeeded && !_handEdited) return;
    _facetsSeeded = true;
    final chosen = _current;
    if (chosen.isEmpty) return;
    final mine = ref.read(viewingLanguagesProvider);
    final byRegion = <String, List<XtreamCategory>>{};
    for (final c in visible) {
      // A chip stands for what it reaches, which leaves out another language's
      // categories; counting those here would show no chip on for a choice
      // that is exactly what the chip gives.
      if (leftOutByLanguage(c.name, mine)) continue;
      final r = regionOf(c.name);
      if (r != null) byRegion.putIfAbsent(r, () => []).add(c);
    }
    for (final e in byRegion.entries) {
      if (e.value.every((c) => chosen.contains(c.id))) _regions.add(e.key);
    }
    final reached = {
      for (final c in categoriesForFacets<XtreamCategory>(
        visible,
        (c) => c.name,
        regionCodes: _regions,
        kindCodes: const {},
        languages: mine,
      ))
        c.id,
    };
    _handEdited =
        reached.length != chosen.length || !reached.containsAll(chosen);
  }

  /// Checks every channel of the ticked categories in one run (live only), then
  /// applies what the person chose to keep. The screen it opens is
  /// group_check_screen.dart; this only hands it the categories and takes the
  /// [KeepWorkingPlan] back, the way [_pickChannels] takes a channel list.
  Future<void> _checkGroup() async {
    final account = _account;
    final list = _lastList;
    if (account == null || list == null) return;
    final chosen = _current;
    final categories = [
      for (final c in list)
        if (chosen.contains(c.id)) c,
    ];
    final plan = await context.push<KeepWorkingPlan>(
      '/advanced/xtream/${account.id}/check',
      extra: GroupCheckArgs(categories: categories),
    );
    if (plan == null || !mounted) return;
    setState(() {
      final picks = {..._currentPicks};
      for (final id in plan.whole) {
        picks.remove(id);
      }
      for (final e in plan.picks.entries) {
        picks[e.key] = e.value;
      }
      for (final id in plan.dropped) {
        picks.remove(id);
      }
      _picks = picks;
      _selected = {
        for (final id in chosen)
          if (!plan.dropped.contains(id)) id,
      };
      _handEdited = true;
      _dirty = true;
      _note = tr.xtream.groupCheck.applied(n: plan.dropped.length);
    });
  }

  /// Turns a chip on or off and sets the selection to what the chips reach.
  /// After a change by hand in Fine-tune it asks first, since the chips
  /// cannot know about a category ticked or unticked one at a time.
  Future<void> _toggleFacet(
    Set<String> chips,
    String code,
    List<XtreamCategory> visible,
  ) async {
    if (_handEdited) {
      final replace = await _confirmReplace();
      if (replace != true || !mounted) return;
    }
    setState(() {
      if (!chips.add(code)) chips.remove(code);
      final reached = categoriesForFacets<XtreamCategory>(
        visible,
        (c) => c.name,
        regionCodes: _regions,
        kindCodes: _isLive ? _kinds : const {},
        languages: ref.read(viewingLanguagesProvider),
      );
      _selected = {for (final c in reached) c.id};
      _handEdited = false;
      _dirty = true;
    });
  }

  /// Turns one of the person's languages on or off, for every IPTV screen at
  /// once. If chips are on, the selection follows what they now reach, asking
  /// first after a hand edit like [_toggleFacet]; with no chip on, nothing is
  /// chosen yet and only the setting changes.
  Future<void> _toggleLanguage(
    String language,
    List<XtreamCategory> visible,
  ) async {
    final chipsOn = _regions.isNotEmpty || _kinds.isNotEmpty;
    if (chipsOn && _handEdited) {
      final replace = await _confirmReplace();
      if (replace != true || !mounted) return;
    }
    await ref.read(viewingLanguagesProvider.notifier).toggle(language);
    if (!mounted || !chipsOn) return;
    setState(() {
      final reached = categoriesForFacets<XtreamCategory>(
        visible,
        (c) => c.name,
        regionCodes: _regions,
        kindCodes: _isLive ? _kinds : const {},
        languages: ref.read(viewingLanguagesProvider),
      );
      _selected = {for (final c in reached) c.id};
      _handEdited = false;
      _dirty = true;
    });
  }

  Future<bool?> _confirmReplace() {
    final t = RelayTheme.of(context);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          tr.xtream.watch.replaceTitle,
          style: TextStyle(
            color: t.ink,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          tr.xtream.watch.replaceBody,
          style: TextStyle(color: t.inkDim, fontSize: 14, height: 1.55),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: t.inkDim),
            child: Text(tr.xtream.watch.replace),
          ),
          // Initial focus on keeping, as for the add form's discard: a
          // second stray OK on a remote keeps the work.
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            style: FilledButton.styleFrom(
              backgroundColor: t.accent,
              foregroundColor: t.accentInk,
            ),
            child: Text(tr.xtream.watch.keep),
          ),
        ],
      ),
    );
  }

  /// Saves the selection in the panel's own category order, with names.
  ///
  /// The order was the order of ticking until 2026-09-28, which nothing read.
  /// Live TV now groups channels under these categories in saved order, and
  /// the panel's order is the one the viewer has just been scrolling through
  /// here, so it is the least surprising. The names come along because this
  /// screen already has them and Live TV would otherwise have to fetch the
  /// whole category list again to label its groups.
  ///
  /// [_lastList] is null while the list is loading or failed; the selection
  /// then saves as it stands, which is what Save did before.
  ///
  /// Written without `ref` (see [_base]), since [dispose] calls it.
  Future<void> _persist() async {
    final account = _base;
    if (!_dirty || account == null) return;
    _dirty = false;
    final categories = _lastList;
    final chosen =
        _selected ?? {...account.categoriesFor(widget.catalogue)};
    final ids = categories == null
        ? chosen.toList()
        : [
            for (final c in categories)
              if (chosen.contains(c.id)) c.id,
            // Chosen ids the panel no longer lists keep their place at the end
            // rather than being dropped by a save that did not touch them.
            ...chosen.where((id) => !categories.any((c) => c.id == id)),
          ];
    var updated = account.withCategories(
      widget.catalogue,
      ids,
      names: {
        for (final c in categories ?? const <XtreamCategory>[]) c.id: c.name,
      },
    );
    // Picks only for the categories kept, which `withChannelPicks` enforces.
    if (_isLive) {
      updated = updated.withChannelPicks(_picks ?? account.liveChannelPicks);
    }
    _base = updated;
    await _accounts.save(updated);
  }

  /// Done, or Continue in setup: writes now, then leaves.
  Future<void> _save() async {
    final account = _account;
    if (account == null) return;
    await _persist();
    if (!mounted) return;
    // In setup, on to the review (step 3's end) rather than back to the
    // Connected screen this replaced.
    if (widget.setup) {
      context.pushReplacement('/advanced/xtream/${account.id}/review');
    } else {
      // pop, not maybePop: Done leaves from inside a group or a search too.
      // maybePop went through the Back handling above, so Save used to step
      // out of an open group and stay on the screen.
      Navigator.of(context).pop();
    }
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

    final categories = ref.watch(
      xtreamCategoriesProvider((_opened ?? account, widget.catalogue)),
    );
    _lastList = categories.value ?? _lastList;

    // Back steps out of a group or the selected-only view before it leaves the
    // screen, so a remote's Back does not throw away a screen of choices.
    return PopScope(
      canPop:
          _open == null &&
          !_selectedOnly &&
          _query.isEmpty &&
          !(_fineTune && _chipsFirst),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          unawaited(_persist());
          return;
        }
        setState(() {
          if (_query.isNotEmpty) {
            _search.clear();
            _query = '';
          } else if (_selectedOnly) {
            _selectedOnly = false;
          } else if (_open != null) {
            _open = null;
          } else {
            _fineTune = false;
          }
        });
      },
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(
          backgroundColor: t.bg,
          surfaceTintColor: Colors.transparent,
          foregroundColor: t.ink,
          toolbarHeight: f == RelayFormFactor.tv ? 48 : null,
          title: Text(
            tr.xtream.picker.title(catalogue: widget.catalogue.label),
          ),
          actions: [
            // With a halo: without one its focus drew nothing on a TV,
            // which the D-pad audit found once this screen was in it.
            RelayFocusHalo(
              borderRadius: BorderRadius.circular(10),
              child: TextButton(
                onPressed: _save,
                child: Text(
                  tr.xtream.picker.done,
                  style: TextStyle(color: t.accent),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: categories.when(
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
          data: (list) => _body(context, list),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, List<XtreamCategory> list) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final words = ref.watch(hiddenWordsProvider);
    final hidden = HiddenWords(words);
    // What the lists show. The hidden ones stay in [list] so the Chosen view can
    // still show something chosen before its word was hidden.
    final visible = _showHidden
        ? list
        : [
            for (final c in list)
              if (!hidden.matches(c.name)) c,
          ];
    final hiddenCount = list.length - visible.length;
    final groups = _groupsOf(list, visible, words.join('\u0001'));
    final chosen = _current;

    final Widget content;
    if (_query.isNotEmpty && _isLive && _channelSearch) {
      content = _channelResults(list, visible, hidden);
    } else if (_query.isNotEmpty) {
      final needle = _query.toLowerCase();
      final hits = [
        for (final c in visible)
          if (c.name.toLowerCase().contains(needle)) c,
      ];
      content = _categoryList(
        hits,
        empty: tr.xtream.picker.noMatch(query: _query),
      );
    } else if (_selectedOnly) {
      content = _categoryList([
        for (final c in list)
          if (chosen.contains(c.id)) c,
      ], empty: tr.xtream.picker.noneChosen);
    } else if (!_fineTune) {
      content = _facetsView(visible, chosen);
    } else if (_open != null) {
      // A big group is browsed by letter: A to Z, with a chip per letter to
      // jump to. A small one keeps the panel's order, which usually means
      // something and is short enough to read through.
      final big = _open!.categories.length > alphabetiseAbove;
      final shown = big
          ? sortedAlphabetically(
              _open!.categories,
              (c) => categoryLabelInGroup(c.name),
            )
          : _open!.categories;
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _groupHeader(_open!),
          if (big) _letterRow(shown),
          // Under its group a name drops the part the group already says.
          Expanded(child: _categoryList(shown, shorten: true, fixedRows: big)),
        ],
      );
    } else {
      content = _groupList(groups, chosen);
    }

    return Column(
      children: [
        Padding(
          padding: RelayLayout.pagePadding(f).copyWith(top: 4, bottom: 6),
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
                    decoration: _decoration(
                      t,
                      _isLive && _channelSearch
                          ? tr.xtream.picker.searchChannels
                          : tr.xtream.picker.search,
                      icon: Icons.search,
                    ),
                  ),
                ),
              ),
              if (_fineTune) ...[
                const SizedBox(width: 10),
                _ModeChip(
                  label: tr.xtream.picker.chosen(n: chosen.length),
                  on: _selectedOnly,
                  onTap: () => setState(() {
                    _selectedOnly = !_selectedOnly;
                    _open = null;
                  }),
                ),
              ],
              const SizedBox(width: 8),
              _ModeChip(
                label: words.isEmpty
                    ? tr.xtream.picker.hideWords
                    : tr.xtream.picker.hideCount(n: words.length),
                on: words.isNotEmpty,
                onTap: () => showHiddenWordsSheet(
                  context,
                  onAdded: (word) => _onWordAdded(word, list),
                ),
              ),
              if (_fineTune) ...[
                const SizedBox(width: 8),
                _ModeChip(
                  label: tr.xtream.picker.pattern,
                  on: _showPattern,
                  onTap: () => setState(() => _showPattern = !_showPattern),
                ),
              ],
            ],
          ),
        ),
        if (_isLive && _query.isNotEmpty) _searchScope(),
        if (_note != null || hiddenCount > 0 || _showHidden)
          _hiddenNote(hiddenCount),
        if (_showPattern && _fineTune) _patternRow(visible),
        Expanded(child: content),
        if (_fineTune) _fineTuneFooter(chosen.length),
      ],
    );
  }

  /// Categories or Channels, for what a live search looks through. Shown
  /// only once something is typed, so the chips do not crowd the search row
  /// on the way in.
  Widget _searchScope() {
    final f = RelayLayout.of(context);
    return Padding(
      padding: RelayLayout.pagePadding(f).copyWith(top: 0, bottom: 6),
      child: Row(
        children: [
          _ModeChip(
            label: tr.xtream.picker.scopeCategories,
            on: !_channelSearch,
            onTap: () => setState(() => _channelSearch = false),
          ),
          const SizedBox(width: 8),
          _ModeChip(
            label: tr.xtream.picker.scopeChannels,
            on: _channelSearch,
            onTap: () => setState(() => _channelSearch = true),
          ),
        ],
      ),
    );
  }

  /// Channel names matching the search, across every category the hidden
  /// words leave in ([visible]), with their category beside them.
  Widget _channelResults(
    List<XtreamCategory> list,
    List<XtreamCategory> visible,
    HiddenWords hidden,
  ) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final opened = _opened;
    if (opened == null) return const SizedBox.shrink();
    final everything = ref.watch(xtreamAllLiveChannelsProvider(opened));
    return everything.when(
      loading: () => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: t.accent),
              const SizedBox(height: 16),
              Text(
                tr.xtream.picker.fetchingChannels,
                textAlign: TextAlign.center,
                style: TextStyle(color: t.inkDim, height: 1.5),
              ),
            ],
          ),
        ),
      ),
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
      data: (channels) {
        final inView = {for (final c in visible) c.id};
        final names = {for (final c in list) c.id: c.name};
        final needle = _query.toLowerCase();
        final hits = [
          for (final c in channels)
            if (inView.contains(c.categoryId) &&
                (_showHidden || !hidden.matches(c.name)) &&
                c.name.toLowerCase().contains(needle))
              c,
        ];
        if (hits.isEmpty) {
          return Center(
            child: Text(
              tr.xtream.picker.noMatch(query: _query),
              style: TextStyle(color: t.inkDim),
            ),
          );
        }
        final chosen = _current;
        final picks = _currentPicks;
        return ListView.builder(
          padding: RelayLayout.pagePadding(f).copyWith(top: 0, bottom: 28),
          itemCount: hits.length,
          itemBuilder: (context, i) {
            final c = hits[i];
            return _CategoryRow(
              name: c.name,
              sub: names[c.categoryId],
              checked: isChannelKept(c, chosen, picks),
              onTap: () => setState(() {
                final next = toggleChannelKept(
                  channel: c,
                  selected: _current,
                  picks: _currentPicks,
                  // As the channel picker counts them: hidden ones left out.
                  inCategory: [
                    for (final x in channels)
                      if (x.categoryId == c.categoryId &&
                          !hidden.matches(x.name))
                        x.streamId,
                  ],
                );
                _selected = next.selected;
                _picks = next.picks;
                _handEdited = true;
                _dirty = true;
              }),
            );
          },
        );
      },
    );
  }

  /// "What do you watch?": chips for where, and for live channels what kind.
  ///
  /// A chip is offered only when it reaches something, and shows how many
  /// categories it would: a list of every country in the table, most of them
  /// empty on any given subscription, would be noise. The most used regions
  /// come first, ten of them until *Show all*, since a panel with 40 places
  /// on it would otherwise put the kinds below the fold on a TV.
  Widget _facetsView(List<XtreamCategory> visible, Set<String> chosen) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    _seedFacets(visible);

    // Counts, like the chips, are of what a tap would reach, so "India 9"
    // means nine categories and not the 29 the provider has.
    final mine = ref.watch(viewingLanguagesProvider);
    final languageCounts = <String, int>{};
    for (final c in visible) {
      final l = languageOfCategory(c.name);
      if (l != null) languageCounts[l] = (languageCounts[l] ?? 0) + 1;
    }
    final languageOrder = [...languageCounts.keys]
      ..sort((a, b) {
        final byCount = languageCounts[b]!.compareTo(languageCounts[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    // Chosen languages stay on screen even where this list has none of them
    // (the setting is for all of IPTV), and *Show all* adds every language the
    // guess knows, so one can be chosen before a category names it.
    final everyLanguage = [
      ...languageOrder,
      ...knownLanguages.where((l) => !languageCounts.containsKey(l)),
    ];
    final firstShown = languageOrder.length <= 10 ? 10 : 8;
    final shownLanguages = _allLanguages
        ? everyLanguage
        : {
            ...languageOrder.take(firstShown),
            ...everyLanguage.skip(firstShown).where(mine.contains),
            ...mine,
          }.toList();
    final reachable = [
      for (final c in visible)
        if (!leftOutByLanguage(c.name, mine)) c,
    ];
    final otherLanguage = visible.length - reachable.length;

    final regionCounts = <String, int>{};
    var unplaced = 0;
    for (final c in reachable) {
      final r = regionOf(c.name);
      if (r == null) {
        unplaced++;
      } else {
        regionCounts[r] = (regionCounts[r] ?? 0) + 1;
      }
    }
    final regionOrder = [...regions.where(regionCounts.containsKey)]
      ..sort((a, b) => regionCounts[b]!.compareTo(regionCounts[a]!));
    // Chosen chips stay in view even past the first ten.
    final shownRegions = _allRegions || regionOrder.length <= 12
        ? regionOrder
        : [
            ...regionOrder.take(10),
            ...regionOrder.skip(10).where(_regions.contains),
          ];

    // Kinds count within the chosen places, so "Sport 5" means five of the
    // places picked, which is what tapping it would add.
    final inPlaces = _regions.isEmpty
        ? reachable
        : [
            for (final c in reachable)
              if (_regions.contains(regionOf(c.name))) c,
          ];
    final kindCounts = <String, int>{};
    if (_isLive) {
      for (final c in inPlaces) {
        for (final k in kindsOf(c.name)) {
          kindCounts[k] = (kindCounts[k] ?? 0) + 1;
        }
      }
    }

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 10),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: t.inkDim,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
        ),
      ),
    );

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: RelayLayout.pagePadding(f).copyWith(top: 4, bottom: 20),
            children: [
              if (widget.setup) ...[
                const SetupSteps(step: 3),
                const SizedBox(height: 16),
              ],
              Text(
                tr.xtream.watch.title,
                style: TextStyle(
                  color: t.ink,
                  fontSize: RelayLayout.bodySize(f) + 7,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tr.xtream.watch.sub,
                style: TextStyle(color: t.inkDim, fontSize: 13.5, height: 1.5),
              ),
              if (everyLanguage.length > 1) ...[
                heading(tr.xtream.watch.languages),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final language in shownLanguages)
                      _FacetChip(
                        label: language,
                        count: languageCounts[language],
                        on: mine.contains(language),
                        onTap: () => _toggleLanguage(language, visible),
                      ),
                    if (everyLanguage.length > shownLanguages.length ||
                        _allLanguages)
                      _ModeChip(
                        label: _allLanguages
                            ? tr.xtream.watch.fewer
                            : tr.xtream.watch.more(n: everyLanguage.length),
                        on: false,
                        onTap: () =>
                            setState(() => _allLanguages = !_allLanguages),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  mine.isEmpty
                      ? tr.xtream.watch.languagesHintNone
                      : tr.xtream.watch.languagesHint,
                  style: TextStyle(
                    color: t.inkDim,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ],
              if (regionOrder.isNotEmpty) ...[
                heading(tr.xtream.watch.regions),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final code in shownRegions)
                      _FacetChip(
                        label: tr.xtream.regions[code] ?? code,
                        count: regionCounts[code]!,
                        on: _regions.contains(code),
                        onTap: () => _toggleFacet(_regions, code, visible),
                      ),
                    if (regionOrder.length > 12)
                      _ModeChip(
                        label: _allRegions
                            ? tr.xtream.watch.fewer
                            : tr.xtream.watch.more(n: regionOrder.length),
                        on: false,
                        onTap: () => setState(() => _allRegions = !_allRegions),
                      ),
                  ],
                ),
              ],
              if (kindCounts.isNotEmpty) ...[
                heading(tr.xtream.watch.kinds),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final code in kinds.where(kindCounts.containsKey))
                      _FacetChip(
                        label: tr.xtream.kinds[code] ?? code,
                        count: kindCounts[code]!,
                        on: _kinds.contains(code),
                        onTap: () => _toggleFacet(_kinds, code, visible),
                      ),
                  ],
                ),
              ],
              if (otherLanguage > 0) ...[
                const SizedBox(height: 18),
                Text(
                  tr.xtream.watch.otherLanguage(n: otherLanguage),
                  style: TextStyle(
                    color: t.inkDim,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ],
              if (unplaced > 0) ...[
                const SizedBox(height: 18),
                Text(
                  tr.xtream.watch.unplaced(n: unplaced),
                  style: TextStyle(
                    color: t.inkDim,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: t.surface,
            border: Border(top: BorderSide(color: t.line)),
          ),
          padding: RelayLayout.pagePadding(f).copyWith(top: 12, bottom: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  chosen.isEmpty
                      ? tr.xtream.watch.none
                      : tr.xtream.watch.count(n: chosen.length),
                  style: TextStyle(color: t.ink, fontSize: 13.5, height: 1.4),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (_isLive && chosen.isNotEmpty)
                      RelayFocusHalo(
                        borderRadius: BorderRadius.circular(10),
                        child: RelayTextButton(
                          label: tr.xtream.groupCheck.open,
                          onPressed: _checkGroup,
                        ),
                      ),
                    RelayFocusHalo(
                      borderRadius: BorderRadius.circular(10),
                      child: RelayTextButton(
                        label: tr.xtream.watch.fineTune,
                        onPressed: () => setState(() => _fineTune = true),
                      ),
                    ),
                    RelayButton(
                      label: tr.xtream.watch.next,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Under Fine-tune: the way back to the chips, and the same Continue, so
  /// leaving Fine-tune is not only Back. Shown whichever way the screen opened
  /// (until 2026-11-29 only when it opened on the chips, so a person coming back
  /// to adjust a choice had no way to the countries).
  Widget _fineTuneFooter(int chosenCount) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.line)),
      ),
      padding: RelayLayout.pagePadding(f).copyWith(top: 10, bottom: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              tr.xtream.watch.count(n: chosenCount),
              style: TextStyle(color: t.ink, fontSize: 13.5),
            ),
          ),
          Flexible(
            // Wraps: with the check beside the other two the row is wider than
            // a phone.
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                if (_isLive && chosenCount > 0)
                  RelayFocusHalo(
                    borderRadius: BorderRadius.circular(10),
                    child: RelayTextButton(
                      label: tr.xtream.groupCheck.open,
                      onPressed: _checkGroup,
                    ),
                  ),
                RelayFocusHalo(
                  borderRadius: BorderRadius.circular(10),
                  child: RelayTextButton(
                    label: tr.xtream.watch.chips,
                    onPressed: () => setState(() {
                      _fineTune = false;
                      _open = null;
                      _selectedOnly = false;
                    }),
                  ),
                ),
                RelayButton(
                  label: tr.xtream.watch.next,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A word was just hidden: anything already chosen that it matches is
  /// un-ticked, and the screen says so, since an un-ticked category that is also
  /// now out of sight would otherwise just be missing. Written when the screen
  /// is left, like every other change here.
  void _onWordAdded(String word, List<XtreamCategory> list) {
    final matcher = HiddenWords([word]);
    final chosen = _current;
    final dropped = [
      for (final c in list)
        if (chosen.contains(c.id) && matcher.matches(c.name)) c,
    ];
    setState(() {
      if (dropped.isNotEmpty) {
        final ids = {for (final c in dropped) c.id};
        _selected = chosen.where((id) => !ids.contains(id)).toSet();
        _picks = {
          for (final e in _currentPicks.entries)
            if (!ids.contains(e.key)) e.key: e.value,
        };
        _dirty = true;
        _note = dropped.length == 1
            ? tr.xtream.picker.untickedOne(name: dropped.first.name, word: word)
            : tr.xtream.picker.untickedMany(n: dropped.length, word: word);
      } else {
        _note = null;
      }
      _open = null;
    });
  }

  Widget _hiddenNote(int hiddenCount) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    return Padding(
      padding: RelayLayout.pagePadding(f).copyWith(top: 0, bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _note ??
                  (_showHidden
                      ? tr.xtream.picker.showingHidden
                      : tr.xtream.picker.hiddenCount(n: hiddenCount)),
              style: TextStyle(color: t.inkDim, fontSize: 12.5, height: 1.4),
            ),
          ),
          if (hiddenCount > 0 || _showHidden)
            _ModeChip(
              label: _showHidden
                  ? tr.xtream.picker.hideAgain
                  : tr.xtream.picker.showThem,
              on: _showHidden,
              onTap: () => setState(() {
                _showHidden = !_showHidden;
                _note = null;
                _open = null;
              }),
            ),
        ],
      ),
    );
  }

  Widget _patternRow(List<XtreamCategory> list) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    return Padding(
      padding: RelayLayout.pagePadding(f).copyWith(top: 0, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: RelayTypeOnSelect(
                  builder: (context, readOnly, onTap) => TextField(
                    readOnly: readOnly,
                    onTap: onTap,
                    controller: _pattern,
                    style: TextStyle(color: t.ink),
                    decoration: _decoration(t, tr.xtream.picker.patternHint),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: tr.xtream.picker.selectMatching,
                icon: Icon(Icons.done_all, color: t.accent),
                onPressed: () => _applyPattern(list, select: true),
              ),
              IconButton(
                tooltip: tr.xtream.picker.deselectMatching,
                icon: Icon(Icons.remove_done, color: t.inkDim),
                onPressed: () => _applyPattern(list, select: false),
              ),
            ],
          ),
          if (_patternError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _patternError!,
                style: TextStyle(color: t.inkDim, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _groupList(List<CategoryGroup> groups, Set<String> chosen) {
    final f = RelayLayout.of(context);
    return ListView.builder(
      padding: RelayLayout.pagePadding(f).copyWith(top: 0, bottom: 28),
      itemCount: groups.length,
      itemBuilder: (context, i) {
        final g = groups[i];
        final picked = g.categories.where((c) => chosen.contains(c.id)).length;
        return _GroupRow(
          label: g.label,
          count: g.categories.length,
          picked: picked,
          onTap: () => setState(() => _open = g),
        );
      },
    );
  }

  Widget _groupHeader(CategoryGroup group) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final allOn = group.categories.every((c) => _current.contains(c.id));
    return Padding(
      padding: RelayLayout.pagePadding(f).copyWith(top: 0, bottom: 6),
      child: Row(
        children: [
          _ModeChip(
            label: tr.xtream.picker.groups,
            icon: Icons.arrow_back,
            on: false,
            onTap: () => setState(() => _open = null),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              group.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.ink,
                fontSize: RelayLayout.bodySize(f) + 2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _ModeChip(
            label: allOn
                ? tr.xtream.picker.clearAll
                : tr.xtream.picker.selectAll,
            on: false,
            onTap: () => _setAll(group.categories, on: !allOn),
          ),
        ],
      ),
    );
  }

  /// The height every row is given when [fixedRows] is set, so a letter chip can
  /// scroll to a row by arithmetic: a lazy list has not built the rows below the
  /// screen, so there is nothing to ask for their position. Scaled with the text
  /// so large type does not overflow it.
  double get _rowExtent {
    final f = RelayLayout.of(context);
    final text = MediaQuery.textScalerOf(context)
        .scale(RelayLayout.bodySize(f));
    return (38 + text * 1.45).clamp(60.0, 104.0);
  }

  Widget _letterRow(List<XtreamCategory> sorted) {
    final f = RelayLayout.of(context);
    // The first row of each letter, in the order the rows are shown.
    final firstOf = <String, int>{};
    for (final (i, c) in sorted.indexed) {
      firstOf.putIfAbsent(letterOf(categoryLabelInGroup(c.name)), () => i);
    }
    return SizedBox(
      height: 54,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: RelayLayout.pagePadding(f).copyWith(top: 0, bottom: 4),
        children: [
          for (final e in firstOf.entries)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _ModeChip(
                label: e.key,
                on: false,
                onTap: () {
                  if (!_scroll.hasClients) return;
                  final max = _scroll.position.maxScrollExtent;
                  _scroll.animateTo(
                    (e.value * _rowExtent).clamp(0.0, max),
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _categoryList(
    List<XtreamCategory> items, {
    String? empty,
    bool shorten = false,
    bool fixedRows = false,
  }) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    if (items.isEmpty) {
      return Center(
        child: Text(empty ?? '', style: TextStyle(color: t.inkDim)),
      );
    }
    final chosen = _current;
    return ListView.builder(
      controller: fixedRows ? _scroll : null,
      itemExtent: fixedRows ? _rowExtent : null,
      padding: RelayLayout.pagePadding(f).copyWith(top: 0, bottom: 28),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final c = items[i];
        final picked = _currentPicks[c.id]?.length ?? 0;
        return _CategoryRow(
          singleLine: fixedRows,
          name: shorten ? categoryLabelInGroup(c.name) : c.name,
          checked: chosen.contains(c.id),
          onTap: () => _toggle(c),
          note: picked > 0 ? tr.xtream.picker.channelsPicked(n: picked) : null,
          onChannels: _isLive ? () => _pickChannels(c) : null,
        );
      },
    );
  }

  InputDecoration _decoration(RelayTokens t, String hint, {IconData? icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: t.inkDim),
      prefixIcon: icon == null ? null : Icon(icon, color: t.inkDim, size: 19),
      filled: true,
      fillColor: t.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
    );
  }
}

/// A small switch-like chip. Built from [RelayTappable] so a remote can reach it
/// with a visible ring (§11), which Material's chips do not give on a TV.
class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.on,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final size = f == RelayFormFactor.tv ? 15.0 : 13.0;
    return RelayTappable(
      borderRadius: 20,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: on ? t.accent.withValues(alpha: 0.18) : t.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? t.accent : t.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: size + 2, color: t.inkDim),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                color: on ? t.ink : t.inkDim,
                fontSize: size,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A "What do you watch?" chip: a label, how many categories it reaches, and
/// on or off. Larger than [_ModeChip] because it is the main control of its
/// screen, and on a TV it is read from across a room.
class _FacetChip extends StatelessWidget {
  const _FacetChip({
    required this.label,
    this.count,
    required this.on,
    required this.onTap,
  });

  final String label;
  /// Null when the list has no category of it, which a language chosen
  /// elsewhere can be.
  final int? count;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final size = f == RelayFormFactor.tv ? 17.0 : 14.0;
    return Semantics(
      selected: on,
      child: RelayTappable(
        borderRadius: 22,
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: f == RelayFormFactor.tv ? 12 : 10,
          ),
          decoration: BoxDecoration(
            color: on ? t.accent : t.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: on ? t.accent : t.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: on ? t.accentInk : t.ink,
                  fontSize: size,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 7),
                Text(
                  '$count',
                  style: TextStyle(
                    color: on ? t.accentInk.withValues(alpha: 0.7) : t.inkDim,
                    fontSize: size - 2,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.label,
    required this.count,
    required this.picked,
    required this.onTap,
  });

  final String label;
  final int count;
  final int picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: RelayTappable(
        borderRadius: 10,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.ink,
                    fontSize: RelayLayout.bodySize(f) + 1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (picked > 0) ...[
                Text(
                  tr.xtream.picker.pickedChosen(n: picked),
                  style: TextStyle(color: t.accent, fontSize: 13),
                ),
                const SizedBox(width: 14),
              ],
              Text(
                tr.xtream.picker.categories(n: count),
                style: TextStyle(color: t.inkDim, fontSize: 13),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right, color: t.inkDim),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.name,
    required this.checked,
    required this.onTap,
    this.note,
    this.onChannels,
    this.singleLine = false,
    this.sub,
  });

  final String name;

  /// A second, dimmer line: the category a channel search hit is in.
  final String? sub;
  final bool checked;
  final VoidCallback onTap;

  /// "3 channels" when only some of the category is kept.
  final String? note;

  /// Opens the channels inside, for a live category; null elsewhere.
  final VoidCallback? onChannels;

  /// One line and no more, for a list whose rows are all the same height.
  final bool singleLine;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    // The toggle and the channels button are siblings, not nested, so a remote
    // can focus each on its own: Right moves from one to the other.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: RelayTappable(
              borderRadius: 10,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      checked ? Icons.check_box : Icons.check_box_outline_blank,
                      color: checked ? t.accent : t.inkDim,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name,
                            maxLines: singleLine ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.ink,
                              fontSize: RelayLayout.bodySize(f),
                            ),
                          ),
                          if (sub != null)
                            Text(
                              sub!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.inkDim,
                                fontSize: 12.5,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (note != null)
                      Text(
                        note!,
                        style: TextStyle(color: t.accent, fontSize: 13),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (onChannels != null) ...[
            const SizedBox(width: 8),
            RelayTappable(
              borderRadius: 20,
              onTap: onChannels!,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tr.xtream.picker.channels,
                      style: TextStyle(
                        color: t.accent,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Icon(Icons.chevron_right, color: t.accent, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
