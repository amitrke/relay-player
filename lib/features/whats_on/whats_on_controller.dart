import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../data/ai/ai_provider.dart';
import '../../data/ai/gemini_grounded.dart';
import '../../data/ai/text_client.dart';
import '../../data/search/brave_search.dart';
import '../../data/whats_on/channel_match.dart';
import '../../data/whats_on/whats_on.dart';
import '../../data/xtream/xtream_account_store.dart';
import '../../data/xtream/xtream_client.dart';
import '../advanced_sources/xtream_controller.dart';
import '../ai/ai_controller.dart';
import '../../i18n/strings.g.dart';

const _kBraveKey = 'websearch.braveKey';

/// The person's Brave Search API key, or null (#50).
///
/// Secure storage only, like every other key (§3). Not in §17's transfer
/// allowlist: a key is a secret and a paid one, and the issue's test list
/// says it stays on the device it was typed on.
final braveKeyProvider = AsyncNotifierProvider<BraveKeyController, String?>(
  BraveKeyController.new,
);

/// How a client is made from a key. Overridden in tests.
final webSearchClientFactoryProvider =
    Provider<WebSearchClient Function(String key)>(
      (ref) => BraveSearchClient.new,
    );

class BraveKeyController extends AsyncNotifier<String?> {
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> build() async {
    final key = await _storage.read(key: _kBraveKey);
    return key == null || key.trim().isEmpty ? null : key;
  }

  /// Tries [key] with a one-result search and saves it only if that works,
  /// so a typo shows here and not as a lookup that fails later. That one
  /// search is billed like any other. Throws [WebSearchException].
  Future<void> save(String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) throw WebSearchException(tr.whatsOn.errors.noKey);
    await ref
        .read(webSearchClientFactoryProvider)(trimmed)
        .search('weather', count: 1);
    await _storage.write(key: _kBraveKey, value: trimmed);
    state = AsyncData(trimmed);
  }

  Future<void> remove() async {
    await _storage.delete(key: _kBraveKey);
    state = const AsyncData(null);
  }
}

/// Whether What's on can be offered: an AI provider, and a way to search.
/// Gemini searches Google itself (gemini_grounded.dart); any other provider
/// needs a Brave key, because Brave only finds pages and the model reads
/// them (#50).
final whatsOnAvailableProvider = Provider<bool>((ref) {
  final setup = ref.watch(aiSetupProvider).value;
  if (setup == null) return false;
  return setup.config.isGemini || ref.watch(braveKeyProvider).value != null;
});

/// How a grounded Gemini client is made. Overridden in tests.
final geminiGroundedFactoryProvider =
    Provider<GeminiGroundedClient Function(String key, String model)>(
      (ref) =>
          (key, model) => GeminiGroundedClient(apiKey: key, model: model),
    );

/// Which search a lookup used, for the attribution under the results.
enum WhatsOnEngine { brave, google }

/// The time a lookup reads as now. A provider so tests can fix it.
final whatsOnClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// What a lookup found, and when it was looked up: a schedule is a snapshot,
/// and games move (#50), so the screen says when.
class WhatsOnResult {
  const WhatsOnResult({
    required this.at,
    required this.searched,
    required this.engine,
    this.check,
    this.queries = const [],
  });

  final WhatsOnEngine engine;

  /// The searches a grounded model ran, shown as links to Google.
  final List<String> queries;

  List<WhatsOnEvent> get events => check?.events ?? const [];
  final DateTime at;

  /// How many pages the search returned, so "nothing found" can say whether
  /// the search found nothing or the pages had no times.
  final int searched;

  /// What the checks made of the model's answer; null when there was nothing
  /// to ask it about. Kept so an empty result can say which check emptied
  /// it (test finding 3, 2026-11-28): four empty lookups in the first test
  /// could not be told apart.
  final WhatsOnCheck? check;
}

/// One lookup, checked (whats_on.dart).
///
/// With Gemini as the AI provider, Gemini searches Google itself and cites
/// the pages it used (gemini_grounded.dart); a Brave key is not needed and
/// not used. With any other provider, [query] goes to Brave and the numbered
/// results to the provider.
///
/// Auto-disposed and never written anywhere: Brave's terms do not allow
/// results to be kept (brave_search.dart), and a schedule goes stale anyway.
/// No automatic retry: each try is a paid search and a paid model call, as
/// for AI search. Checks consent itself, so no caller reaches either service
/// around the dialog.
final whatsOnProvider = FutureProvider.autoDispose
    .family<WhatsOnResult, String>(retry: (_, _) => null, (ref, query) async {
      final setup = ref.watch(aiSetupProvider).value;
      final client = ref.watch(aiClientProvider);
      if (setup == null || client == null) {
        throw WebSearchException(tr.whatsOn.errors.notSetUp);
      }
      if (!ref
          .read(aiConsentProvider.notifier)
          .allows(AiFeature.whatsOn, setup.config)) {
        throw WebSearchException(tr.whatsOn.errors.notAllowed);
      }
      final now = ref.read(whatsOnClockProvider)();

      if (setup.config.isGemini) {
        final key = setup.apiKey;
        if (key == null) throw WebSearchException(tr.whatsOn.errors.notSetUp);
        final GroundedAnswer answer;
        try {
          answer = await ref
              .read(geminiGroundedFactoryProvider)(key, setup.config.model)
              .ask(
                system: whatsOnGroundedSystemPrompt,
                user: whatsOnGroundedUserMessage(query, now),
              );
        } on AiException catch (e) {
          throw WebSearchException(e.message);
        }
        return WhatsOnResult(
          at: now,
          engine: WhatsOnEngine.google,
          searched: answer.chunks.length,
          queries: answer.queries,
          check: checkWhatsOn(
            answer.text,
            now,
            (item) => groundedSourceOf(item, answer),
          ),
        );
      }

      final key = ref.watch(braveKeyProvider).value;
      if (key == null) throw WebSearchException(tr.whatsOn.errors.notSetUp);
      final results = await ref
          .read(webSearchClientFactoryProvider)(key)
          .search(query);
      if (results.isEmpty) {
        return WhatsOnResult(at: now, searched: 0, engine: WhatsOnEngine.brave);
      }
      final String answer;
      try {
        answer = await client.complete(
          system: whatsOnSystemPrompt,
          user: whatsOnUserMessage(query, results, now),
          maxTokens: aiPickMaxTokens,
        );
      } on AiException catch (e) {
        throw WebSearchException(e.message);
      }
      return WhatsOnResult(
        at: now,
        searched: results.length,
        engine: WhatsOnEngine.brave,
        check: checkWhatsOnNumbered(answer, results, now),
      );
    });

/// A channel of the person's own that carries an event's network.
class ChannelMatch {
  const ChannelMatch(this.account, this.channel);

  final XtreamAccount account;
  final XtreamChannel channel;
}

/// The person's Live TV channels that carry [network] (#50). Empty with
/// Advanced sources off, since then there are no accounts
/// ([xtreamAccountsProvider] is gated, §8). Reads the channels Live TV
/// already has, the kept ones, and matches on the device
/// (channel_match.dart): nothing about them is sent anywhere.
final whatsOnChannelsProvider = FutureProvider.autoDispose
    .family<List<ChannelMatch>, String>((ref, network) async {
      final all = <ChannelMatch>[];
      for (final account in ref.watch(xtreamAccountsProvider)) {
        try {
          final channels = await ref.watch(
            xtreamChannelsProvider(account).future,
          );
          all.addAll([for (final c in channels) ChannelMatch(account, c)]);
        } catch (_) {
          // A line that is down has no channels to offer; the event still
          // shows.
        }
      }
      return matchChannels(network, all, (m) => m.channel.name);
    });
