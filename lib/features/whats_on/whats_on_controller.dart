import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ai/ai_provider.dart';
import '../../data/ai/fallback_client.dart';
import '../../data/ai/gemini_grounded.dart';
import '../../data/ai/text_client.dart';
import '../../data/guide/xmltv_guide.dart';
import '../../data/whats_on/channel_match.dart';
import '../../data/whats_on/web_result.dart';
import '../../data/whats_on/whats_on.dart';
import '../../data/xtream/category_groups.dart';
import '../../data/xtream/hidden_words.dart';
import '../../data/xtream/xtream_account_store.dart';
import '../../data/xtream/xtream_client.dart';
import '../advanced_sources/hidden_words_controller.dart';
import '../advanced_sources/xtream_controller.dart';
import '../ai/ai_controller.dart';
import '../../i18n/strings.g.dart';
import 'guide_store.dart';

/// Whether What's on can be offered: a guide the person added, or Gemini as
/// the AI provider, which searches Google itself (gemini_grounded.dart).
/// Brave Search stood here until 2026-11-29 and is gone.
final whatsOnAvailableProvider = Provider<bool>((ref) {
  if ((ref.watch(guideUrlsProvider).value ?? const []).isNotEmpty) return true;
  return ref.watch(aiSetupProvider).value?.config.isGemini ?? false;
});

/// How a grounded Gemini client is made. Overridden in tests.
final geminiGroundedFactoryProvider =
    Provider<GeminiGroundedClient Function(String key, String model)>(
      (ref) =>
          (key, model) => GeminiGroundedClient(apiKey: key, model: model),
    );

/// How a guide is searched: the downloaded files, the words and the time.
/// Overridden in tests so no file or isolate is needed.
final guideSearchProvider =
    Provider<
      Future<List<GuideAiring>> Function(
        List<String> paths,
        List<String> words,
        DateTime now,
      )
    >(
      (ref) =>
          (paths, words, now) async => [
            for (final p in paths) ...await searchGuideFile(p, words, now),
          ],
    );

/// Where a lookup's events came from, for the line under the results.
enum WhatsOnEngine { guide, google }

/// The time a lookup reads as now. A provider so tests can fix it.
final whatsOnClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Most events a lookup lists.
const whatsOnMaxEvents = 8;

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

  /// How many pages (or guide airings) the search returned, so "nothing found"
  /// can say whether the search found nothing or the pages had no times.
  final int searched;

  /// What the checks made of a grounded model's answer; null for a guide,
  /// which has no answer to check. Kept so an empty result can say which check
  /// emptied it (test finding 3, 2026-11-28).
  final WhatsOnCheck? check;
}

/// One lookup (whats_on.dart).
///
/// With a guide added, the guide is searched on the device and its times are
/// used as they are; no AI is involved and nothing is sent anywhere. With no
/// guide and Gemini as the AI provider, Gemini searches Google itself and
/// cites the pages it used.
///
/// Auto-disposed and never kept: a schedule goes stale. No automatic retry:
/// a grounded lookup is a paid search and a paid model call. The grounded
/// path checks consent itself, so no caller reaches Google around the dialog.
final whatsOnProvider = FutureProvider.autoDispose
    .family<WhatsOnResult, String>(retry: (_, _) => null, (ref, query) async {
      final now = ref.read(whatsOnClockProvider)();
      // Awaited, not read as a value: while storage is still being read the
      // value is null, and a lookup that ran then would take the wrong
      // branch and be thrown away when the value arrived.
      final guides = await ref.watch(guideUrlsProvider.future);

      if (guides.isNotEmpty) {
        final files = await ref.watch(guideFilesProvider.future);
        final airings = await ref.read(guideSearchProvider)(
          [for (final f in files) f.path],
          guideQueryWords(query),
          now,
        );
        // Several guides can carry the same airing; list it once.
        final seen = <String>{};
        final unique = [
          for (final a in airings)
            if (seen.add(
              '${a.title}|${a.start.toIso8601String()}|${a.channelName}',
            ))
              a,
        ]..sort((a, b) => a.start.compareTo(b.start));
        final events = [
          for (final a in unique.take(whatsOnMaxEvents))
            WhatsOnEvent.fromGuide(a),
        ];
        return WhatsOnResult(
          at: now,
          engine: WhatsOnEngine.guide,
          searched: unique.length,
          check: WhatsOnCheck(
            events: events,
            listed: events.length,
            dropped: const {},
            readable: true,
          ),
        );
      }

      final setup = await ref.watch(aiSetupProvider.future);
      if (setup == null || !setup.config.isGemini) {
        throw WhatsOnException(tr.whatsOn.errors.notSetUp);
      }
      if (!ref
          .read(aiConsentProvider.notifier)
          .allows(AiFeature.whatsOn, setup.config)) {
        throw WhatsOnException(tr.whatsOn.errors.notAllowed);
      }
      final key = setup.apiKey;
      if (key == null) throw WhatsOnException(tr.whatsOn.errors.notSetUp);
      final GroundedAnswer answer;
      try {
        answer = await ref
            .read(geminiGroundedFactoryProvider)(key, setup.config.model)
            .ask(
              system: whatsOnGroundedSystemPrompt,
              user: whatsOnGroundedUserMessage(query, now),
            );
      } on AiException catch (e) {
        throw WhatsOnException(e.message);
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
    });

/// The channels What's on looks through for one line: the categories the
/// person chose in Live TV, **and the rest of the top-level groups those
/// belong to** ([categoriesInChosenGroups]).
///
/// Added 2026-11-29 after a real line listed "US: Comedy Central" under
/// "USA ➾ Movie", a category its owner had no reason to tick, so a guide's
/// Comedy Central showed no channel of theirs. A line files channels under
/// names that do not describe them (one called "USA ➾ News" holds 555), so
/// only the picked categories is too narrow, and every category (the 5 MB
/// call, §4.1) is wider than the person agreed to. The middle: wherever they
/// picked from "USA", look through all of "USA". Nothing picked, nothing
/// fetched; the catch-all group is never followed; at most 30 extra
/// categories are asked for, a few at a time, and one failing is skipped.
/// Held in memory for ten minutes, never written down.
///
/// This is read for matching only: Live TV itself still lists exactly what was
/// chosen, and a channel found here plays like any other.
final whatsOnScopeChannelsProvider = FutureProvider.autoDispose
    .family<List<XtreamChannel>, XtreamAccount>(retry: (_, _) => null, (
      ref,
      account,
    ) async {
      final link = ref.keepAlive();
      final timer = Timer(const Duration(minutes: 10), link.close);
      ref.onDispose(timer.cancel);

      final chosen = await ref.watch(xtreamChannelsProvider(account).future);
      if (account.liveCategoryIds.isEmpty) return chosen;
      try {
        final client = await ref.watch(xtreamClientProvider(account).future);
        final extra = categoriesInChosenGroups(
          await client.liveCategories(),
          account.liveCategoryIds.toSet(),
        );
        if (extra.isEmpty) return chosen;
        final hidden = HiddenWords(ref.watch(hiddenWordsProvider));
        final more = <XtreamChannel>[];
        // A few at a time: a line may allow one connection (§4).
        var next = 0;
        Future<void> worker() async {
          while (next < extra.length) {
            final id = extra[next++];
            try {
              more.addAll(await client.liveStreams(id));
            } catch (_) {
              // One category failing costs its own channels only.
            }
          }
        }

        await Future.wait([for (var i = 0; i < 3; i++) worker()]);
        final seen = {for (final c in chosen) c.streamId};
        return [
          ...chosen,
          for (final c in withoutHidden(more, hidden))
            if (seen.add(c.streamId)) c,
        ];
      } catch (_) {
        // The extra reach is a convenience: without it, the chosen
        // categories still answer.
        return chosen;
      }
    });

/// A channel of the person's own that carries an event's network.
class ChannelMatch {
  const ChannelMatch(this.account, this.channel);

  final XtreamAccount account;
  final XtreamChannel channel;
}

/// What the channel step found: the person's channels per guide channel, and
/// whether a model had a say.
class WhatsOnChannels {
  const WhatsOnChannels(this.byKey, {this.usedAi = false, this.answeredBy});

  /// Keyed by [WhatsOnEvent.channelKey].
  final Map<String, List<ChannelMatch>> byKey;

  /// A model chose the matches, as against names alone.
  final bool usedAi;

  /// The provider that answered, when more than one is set up.
  final String? answeredBy;
}

/// The person's Live TV channels that carry each event's channel (#50).
///
/// Empty with Advanced sources off, since then there are no accounts
/// ([xtreamAccountsProvider] is gated, §8). Reads the channels Live TV already
/// has, the kept ones.
///
/// **Two steps, the second optional.** On the device, words are compared
/// ([shortlistChannels], [matchChannels]). Then, for a guide's channels and
/// only when a provider is set up and the person has allowed What's on to
/// send to it, a model chooses among a shortlist of fifteen names per guide
/// channel (§21.6). That reverses this feature's first rule that no channel
/// name ever left the device: a guide and an IPTV list name a channel
/// differently ("US - NBC WHIZ Zanesville OH" and "WHIZ-DT"), and in the
/// 2026-11-29 eval name rules alone found none of the local stations while a
/// free model found every one it was offered. What is sent is names from the
/// shortlist and the guide's channel names; the consent text says so.
///
/// Every provider that is set up is tried in order (fallback_client.dart); if
/// all of them fail, or none is allowed, the on-device result stands, and
/// the lookup is not failed for want of a model.
final whatsOnChannelsProvider = FutureProvider.autoDispose
    .family<WhatsOnChannels, String>((ref, query) async {
      final result = await ref.watch(whatsOnProvider(query).future);
      if (result.events.isEmpty) return const WhatsOnChannels({});

      final all = <ChannelMatch>[];
      for (final account in ref.watch(xtreamAccountsProvider)) {
        try {
          final channels = await ref.watch(
            whatsOnScopeChannelsProvider(account).future,
          );
          all.addAll([for (final c in channels) ChannelMatch(account, c)]);
        } catch (_) {
          // A line that is down has no channels to offer; the event still
          // shows.
        }
      }
      if (all.isEmpty) return const WhatsOnChannels({});
      String nameOf(ChannelMatch m) => m.channel.name;

      // Name rules for every event, the way it was before a model: the
      // answer when no model runs, and what a model that says "none" falls
      // back to.
      final byKey = <String, List<ChannelMatch>>{};
      final guideKeys = <String, String>{}; // key -> network shown
      for (final e in result.events) {
        final key = e.channelKey;
        if (byKey.containsKey(key)) continue;
        byKey[key] = matchChannels(e.network, all, nameOf);
        if (e.fromGuide) guideKeys[key] = e.network;
      }
      if (guideKeys.isEmpty) return WhatsOnChannels(byKey);

      // The model step.
      final setup = await ref.watch(aiSetupProvider.future);
      if (setup == null ||
          !ref
              .read(aiConsentProvider.notifier)
              .allows(AiFeature.whatsOn, setup.config)) {
        return WhatsOnChannels(byKey);
      }
      final client = ref.watch(aiFeatureClientProvider(AiFeature.whatsOn));
      if (client == null) return WhatsOnChannels(byKey);

      final asked = <(String key, List<ChannelMatch> candidates)>[
        for (final key in guideKeys.keys)
          if (shortlistChannels(key, all, nameOf) case final c
              when c.isNotEmpty)
            (key, c),
      ];
      if (asked.isEmpty) return WhatsOnChannels(byKey);

      final String answer;
      try {
        answer = await client.complete(
          system: whatsOnChannelSystemPrompt,
          user: whatsOnChannelUserMessage([
            for (final (key, c) in asked) (key, [for (final m in c) nameOf(m)]),
          ]),
          maxTokens: aiPickMaxTokens,
        );
      } on AiException {
        return WhatsOnChannels(byKey);
      }
      final picks = parseChannelPicks(answer, [
        for (final (_, c) in asked) c.length,
      ]);
      if (picks == null) return WhatsOnChannels(byKey);

      for (final (i, (key, candidates)) in asked.indexed) {
        final chosen = [for (final p in picks[i]) candidates[p]];
        // A model that says "none" leaves the name rules' answer in place.
        if (chosen.isNotEmpty) byKey[key] = chosen;
      }
      return WhatsOnChannels(
        byKey,
        usedAi: true,
        answeredBy: client is FallbackTextClient ? client.lastAnswered : null,
      );
    });
