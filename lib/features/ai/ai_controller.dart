import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/theme/relay_theme.dart';
import '../../data/ai/ai_provider.dart';
import '../../data/ai/fallback_client.dart';
import '../../data/ai/natural_search.dart';
import '../../data/ai/text_client.dart';
import '../../domain/models/catalog_item.dart';
import '../library/library_screen.dart' show libraryItemsProvider;
import '../library/library_tab.dart';
import '../settings/settings_controller.dart';
import '../../i18n/strings.g.dart';

const _kProvider = 'ai.provider';
const _kConsent = 'ai.consent';
const _kKey = 'ai.key';
const _kBackups = 'ai.backups';
String _backupKeyName(int i) => 'ai.backupKey.$i';

/// A configured provider with its key joined back in.
class AiSetup {
  const AiSetup(this.config, this.apiKey);

  final AiProviderConfig config;

  /// Null for a local provider that needs none.
  final String? apiKey;
}

/// The one configured AI provider, or null.
///
/// One at a time for now: section 9 describes several, but nothing yet chooses
/// between them, and a list with one active member is more UI than the first
/// feature earns. The config is non-secret and lives in the settings box; the
/// key goes only to secure storage (section 3, which forbids secrets in the
/// unencrypted box). No provider means no AI UI anywhere (section 9.1).
final aiSetupProvider = AsyncNotifierProvider<AiSetupController, AiSetup?>(
  AiSetupController.new,
);

class AiSetupController extends AsyncNotifier<AiSetup?> {
  static const _storage = FlutterSecureStorage();

  @override
  Future<AiSetup?> build() async {
    final config = AiProviderConfig.fromJson(
      ref.read(appSettingsStoreProvider).getStringMap(_kProvider),
    );
    if (config == null) return null;
    final key = await _storage.read(key: _kKey);
    return AiSetup(config, key == null || key.isEmpty ? null : key);
  }

  /// Tries the provider with a one-word request, and only saves it if that
  /// works, so a typo is reported here and not later as a search that fails.
  /// Throws [AiException] with a message fit to show.
  Future<void> save(AiProviderConfig config, String? key) async {
    final trimmedKey = key?.trim();
    if (config.baseUrl.isEmpty || config.model.isEmpty) {
      throw AiException(tr.ai.errors.fillIn);
    }
    if (!config.isLocal && (trimmedKey == null || trimmedKey.isEmpty)) {
      throw AiException(tr.ai.errors.needsKey);
    }

    await OpenAiCompatibleClient(
      baseUrl: config.baseUrl,
      model: config.model,
      apiKey: trimmedKey,
      extraBody: config.requestExtras,
    ).complete(
      system: 'Reply with the single word OK.',
      user: 'ping',
      maxTokens: 8,
    );

    await ref
        .read(appSettingsStoreProvider)
        .setStringMap(_kProvider, config.toJson());
    if (trimmedKey != null && trimmedKey.isNotEmpty) {
      await _storage.write(key: _kKey, value: trimmedKey);
    } else {
      await _storage.delete(key: _kKey);
    }
    state = AsyncData(AiSetup(config, trimmedKey));
  }

  /// Stores a provider that arrived from another device (§17) without trying
  /// it again: it was tried when it was saved there, and a TV that is offline
  /// for a moment should still take it.
  ///
  /// Consent is deliberately not part of this. §9.3's moment belongs to the
  /// person at this device, so the first feature to use the provider asks.
  Future<void> restore(AiProviderConfig config, String? key) async {
    final trimmedKey = key?.trim();
    await ref
        .read(appSettingsStoreProvider)
        .setStringMap(_kProvider, config.toJson());
    if (trimmedKey != null && trimmedKey.isNotEmpty) {
      await _storage.write(key: _kKey, value: trimmedKey);
    } else {
      await _storage.delete(key: _kKey);
    }
    state = AsyncData(
      AiSetup(
        config,
        trimmedKey == null || trimmedKey.isEmpty ? null : trimmedKey,
      ),
    );
  }

  /// Forgets the provider, its key and every consent given for it.
  Future<void> remove() async {
    await ref.read(appSettingsStoreProvider).setStringMap(_kProvider, const {});
    await _storage.delete(key: _kKey);
    await ref.read(aiConsentProvider.notifier).clear();
    // The picks were made by this provider and mean nothing without it.
    await ref.read(appSettingsStoreProvider).setString('ai.recs', '');
    // Backups only mean something behind a main provider, and the consent
    // just cleared covered them too.
    await ref.read(aiBackupsProvider.notifier).clear();
    state = const AsyncData(null);
  }
}

/// The providers after the first, tried in order when the one before does
/// not answer. The person sees one list ("AI providers", any number, the order
/// they were added); the first is [aiSetupProvider] and the rest are here,
/// which is only how it is stored: [add] and [removeProvider] treat them as
/// one list.
///
/// §9 describes several configured providers; until 2026-11-29 only one could
/// be set. Free and rate-limited models fail often enough that a lookup should
/// try the next one before it gives up (fallback_client.dart). Each one is
/// tried with a one-word request before it is saved, like the main provider,
/// and keeps its key in secure storage under its position. They travel in
/// §17's bundle with the main provider, in order (changed 2026-11-29: they were
/// left out at first, which left a device that received the settings with no
/// fallback until the others were typed in again).
final aiBackupsProvider =
    AsyncNotifierProvider<AiBackupsController, List<AiSetup>>(
      AiBackupsController.new,
    );

class AiBackupsController extends AsyncNotifier<List<AiSetup>> {
  static const _storage = FlutterSecureStorage();

  @override
  Future<List<AiSetup>> build() async {
    final raw = ref.read(appSettingsStoreProvider).getString(_kBackups);
    if (raw == null || raw.isEmpty) return const [];
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return const [];
    }
    if (decoded is! List) return const [];
    final out = <AiSetup>[];
    for (final (i, item) in decoded.indexed) {
      if (item is! Map) continue;
      final config = AiProviderConfig.fromJson({
        for (final e in item.entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String,
      });
      if (config == null) continue;
      final key = await _storage.read(key: _backupKeyName(i));
      out.add(AiSetup(config, key == null || key.isEmpty ? null : key));
    }
    return out;
  }

  /// Tries [config] and adds it after the others; the first one added becomes
  /// the main provider. Throws [AiException] with a message fit to show,
  /// including when the same provider and model is already in the list, which
  /// would only ask the same thing twice.
  Future<void> add(AiProviderConfig config, String? key) async {
    final trimmedKey = key?.trim();
    final current = state.value ?? const <AiSetup>[];
    final main = await ref.read(aiSetupProvider.future);
    if (main == null) {
      await ref.read(aiSetupProvider.notifier).save(config, key);
      return;
    }
    if (config.baseUrl.isEmpty || config.model.isEmpty) {
      throw AiException(tr.ai.errors.fillIn);
    }
    if (!config.isLocal && (trimmedKey == null || trimmedKey.isEmpty)) {
      throw AiException(tr.ai.errors.needsKey);
    }
    final same = [main, ...current].any(
      (s) =>
          s.config.baseUrl == config.baseUrl && s.config.model == config.model,
    );
    if (same) throw AiException(tr.ai.errors.alreadyAdded);

    await OpenAiCompatibleClient(
      baseUrl: config.baseUrl,
      model: config.model,
      apiKey: trimmedKey,
      extraBody: config.requestExtras,
    ).complete(
      system: 'Reply with the single word OK.',
      user: 'ping',
      maxTokens: 8,
    );
    await _write([
      ...current,
      AiSetup(
        config,
        trimmedKey == null || trimmedKey.isEmpty ? null : trimmedKey,
      ),
    ]);
  }

  /// Removes the provider at [index] of the whole list (0 is the main one).
  /// Removing the main one promotes the next, so the person's list stays a
  /// list; removing the last one leaves none, and with it the consents given
  /// (§9.3), as before.
  Future<void> removeProvider(int index) async {
    final backups = [...?state.value];
    if (index == 0) {
      final main = ref.read(aiSetupProvider).value;
      if (backups.isEmpty) {
        await ref.read(aiSetupProvider.notifier).remove();
        return;
      }
      final next = backups.removeAt(0);
      await ref.read(aiSetupProvider.notifier).restore(next.config, next.apiKey);
      await _write(backups);
      if (main != null) {
        await ref.read(aiConsentProvider.notifier).forget(main.config);
      }
      return;
    }
    if (index < 0 || index > backups.length) return;
    final removed = backups.removeAt(index - 1);
    await _write(backups);
    await ref.read(aiConsentProvider.notifier).forget(removed.config);
  }

  Future<void> clear() => _write(const []);

  /// Replaces the providers after the first with ones that arrived from another
  /// device (§17), untried like [AiSetupController.restore] and with no consent.
  Future<void> restoreAll(List<AiSetup> next) => _write(next);

  /// Rewrites the list and every key by position, so a removal in the middle
  /// leaves no key under a stale number.
  Future<void> _write(List<AiSetup> next) async {
    final previous = state.value?.length ?? 0;
    await ref
        .read(appSettingsStoreProvider)
        .setString(
          _kBackups,
          jsonEncode([for (final s in next) s.config.toJson()]),
        );
    for (var i = 0; i < next.length; i++) {
      final k = next[i].apiKey;
      if (k == null) {
        await _storage.delete(key: _backupKeyName(i));
      } else {
        await _storage.write(key: _backupKeyName(i), value: k);
      }
    }
    for (var i = next.length; i < previous; i++) {
      await _storage.delete(key: _backupKeyName(i));
    }
    state = AsyncData(next);
  }
}

/// Every provider that may be asked, main first.
final aiChainProvider = Provider<List<AiSetup>>((ref) {
  final main = ref.watch(aiSetupProvider).value;
  if (main == null) return const [];
  return [main, ...?ref.watch(aiBackupsProvider).value];
});

final aiClientProvider = Provider<TextGenerationClient?>((ref) {
  final setup = ref.watch(aiSetupProvider).value;
  if (setup == null) return null;
  return OpenAiCompatibleClient(
    baseUrl: setup.config.baseUrl,
    model: setup.config.model,
    apiKey: setup.apiKey,
    extraBody: setup.config.requestExtras,
  );
});

/// The client for [feature]: the main provider, then each backup the person
/// has allowed that feature to send to, tried in that order
/// (fallback_client.dart).
///
/// With no backup this is exactly [aiClientProvider], so a test that
/// overrides that still holds. A backup without consent is skipped, not asked
/// about here: consent is the dialog's job ([ensureAiConsent] grants every
/// provider in the chain at once, naming them all).
final aiFeatureClientProvider =
    Provider.family<TextGenerationClient?, AiFeature>((ref, feature) {
      final main = ref.watch(aiClientProvider);
      if (main == null) return null;
      final chain = ref.watch(aiChainProvider);
      ref.watch(aiConsentProvider);
      final consent = ref.read(aiConsentProvider.notifier);
      final backups = [
        for (final s in chain.skip(1))
          if (consent.allows(feature, s.config)) s,
      ];
      if (backups.isEmpty) return main;
      return FallbackTextClient([
        FallbackLink(chain.first.config.displayName, main),
        for (final s in backups)
          FallbackLink(
            s.config.displayName,
            OpenAiCompatibleClient(
              baseUrl: s.config.baseUrl,
              model: s.config.model,
              apiKey: s.apiKey,
              extraBody: s.config.requestExtras,
            ),
          ),
      ]);
    });

/// Which feature has been allowed to send which kind of data to which provider
/// (section 9.3, `AiConsentRecord`): one grant per feature and provider, so
/// allowing one feature never allows another, and changing provider asks again.
/// Local providers are exempt, since nothing reaches a third party.
final aiConsentProvider =
    NotifierProvider<AiConsentController, Map<String, String>>(
      AiConsentController.new,
    );

class AiConsentController extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() =>
      ref.read(appSettingsStoreProvider).getStringMap(_kConsent);

  static String keyFor(AiFeature feature, AiProviderConfig config) =>
      '${feature.name}|${config.host}';

  /// When it was granted, or null.
  DateTime? grantedAt(AiFeature feature, AiProviderConfig config) =>
      DateTime.tryParse(state[keyFor(feature, config)] ?? '');

  bool allows(AiFeature feature, AiProviderConfig config) =>
      config.isLocal || grantedAt(feature, config) != null;

  Future<void> grant(AiFeature feature, AiProviderConfig config) => _write({
    ...state,
    keyFor(feature, config): DateTime.now().toIso8601String(),
  });

  /// Stops the feature sending, and keeps the key.
  Future<void> revoke(AiFeature feature, AiProviderConfig config) =>
      _write({...state}..remove(keyFor(feature, config)));

  Future<void> clear() => _write(const {});

  /// Drops every grant for [config]'s host, for a provider that was removed:
  /// without this, adding the same provider again later would be allowed
  /// silently by a consent given for the one removed.
  Future<void> forget(AiProviderConfig config) => _write({
    for (final e in state.entries)
      if (!e.key.endsWith('|${config.host}')) e.key: e.value,
  });

  Future<void> _write(Map<String, String> next) async {
    state = next;
    await ref.read(appSettingsStoreProvider).setStringMap(_kConsent, next);
  }
}

/// Asks for consent the first time [feature] is about to send data to this
/// provider. True when it may go ahead.
///
/// Names the provider and the data (section 9.3 forbids "AI service"), and is
/// per feature, so it appears once for each. A local provider never sees it.
Future<bool> ensureAiConsent(
  BuildContext context,
  WidgetRef ref,
  AiFeature feature,
) async {
  final config = ref.read(aiSetupProvider).value?.config;
  if (config == null) return false;
  final consent = ref.read(aiConsentProvider.notifier);
  // Backups are asked for in the same dialog, by name, so the person agrees
  // to every provider their data may reach, not only the first.
  final everyone = [
    config,
    for (final s in ref.read(aiBackupsProvider).value ?? const <AiSetup>[])
      s.config,
  ];
  if (everyone.every((c) => consent.allows(feature, c))) return true;
  final names = everyone.map((c) => c.displayName).join(', ');

  final t = RelayTheme.of(context);
  final allow = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: t.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Text(
        tr.ai.consentTitle(provider: names),
        style: TextStyle(
          color: t.ink,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        [
          tr.ai.consentBody(
            feature: feature.label,
            provider: names,
            sends: feature.dataSent,
          ),
          ?feature.timing,
          tr.ai.consentTail,
        ].join('\n\n'),
        style: TextStyle(color: t.inkDim, fontSize: 14, height: 1.55),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          style: TextButton.styleFrom(foregroundColor: t.inkDim),
          child: Text(tr.ai.notNow),
        ),
        FilledButton(
          autofocus: true,
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: t.accent,
            foregroundColor: t.accentInk,
          ),
          child: Text(tr.ai.allow),
        ),
      ],
    ),
  );
  if (allow != true) return false;
  for (final c in everyone) {
    if (!consent.allows(feature, c)) await consent.grant(feature, c);
  }
  return true;
}

/// How far a search has got, and what it has found so far.
class AiSearchProgress {
  const AiSearchProgress({
    this.items = const [],
    this.total = 0,
    this.covered = 0,
    this.searched = 0,
    this.parts = 0,
    this.partsFailed = 0,
    this.done = false,
  });

  /// Picks so far, in the order they arrived. An item never moves once shown,
  /// so a later answer adds to the end and does not shuffle what is on screen.
  final List<CatalogItem> items;

  /// Distinct titles in the library, and how many of them went into a request.
  /// They differ only for a library past [naturalSearchMaxChunks] requests.
  final int total;
  final int covered;

  /// Titles whose request has been answered, or has failed.
  final int searched;

  final int parts;

  /// Requests that failed (a rate limit, no network), whose titles were not
  /// searched. Everything else in the library was.
  final int partsFailed;
  final bool done;

  bool get truncated => covered < total;

  AiSearchProgress copyWith({
    List<CatalogItem>? items,
    int? searched,
    int? partsFailed,
    bool? done,
  }) => AiSearchProgress(
    items: items ?? this.items,
    total: total,
    covered: covered,
    searched: searched ?? this.searched,
    parts: parts,
    partsFailed: partsFailed ?? this.partsFailed,
    done: done ?? this.done,
  );
}

/// Most picks kept from a whole search, however many parts answer.
const aiSearchMaxResults = 36;

/// One more try for a part that failed, after [aiSearchRetryDelayProvider]. Free
/// tiers answer a burst with a rate limit and a router sometimes sends back
/// nothing, and both usually pass on a second ask, whereas dropping that part
/// meant a slice of the library silently went unsearched (seen on the Google TV
/// emulator, 2026-10-09: 1 of 6 parts failed on the first real run).
const aiSearchRetries = 1;

/// A provider, so a test can run without waiting.
final aiSearchRetryDelayProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 2),
);

/// How many requests of one search are in flight at once. Two: enough that the
/// slowest part is not the only thing waited on, few enough that a free tier's
/// rate limit is not hit by a single search.
const aiSearchConcurrency = 2;

/// Library titles a model picked for [query] (section 9.2), as they are found.
///
/// A library past a few hundred titles does not fit one request that a free or
/// local model can handle, and cutting it at the first few hundred (which this
/// did until 2026-10-09) meant most of it was never searched, silently. So it is
/// sent in parts, [aiSearchConcurrency] at a time, and this emits again as each
/// part is answered: the first picks appear after the first part, and the rest
/// join them. Each pick is checked against its title (see [parseCheckedPicks]);
/// one that is not, is dropped.
///
/// One part failing does not fail the search. Only when every part has does it
/// become an error. Leaving the screen stops it asking for more.
///
/// Re-checks consent itself, so no caller can reach the provider around the
/// dialog; the screen asks first and this is the backstop.
final aiSearchProvider = StreamProvider.autoDispose
    .family<AiSearchProgress, String>(
      // No automatic retry. Riverpod 3 retries a provider that fails, up to ten
      // times with a growing delay, for anything that is an Exception, which an
      // AiException is. For this provider that is ten more rounds of paid
      // requests after a rate limit or a bad key, the whole multi-part search
      // each time, with the spinner up throughout. A failure here is shown, and
      // the person decides whether to try again.
      retry: (_, _) => null,
      (ref, query) {
        final setup = ref.watch(aiSetupProvider).value;
        final client = ref.watch(
          aiFeatureClientProvider(AiFeature.naturalSearch),
        );
        if (setup == null || client == null) {
          throw AiException(tr.ai.errors.notSetUp);
        }
        if (!ref
            .read(aiConsentProvider.notifier)
            .allows(AiFeature.naturalSearch, setup.config)) {
          throw AiException(tr.ai.errors.searchOff);
        }

        final retryDelay = ref.read(aiSearchRetryDelayProvider);
        final controller = StreamController<AiSearchProgress>();
        var cancelled = false;
        ref.onDispose(() {
          cancelled = true;
          controller.close();
        });

        void emit(AiSearchProgress p) {
          if (!cancelled && !controller.isClosed) controller.add(p);
        }

        Future<void> run() async {
          final library = <CatalogItem>[];
          for (final tab in [LibraryTab.movies, LibraryTab.series]) {
            try {
              library.addAll(await ref.read(libraryItemsProvider(tab).future));
            } catch (_) {}
          }
          if (cancelled) return;

          final cut = buildLibraryChunks(library);
          var progress = AiSearchProgress(
            total: cut.total,
            covered: cut.covered,
            parts: cut.chunks.length,
          );
          if (cut.chunks.isEmpty) {
            emit(progress.copyWith(done: true));
            return;
          }
          emit(progress);

          Object? firstError;
          var next = 0;

          Future<void> worker() async {
            while (!cancelled && next < cut.chunks.length) {
              final chunk = cut.chunks[next++];
              try {
                String answer;
                for (var attempt = 0; ; attempt++) {
                  try {
                    answer = await client.complete(
                      system: naturalSearchCheckedSystemPrompt,
                      user: naturalSearchUserMessage(query, chunk),
                      maxTokens: aiPickMaxTokens,
                    );
                    break;
                  } catch (_) {
                    if (cancelled || attempt >= aiSearchRetries) rethrow;
                    await Future<void>.delayed(retryDelay);
                    if (cancelled) return;
                  }
                }
                if (cancelled) return;
                final found = parseCheckedPicks(answer, chunk);
                progress = progress.copyWith(
                  items: [
                    ...progress.items,
                    ...found,
                  ].take(aiSearchMaxResults).toList(),
                  searched: progress.searched + chunk.items.length,
                );
              } catch (e) {
                if (cancelled) return;
                firstError ??= e;
                progress = progress.copyWith(
                  searched: progress.searched + chunk.items.length,
                  partsFailed: progress.partsFailed + 1,
                );
              }
              emit(progress);
            }
          }

          await Future.wait([
            for (var i = 0; i < aiSearchConcurrency; i++) worker(),
          ]);
          if (cancelled) return;

          if (progress.partsFailed == progress.parts) {
            if (!controller.isClosed) {
              controller.addError(
                firstError is AiException
                    ? firstError as AiException
                    : AiException('${firstError ?? tr.ai.errors.searchFailed}'),
              );
            }
          } else {
            // Kept once finished, so coming back to the same search shows the
            // answer and does not ask the provider again.
            ref.keepAlive();
            emit(progress.copyWith(done: true));
          }
        }

        unawaited(
          run().whenComplete(() {
            if (!controller.isClosed) controller.close();
          }),
        );
        return controller.stream;
      },
    );
