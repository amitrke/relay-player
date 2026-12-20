import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_scroll.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/local/favorites_store.dart';
import '../../data/xtream/xtream_account_store.dart';
import '../../data/xtream/xtream_client.dart';
import '../advanced_sources/xtream_controller.dart';
import '../favorites_history/favorites_controller.dart';
import '../settings/settings_controller.dart';
import '../library/poster_grid.dart';
import 'channel_groups.dart';
import 'guide_now_provider.dart';
import 'panel_guide.dart';
import '../../i18n/strings.g.dart';

/// The Live TV tab (§12 screen 3), reachable only behind the §8.2 gate.
class LiveTvTab extends ConsumerWidget {
  const LiveTvTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    final accounts = ref.watch(xtreamAccountsProvider);

    if (accounts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.live_tv_outlined, color: t.inkDim, size: 34),
              const SizedBox(height: 14),
              Text(
                tr.liveTv.noPanel,
                textAlign: TextAlign.center,
                style: TextStyle(color: t.inkDim, height: 1.5),
              ),
              const SizedBox(height: 18),
              RelayButton(
                label: tr.liveTv.addOne,
                onPressed: () => context.push('/advanced/xtream/new'),
              ),
            ],
          ),
        ),
      );
    }

    // One line for now. Multiple lines get a selector here, the same shape the
    // Sources screen already uses for Plex servers.
    return _ChannelList(account: accounts.first);
  }
}

/// The chosen channels, grouped under their categories (see [groupChannels]).
///
/// Two layouts over the same groups. Phone and tablet get a row of chips under
/// the search box; a TV gets the categories as a column on the left and the
/// channels on the right. "All" is the flat list the tab showed before
/// 2026-09-28, so grouping needs no setting to turn off.
class _ChannelList extends ConsumerStatefulWidget {
  const _ChannelList({required this.account});

  final XtreamAccount account;

  @override
  ConsumerState<_ChannelList> createState() => _ChannelListState();
}

class _ChannelListState extends ConsumerState<_ChannelList> {
  final _search = TextEditingController();
  String _query = '';

  /// The chip row's, so a mouse wheel can move it (RelayHorizontalWheel).
  final _chips = ScrollController();
  final _regionChips = ScrollController();

  /// The chosen group: a category id, [favouritesGroupId], or null for All.
  String? _groupId;

  /// The region chosen above the category chips, or null for every region.
  /// Phone, tablet and desktop only: the TV's column is unchanged.
  String? _region;

  /// A refresh is running; the button shows it and a second press waits.
  bool _refreshing = false;
  late final AppLifecycleListener _lifecycle;

  /// How old a channel list may be before coming back to the app fetches it
  /// again. A guess, not measured: panels change their line-ups rarely, and
  /// a TV left on its home screen overnight is the case this is for
  /// (xtreamChannelsFetchedAt).
  static const staleAfter = Duration(hours: 6);

  @override
  void initState() {
    super.initState();
    _restoreChips();
    _lifecycle = AppLifecycleListener(onResume: _refreshIfStale);
    // Also on opening the tab, which on a TV may be the first look in hours
    // at a list fetched when the app started.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshIfStale());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _search.dispose();
    _chips.dispose();
    _regionChips.dispose();
    super.dispose();
  }

  /// The region and category last chosen on this line, kept so the tab opens
  /// where it was left rather than on All of everything (2026-12-18). One
  /// string, `region|group`, either part empty for All. A choice that no
  /// longer exists (a category dropped, the last favourite unstarred) is not
  /// cleared here: build already reads it as All, and it applies again if the
  /// thing comes back. A store that cannot be read or written is no memory,
  /// not an error.
  String get _chipsKey => 'liveTv.chips.${widget.account.id}';

  void _restoreChips() {
    try {
      final parts =
          (ref.read(appSettingsStoreProvider).getString(_chipsKey) ?? '')
              .split('|');
      if (parts.length != 2) return;
      _region = parts[0].isEmpty ? null : parts[0];
      _groupId = parts[1].isEmpty ? null : parts[1];
    } catch (_) {}
  }

  void _rememberChips() {
    try {
      ref
          .read(appSettingsStoreProvider)
          .setString(_chipsKey, '${_region ?? ''}|${_groupId ?? ''}');
    } catch (_) {}
  }

  void _refreshIfStale() {
    if (!mounted) return;
    final at = xtreamChannelsFetchedAt[widget.account.id];
    if (at == null || DateTime.now().difference(at) < staleAfter) return;
    _refresh(quiet: true);
  }

  /// Fetches the line's channels again, keeping the current list on screen
  /// until the new one arrives, and keeping it if the fetch fails.
  ///
  /// [quiet] is the automatic refresh: a failure there says nothing, since
  /// nobody asked and the list shown is still the one they had.
  Future<void> _refresh({bool quiet = false}) async {
    final account = widget.account;
    if (_refreshing || account.liveCategoryIds.isEmpty) return;
    setState(() => _refreshing = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      ref.invalidate(xtreamChannelsProvider(account));
      await ref.read(xtreamChannelsProvider(account).future);
    } catch (_) {
      if (!quiet) {
        messenger?.showSnackBar(
          SnackBar(content: Text(tr.liveTv.refreshFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final account = widget.account;

    if (account.liveCategoryIds.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.filter_list, color: t.inkDim, size: 34),
              const SizedBox(height: 14),
              Text(
                tr.liveTv.noCategories,
                textAlign: TextAlign.center,
                style: TextStyle(color: t.inkDim, height: 1.5),
              ),
              const SizedBox(height: 18),
              RelayButton(
                label: tr.liveTv.chooseCategories,
                onPressed: () => context.push(
                    '/advanced/xtream/${account.id}/categories/live'),
              ),
            ],
          ),
        ),
      );
    }

    final channels = ref.watch(xtreamChannelsProvider(account));

    // skipError: a refresh that fails leaves the list that was there, and the
    // snackbar says so; the error page is only for a first load with nothing
    // to show. A refresh in progress keeps the list too (Riverpod's default).
    return channels.when(
      skipError: true,
      loading: () => Center(child: CircularProgressIndicator(color: t.accent)),
      error: (e, _) => LibraryEmptyState(
        icon: Icons.cloud_off_outlined,
        message: '$e',
        onRetry: () => ref.invalidate(xtreamChannelsProvider(account)),
      ),
      data: (list) {
        if (list.isEmpty) {
          return LibraryEmptyState(
            icon: Icons.live_tv_outlined,
            message: tr.liveTv.noChannels,
          );
        }

        final favorites = ref.watch(favoritesProvider);
        FavoriteItem keyOf(XtreamChannel c) => FavoriteItem(
              kind: FavoriteKind.channel,
              sourceId: account.id,
              itemId: c.streamId,
            );
        final groups = groupChannels(
          channels: list,
          categoryOrder: account.liveCategoryIds,
          names: _categoryNames(account),
          isFavourite: (c) => favorites.contains(keyOf(c).key),
        );

        // Filtered in memory, not over the wire. The channels for the chosen
        // categories are already here, and the Xtream API has no channel-search
        // endpoint — asking the panel again would be slower and no better.
        //
        // A search covers every group, whichever is selected, and the
        // selection reads as All while it runs. Searching inside one category
        // would make a channel that is simply elsewhere look missing.
        final query = _query.trim().toLowerCase();
        final searching = query.isNotEmpty;

        // A row of regions over the category chips, for a line with hundreds
        // of categories that no row of chips can be scrolled through
        // (2026-12-18). Only where it narrows something: two or more regions,
        // and not on a TV, whose column is its own layout. A search ignores it,
        // like the category chips, so a channel in another region is not lost.
        final regions = f == RelayFormFactor.tv
            ? const <(String, int)>[]
            : regionsOfGroups(groups);
        final regionRow = regions.length > 1;
        final region = regionRow && !searching && regions.any((r) => r.$1 == _region)
            ? _region
            : null;
        final chipGroups = region == null
            ? groups
            : [
                for (final g in groups)
                  if (g.id == favouritesGroupId || regionOfGroup(g) == region) g,
              ];
        // A selected group can vanish under the viewer: unstarring the last
        // favourite removes Favourites. Falling back to All beats an empty list.
        final selected = searching
            ? null
            : chipGroups.where((g) => g.id == _groupId).firstOrNull;
        // All of a region, without Favourites' repeats of what is in it.
        final regionChannels = [
          for (final g in chipGroups)
            if (g.id != favouritesGroupId) ...g.channels,
        ];
        final shown = searching
            ? favouritesFirst(
                [
                  for (final c in list)
                    if (c.name.toLowerCase().contains(query)) c,
                ],
                favorites,
                keyOf,
              )
            : selected?.channels ??
                  favouritesFirst(
                    region == null ? list : regionChannels,
                    favorites,
                    keyOf,
                  );

        final tv = f == RelayFormFactor.tv;
        void select(String? id) {
          setState(() => _groupId = id);
          _rememberChips();
        }


        // The grid needs a guide to draw, so it is offered only once
        // detection has found one (panel_guide.dart). Opens on the group in
        // view, the channels a person was already looking at.
        final hasGuide =
            ref.watch(panelGuideAvailableProvider(account)).value ?? false;
        void openGrid() => context.push(
          Uri(
            path: '/live/${account.id}/guide',
            queryParameters: {
              if (selected != null && selected.id != favouritesGroupId)
                'category': selected.id,
              if (selected?.id == favouritesGroupId) 'favourites': '1',
            },
          ).toString(),
        );

        final padding = RelayLayout.pagePadding(f);
        final Widget channelPane = shown.isEmpty
            ? LibraryEmptyState(
                icon: Icons.search_off,
                message: tr.liveTv.noMatch(query: _query),
              )
            : ListView.builder(
                // Keyed by the selection so a new group starts at its top
                // rather than at the previous group's scroll offset.
                key: ValueKey('channels:${selected?.id}:$region:$searching'),
                padding: (tv ? EdgeInsets.only(right: padding.right) : padding)
                    .copyWith(top: 8, bottom: 28),
                itemCount: shown.length,
                itemBuilder: (context, i) =>
                    _ChannelRow(account: account, channel: shown[i]),
              );

        return Column(
          children: [
            Padding(
              padding: padding.copyWith(top: 10, bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: RelayTypeOnSelect(
                      builder: (context, readOnly, onTap) => TextField(
                        readOnly: readOnly,
                        onTap: onTap,
                        controller: _search,
                        onChanged: (v) => setState(() => _query = v),
                        autocorrect: false,
                        style: TextStyle(color: t.ink),
                        decoration: InputDecoration(
                          hintText: tr.liveTv.searchHint(n: list.length),
                          hintStyle: TextStyle(color: t.inkDim),
                          prefixIcon: Icon(Icons.search, color: t.inkDim, size: 19),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  icon: Icon(Icons.close, color: t.inkDim, size: 18),
                                  onPressed: () {
                                    _search.clear();
                                    setState(() => _query = '');
                                  },
                                ),
                          filled: true,
                          fillColor: t.surface,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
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
                  // Not on a TV: Right from the field moves its caret
                  // (RelayFieldTraversal leaves Left and Right to the text),
                  // so a remote could never reach it. The TV's is the last
                  // row of the category column instead.
                  if (!tv) ...[
                    if (hasGuide) ...[
                      const SizedBox(width: 8),
                      _ToolButton(
                        icon: Icons.view_timeline_outlined,
                        label: tr.liveTv.guide.open,
                        onTap: openGrid,
                      ),
                    ],
                    const SizedBox(width: 8),
                    _ToolButton(
                      icon: Icons.refresh,
                      label: tr.liveTv.refresh,
                      busy: _refreshing,
                      onTap: _refresh,
                    ),
                  ],
                ],
              ),
            ),
            if (tv)
              // Categories down the left, channels on the right: the usual
              // shape for a channel list on a TV, and the one that lets a remote
              // jump between groups rather than scroll through every channel.
              // No RelayFocusBoundary is needed between the two panes, because
              // they share one route scope and directional traversal crosses
              // between siblings by position. Left from the category column
              // still reaches the rail through the shell's own boundary.
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 260,
                      child: ListView(
                        padding: EdgeInsets.only(
                          left: padding.left,
                          right: 16,
                          top: 8,
                          bottom: 28,
                        ),
                        children: [
                          _GroupRow(
                            label: tr.liveTv.all,
                            count: list.length,
                            selected: selected == null,
                            onTap: () => select(null),
                          ),
                          for (final g in groups)
                            _GroupRow(
                              label: g.name,
                              count: g.channels.length,
                              selected: selected?.id == g.id,
                              onTap: () => select(g.id),
                            ),
                          const SizedBox(height: 14),
                          if (hasGuide)
                            _ToolRow(
                              icon: Icons.view_timeline_outlined,
                              label: tr.liveTv.guide.open,
                              onTap: openGrid,
                            ),
                          _ToolRow(
                            icon: Icons.refresh,
                            label: tr.liveTv.refresh,
                            busy: _refreshing,
                            onTap: _refresh,
                          ),
                        ],
                      ),
                    ),
                    Expanded(child: channelPane),
                  ],
                ),
              )
            else ...[
              if (regionRow)
                SizedBox(
                  height: 46,
                  child: RelayHorizontalWheel(
                    controller: _regionChips,
                    child: ListView(
                      controller: _regionChips,
                      scrollDirection: Axis.horizontal,
                      padding: padding.copyWith(top: 6, bottom: 4),
                      children: [
                        _GroupChip(
                          label: tr.liveTv.all,
                          selected: region == null,
                          onTap: () {
                            setState(() {
                              _region = null;
                              _groupId = null;
                            });
                            _rememberChips();
                          },
                        ),
                        for (final (code, n) in regions)
                          _GroupChip(
                            label:
                                '${code == otherRegionId ? tr.liveTv.regionOther : (tr.xtream.regions[code] ?? code)} $n',
                            selected: region == code,
                            onTap: () {
                              setState(() {
                                _region = code;
                                _groupId = null;
                              });
                              _rememberChips();
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              SizedBox(
                height: 46,
                // A mouse wheel moves the chips too: on Windows with a mouse
                // the later categories could not be reached (2026-12-08).
                child: RelayHorizontalWheel(
                  controller: _chips,
                  child: ListView(
                    controller: _chips,
                    scrollDirection: Axis.horizontal,
                    padding: padding.copyWith(top: 6, bottom: 4),
                    children: [
                      _GroupChip(
                        label: tr.liveTv.all,
                        selected: selected == null,
                        onTap: () => select(null),
                      ),
                      for (final g in chipGroups)
                        _GroupChip(
                          label: g.name,
                          selected: selected?.id == g.id,
                          onTap: () => select(g.id),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(child: channelPane),
            ],
          ],
        );
      },
    );
  }

  /// Names for the chosen categories: saved ones, else fetched once.
  ///
  /// A line saved before 2026-09-28 has ids and no names, because the picker
  /// did not keep them. Rather than label its groups "Category 3" until the
  /// viewer happens to reopen the picker, this asks the panel for its category
  /// list, a small call (Phase 0: 466 live categories in under a second). It
  /// is watched only while a name is missing, so a line saved since then never
  /// makes the call. Not written back to the account: the picker does that on
  /// its next save, and a tab quietly rewriting stored settings as a side
  /// effect of being looked at would be a surprise.
  Map<String, String> _categoryNames(XtreamAccount account) {
    final saved = account.liveCategoryNames;
    if (account.liveCategoryIds.every(saved.containsKey)) return saved;
    final fetched = ref
        .watch(xtreamCategoriesProvider((account, XtreamCatalogue.live)))
        .value;
    if (fetched == null) return saved;
    return {for (final c in fetched) c.id: c.name, ...saved};
  }
}

/// One channel, reachable and visibly focused on a remote.
///
/// Was a Material `InkWell` until 2026-09-28. That takes D-pad focus but draws
/// nothing for it, because the theme sets no `focusColor` (§11), and the TV
/// layout above makes this list something a remote is expected to walk.
class _ChannelRow extends ConsumerWidget {
  const _ChannelRow({required this.account, required this.channel});

  final XtreamAccount account;
  final XtreamChannel channel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    // What is on now, only for a row that is actually built (the list is
    // lazy), and only once the guide has been read in the background. Nothing
    // here waits on it: until it is ready, or for a channel it cannot place
    // for certain, the row is exactly what it always was.
    //
    // The panel's own guide comes first where it has one (§5, 2026-12-08):
    // it is keyed by stream id, so it cannot be a wrong match. Only a tagged
    // channel asks (panel_guide.dart says why). An added guide still fills
    // the channels the panel does not cover.
    final now = DateTime.now();
    final fromPanel = channel.epgChannelId == null
        ? null
        : panelNowOf(
            ref
                    .watch(
                      panelShortEpgProvider((
                        account: account,
                        streamId: channel.streamId,
                        limit: 3,
                      )),
                    )
                    .value ??
                const [],
            now.toUtc(),
          );
    final on =
        fromPanel ??
        ref
            .watch(guideNowIndexProvider)
            .value
            ?.nowOn(epgId: channel.epgChannelId, name: channel.name, at: now);
    final hasGuide =
        ref.watch(panelGuideAvailableProvider(account)).value ?? false;
    Widget placeholder() => Container(
          color: t.bg,
          child: Icon(Icons.tv, color: t.inkDim, size: 18),
        );

    // The star sits beside the row rather than inside it. Inside, it was a
    // focus stop within another stop's rectangle, which directional traversal
    // cannot enter: Right from the row had nowhere to go, so on a TV a
    // channel could not be starred at all (the D-pad audit, test/dpad,
    // 2026-09-28).
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: RelayTappable(
              borderRadius: 10,
              onTap: () => context.push('/live/${account.id}/${channel.streamId}'),
              child: Ink(
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(
                        width: 48,
                        height: 36,
                        child: channel.logoUrl == null
                            ? placeholder()
                            : Image.network(
                                channel.logoUrl!,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => placeholder(),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            channel.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.ink,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (on != null)
                            Text(
                              tr.liveTv.nowUntil(
                                title: on.title,
                                time: MaterialLocalizations.of(
                                  context,
                                ).formatTimeOfDay(
                                  TimeOfDay.fromDateTime(on.stop.toLocal()),
                                ),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: t.inkDim, fontSize: 12.5),
                            ),
                        ],
                      ),
                    ),
                    Icon(Icons.play_arrow, color: t.inkDim),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          // The channel's own guide, beside the row like the star and for the
          // same reason: inside it, a remote could not reach it (2026-09-28).
          // The halo, as on the star, is its focus ring on a remote (§11).
          if (hasGuide)
            RelayFocusHalo(
              borderRadius: BorderRadius.circular(999),
              child: IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: tr.liveTv.guide.channel,
                icon: Icon(Icons.event_note_outlined, color: t.inkDim),
                onPressed: () => context.push(
                  '/live/${account.id}/${channel.streamId}/guide',
                ),
              ),
            ),
          FavoriteButton(
            dense: true,
            item: FavoriteItem(
              kind: FavoriteKind.channel,
              sourceId: account.id,
              itemId: channel.streamId,
            ),
          ),
        ],
      ),
    );
  }
}

/// Refresh beside the search box, on a phone, tablet or desktop. A spinner
/// replaces the icon while the list is fetched. The label is for screen
/// readers and a mouse, since there is no room for text.
class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: RelayTappable(
          borderRadius: 10,
          onTap: onTap,
          child: Ink(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: t.line),
            ),
            child: Center(
              child: busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: t.accent,
                      ),
                    )
                  : Icon(icon, color: t.inkDim, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}

/// Refresh on a TV: the last row of the category column, reached with Down
/// from the groups, in the same shape as them so it reads as part of the
/// column rather than a stray button. Seen on the Google TV emulator
/// 2026-11-01: a button beside the search box could not be reached at all.
///
/// The guide grid's entry on a TV (2026-12-08) is a row of the same kind,
/// above this one, for the same reason.
class _ToolRow extends StatelessWidget {
  const _ToolRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    return RelayTappable(
      borderRadius: 10,
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: busy
                  ? CircularProgressIndicator(strokeWidth: 2, color: t.accent)
                  : Icon(icon, color: t.inkDim, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.inkDim, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A group in the phone and tablet chip row.
class _GroupChip extends StatelessWidget {
  const _GroupChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: RelayTappable(
        borderRadius: 18,
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? t.accent : t.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? t.accent : t.line),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: TextStyle(
                color: selected ? t.accentInk : t.ink,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A group in the TV layout's left column, with its channel count.
class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RelayTappable(
        borderRadius: 10,
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? t.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? t.accent : t.ink,
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$count',
                style: TextStyle(color: t.inkDim, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
