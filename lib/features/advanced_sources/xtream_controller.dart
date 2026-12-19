import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/xtream/category_language.dart';
import '../../data/xtream/live_channel_cache.dart';
import '../../data/xtream/hidden_words.dart';
import '../../data/xtream/xtream_account_store.dart';
import '../../data/xtream/xtream_client.dart';
import '../../domain/models/catalog_item.dart';
import '../library/library_cache_provider.dart';
import '../settings/settings_controller.dart';
import 'hidden_words_controller.dart';
import '../../i18n/strings.g.dart';

final xtreamAccountStoreProvider = Provider<XtreamAccountStore>((ref) {
  return XtreamAccountStore(settings: ref.watch(appSettingsStoreProvider));
});

/// Configured Xtream lines.
///
/// Gated by §8.2: when Advanced Sources is off this reports nothing, so every
/// screen downstream renders as if no line were configured — without deleting
/// the accounts, which §12.1 requires to survive the toggle.
final xtreamAccountsProvider =
    NotifierProvider<XtreamAccountsController, List<XtreamAccount>>(
      XtreamAccountsController.new,
    );

class XtreamAccountsController extends Notifier<List<XtreamAccount>> {
  XtreamAccountStore get _store => ref.read(xtreamAccountStoreProvider);

  @override
  List<XtreamAccount> build() {
    if (!ref.watch(advancedSourcesEnabledProvider)) return const [];
    return _store.accounts();
  }

  Future<void> save(XtreamAccount account, {String? password}) async {
    await _store.save(account, password: password);
    state = _store.accounts();
  }

  Future<void> remove(String id) async {
    await _store.remove(id);
    // Its kept catalogue goes with it, not onto disk to wait for the age limit.
    await forgetSourceCache(ref, 'xtream|$id|');
    state = _store.accounts();
  }
}

/// Builds the client the add-a-line form verifies with.
///
/// A provider rather than a direct constructor call so a test can hand the
/// form a client that fails slowly. The form's busy state, where focus used to
/// be lost, only exists while a check is in flight, and flutter_test's own
/// HTTP stub answers instantly, so without this the state could not be drawn
/// in a test at all (architecture.md §11, 2026-09-28).
typedef XtreamClientFactory = XtreamClient Function({
  required String host,
  required String username,
  required String password,
});

final xtreamClientFactoryProvider = Provider<XtreamClientFactory>(
  (ref) => ({required host, required username, required password}) =>
      XtreamClient(host: host, username: username, password: password),
);

/// A ready-to-use client for [account], with its password joined back in.
final xtreamClientProvider = FutureProvider.family<XtreamClient, XtreamAccount>(
  (ref, account) async {
    final password = await ref
        .watch(xtreamAccountStoreProvider)
        .password(account.id);
    if (password == null) {
      throw XtreamException(tr.xtream.errors.noPassword);
    }
    return XtreamClient(
      host: account.host,
      username: account.username,
      password: password,
    );
  },
);

/// The format live channels are opened in, from the line's own
/// `allowed_output_formats` ([XtreamAccountInfo.liveFormat]). Asked once per
/// session rather than stored with the account: a provider can change what a
/// line allows, and a stale answer would open every channel in a format the
/// panel refuses. If the panel cannot be asked, `.ts`, which is what every
/// line allowed before this existed.
final xtreamLiveFormatProvider =
    FutureProvider.family<String, XtreamAccount>((ref, account) async {
      final info = await ref.watch(xtreamLineInfoProvider(account).future);
      return info?.liveFormat ?? 'ts';
    });

/// The line's own description of itself, asked once per session and shared by
/// [xtreamLiveFormatProvider] and catch-up's clock offset
/// ([XtreamAccountInfo.serverOffset]). Null when the panel cannot be asked:
/// both have a safe fallback, and neither should stop a channel playing.
final xtreamLineInfoProvider =
    FutureProvider.family<XtreamAccountInfo?, XtreamAccount>((
      ref,
      account,
    ) async {
      try {
        final client = await ref.watch(xtreamClientProvider(account).future);
        return await client.authenticate();
      } catch (_) {
        return null;
      }
    });

/// (account, catalogue) — Riverpod families take one argument.
typedef XtreamScope = (XtreamAccount, XtreamCatalogue);

final xtreamCategoriesProvider =
    FutureProvider.family<List<XtreamCategory>, XtreamScope>((
      ref,
      scope,
    ) async {
      final (account, catalogue) = scope;
      final client = await ref.watch(xtreamClientProvider(account).future);
      return switch (catalogue) {
        XtreamCatalogue.live => client.liveCategories(),
        XtreamCatalogue.vod => client.vodCategories(),
        XtreamCatalogue.series => client.seriesCategories(),
      };
    });

/// [all] narrowed to the channels picked from a category, or all of them when
/// nothing was picked (the whole category is kept).
///
/// A picked channel the panel no longer lists simply drops out; the pick is not
/// an error. Order is the panel's, not the order of picking.
List<XtreamChannel> pickChannels(List<XtreamChannel> all, List<String>? picks) {
  if (picks == null || picks.isEmpty) return all;
  final wanted = picks.toSet();
  return [
    for (final c in all)
      if (wanted.contains(c.streamId)) c,
  ];
}

/// [channels] without those whose name has a hidden word in it. Applied to the
/// channels of the categories that were kept, after any picks, so a channel the
/// user hid is gone from Live TV whichever category it sits in.
List<XtreamChannel> withoutHidden(
  List<XtreamChannel> channels,
  HiddenWords hidden,
) =>
    hidden.isEmpty
        ? channels
        : [
            for (final c in channels)
              if (!hidden.matches(c.name)) c,
          ];

/// Every channel in one category, for the screen that picks among them. Not the
/// chosen categories: that is [xtreamChannelsProvider], which applies the picks.
final xtreamCategoryChannelsProvider =
    FutureProvider.family<List<XtreamChannel>, (XtreamAccount, String)>((
      ref,
      arg,
    ) async {
      final client = await ref.watch(xtreamClientProvider(arg.$1).future);
      return client.liveStreams(arg.$2);
    });

/// Every live channel on the line, for searching channels by name in the
/// category picker (#48). See [XtreamClient.allLiveStreams] for why this one
/// call is allowed. Auto-disposed, so the list is gone once the picker that
/// asked for it closes; keyed by the account the picker opened with, which
/// stays the same object while it is open.
final xtreamAllLiveChannelsProvider = FutureProvider.autoDispose
    .family<List<XtreamChannel>, XtreamAccount>(
      // As for [xtreamChannelsProvider]: no automatic retries of a 5 MB call.
      retry: (_, _) => null,
      (ref, account) async {
        final client = await ref.watch(xtreamClientProvider(account).future);
        return client.allLiveStreams();
      },
    );

/// Whether [channel] is in Live TV under [selected] categories and [picks]:
/// its category is kept, and either kept whole or with it picked.
bool isChannelKept(
  XtreamChannel channel,
  Set<String> selected,
  Map<String, List<String>> picks,
) {
  if (!selected.contains(channel.categoryId)) return false;
  final picked = picks[channel.categoryId];
  return picked == null || picked.isEmpty || picked.contains(channel.streamId);
}

/// Ticks or unticks one channel found by the picker's channel search (#48),
/// in the same model the channel picker writes: a category kept, and an
/// optional list of picks narrowing it, empty meaning the whole category.
///
/// [inCategory] is every channel id of [channel]'s category that Live TV
/// would show (hidden words already applied), in the panel's order. It is
/// needed only to untick one channel from a category kept whole, which
/// starts a narrowed list from all the others, as unticking does in the
/// channel picker. Picking every channel of a category stores it as whole,
/// for the reason the channel picker gives: a channel added later should not
/// be silently left out.
({Set<String> selected, Map<String, List<String>> picks}) toggleChannelKept({
  required XtreamChannel channel,
  required Set<String> selected,
  required Map<String, List<String>> picks,
  required List<String> inCategory,
}) {
  final cat = channel.categoryId;
  final nextSelected = {...selected};
  final nextPicks = {...picks};
  final current = picks[cat] ?? const <String>[];

  if (isChannelKept(channel, selected, picks)) {
    final remaining = current.isEmpty
        ? [
            for (final id in inCategory)
              if (id != channel.streamId) id,
          ]
        : [
            for (final id in current)
              if (id != channel.streamId) id,
          ];
    if (remaining.isEmpty) {
      // The last channel kept from it: the category goes too, since a
      // category with nothing picked would be read as the whole of it.
      nextSelected.remove(cat);
      nextPicks.remove(cat);
    } else {
      nextPicks[cat] = remaining;
    }
  } else {
    final added = selected.contains(cat)
        ? [...current, channel.streamId]
        : [channel.streamId];
    nextSelected.add(cat);
    final all = inCategory.toSet();
    if (all.isNotEmpty && all.difference(added.toSet()).isEmpty) {
      nextPicks.remove(cat);
    } else {
      nextPicks[cat] = added;
    }
  }
  return (selected: nextSelected, picks: nextPicks);
}

/// Channels for the categories the user actually chose (§4.1).
final xtreamChannelsProvider =
    FutureProvider.family<List<XtreamChannel>, XtreamAccount>(
      // No automatic retry, as for AI search (ai_controller.dart). Riverpod 3
      // retries a failed provider up to ten times with a growing delay, so
      // with the panel down a refresh spun for about half a minute before
      // saying anything, every category asked again on each round, against a
      // line §4 says may allow one connection. Refresh and Try again are the
      // retries; the person decides.
      retry: (_, _) => null,
      (ref, account) async {
      if (account.liveCategoryIds.isEmpty) return const [];
      // Watched, so adding a word takes effect without a restart.
      final hidden = HiddenWords(ref.watch(hiddenWordsProvider));

      // The first build in a process opens on the list kept from last time
      // (live_channel_cache.dart) and, when that is old, fetches again behind
      // it: the next build skips this and goes to the panel, and the tab keeps
      // showing what it has until the new list arrives. Later builds (Refresh,
      // a changed hidden word) always go to the panel.
      if (ref.read(_liveCacheTriedProvider).add(account.id)) {
        try {
          final cache = await ref.read(libraryCacheProvider.future);
          final kept = await readLiveChannels(cache, account);
          if (kept != null) {
            xtreamChannelsFetchedAt[account.id] = kept.at;
            if (DateTime.now().difference(kept.at) >= liveChannelsFreshFor) {
              Future.microtask(ref.invalidateSelf);
            }
            return withoutHidden(kept.channels, hidden);
          }
        } catch (_) {}
      }

      final client = await ref.watch(xtreamClientProvider(account).future);

      Object? firstError;
      var failed = 0;
      final pages = await Future.wait(
        account.liveCategoryIds.map((id) async {
          try {
            return pickChannels(
              await client.liveStreams(id),
              account.liveChannelPicks[id],
            );
          } catch (e) {
            // One bad category should cost its own channels, not the whole list.
            firstError ??= e;
            failed++;
            return const <XtreamChannel>[];
          }
        }),
      );
      // Every category failing is the panel or the network being down, not a
      // set of empty categories. Until 2026-11-01 it read as "Those categories
      // returned no channels", with no Retry; and once Live TV could be
      // refreshed, it would have replaced a good list with an empty one.
      // Thrown, the tab keeps what it had and says the refresh failed.
      if (failed == account.liveCategoryIds.length) throw firstError!;
      final fetchedAt = DateTime.now();
      xtreamChannelsFetchedAt[account.id] = fetchedAt;
      final all = pages.expand((page) => page).toList();
      // Before the hidden words are applied, so changing them needs no refetch
      // of what is kept. Not waited for: the list is ready now.
      unawaited(() async {
        try {
          await writeLiveChannels(
            await ref.read(libraryCacheProvider.future),
            account,
            all,
            fetchedAt,
          );
        } catch (_) {}
      }());
      return withoutHidden(all, hidden);
    });

/// The accounts whose kept channel list this process has already tried, so
/// only the first build of [xtreamChannelsProvider] reads it. Per container.
final _liveCacheTriedProvider = Provider<Set<String>>((ref) => <String>{});

/// How old a kept channel list may be and still stand without a fetch behind
/// it. The same guess as the tab's `staleAfter`: panels change their line-ups
/// rarely.
const liveChannelsFreshFor = Duration(hours: 6);

/// When each line's channel list was last fetched whole, for the Live TV tab
/// to refetch one that has gone stale (live_tv_tab.dart).
///
/// The list lives in memory for the life of the process, and on Android TV
/// that can be days: the app is rarely killed, so a channel the panel added
/// would not appear until it was. A plain map rather than provider state,
/// because it is written while [xtreamChannelsProvider] builds, and only read
/// by the tab when it decides whether to refresh; nothing rebuilds on it.
final xtreamChannelsFetchedAt = <String, DateTime>{};

/// Panel movies and series, as catalogue items for the shared grid.
///
/// Never calls the unfiltered endpoints — Phase 0 measured those at 26.2 MB
/// across 69,397 items for VOD alone. Nothing selected means nothing fetched,
/// which is what opt-in is for.
final xtreamCatalogProvider =
    FutureProvider.family<List<CatalogItem>, XtreamScope>((ref, scope) async {
      final (account, catalogue) = scope;
      final ids = account.categoriesFor(catalogue);
      if (ids.isEmpty) return const [];

      final client = await ref.watch(xtreamClientProvider(account).future);

      // Category names, only to guess a language from. Best effort: a panel that
      // will not list them costs the language filter its guesses, not the catalogue
      // its titles.
      final names = <String, String>{};
      try {
        for (final c in await ref.watch(
          xtreamCategoriesProvider(scope).future,
        )) {
          names[c.id] = c.name;
        }
      } catch (_) {}

      final pages = await Future.wait(
        ids.map((id) async {
          final language = switch (names[id]) {
            final name? => languageOfCategory(name),
            null => null,
          };
          try {
            return switch (catalogue) {
              XtreamCatalogue.vod => [
                for (final v in await client.vodStreams(id))
                  CatalogItem(
                    source: CatalogSource.xtream,
                    sourceId: account.id,
                    kind: CatalogKind.movie,
                    // The container extension is part of the playback URL and is
                    // not recoverable later, so it rides along in the id.
                    id: '${v.streamId}.${v.containerExtension}',
                    title: v.name,
                    year: v.year,
                    posterUrl: v.posterUrl,
                    addedAt: v.addedAt,
                    language: language,
                    shelf: names[id],
                  ),
              ],
              XtreamCatalogue.series => [
                for (final s in await client.series(id))
                  CatalogItem(
                    source: CatalogSource.xtream,
                    sourceId: account.id,
                    kind: CatalogKind.show,
                    id: s.seriesId,
                    title: s.name,
                    year: s.year,
                    posterUrl: s.posterUrl,
                    addedAt: s.addedAt,
                    language: language,
                    shelf: names[id],
                  ),
              ],
              XtreamCatalogue.live => const <CatalogItem>[],
            };
          } catch (_) {
            return const <CatalogItem>[];
          }
        }),
      );
      return pages.expand((page) => page).toList();
    });

/// Seasons and episodes of one panel series.
final xtreamSeriesInfoProvider =
    FutureProvider.family<List<XtreamSeason>, (XtreamAccount, String)>((
      ref,
      arg,
    ) async {
      final client = await ref.watch(xtreamClientProvider(arg.$1).future);
      return client.seriesInfo(arg.$2);
    });
