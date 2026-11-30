import 'text_client.dart';

/// One model in a fallback chain, with the name shown if it is the one that
/// answered or the last one to fail.
class FallbackLink {
  const FallbackLink(this.label, this.client);

  final String label;
  final TextGenerationClient client;
}

/// Several providers tried in order (§9.1: a list of configured providers,
/// of which more than one may be active).
///
/// The first that answers wins. A provider that fails, for any [AiException]
/// (a rate limit, no credit, a timeout, an empty reply, a server error), hands
/// the same request to the next. Free tiers are the reason this exists: they
/// rate-limit and time out often enough that one provider alone leaves a
/// lookup failing on a good day for the next one (seen with free models,
/// 2026-11-29: 180 s read timeouts, empty replies, 429s).
///
/// Only an [AiException] moves on. Anything else is a bug and is let through
/// rather than hidden behind another provider's answer. If every provider
/// fails, the *first* one's error is thrown: it is the one the person set up
/// as their main, so its message ("your key was rejected") is the one they can
/// act on, with the count of providers tried appended by the caller if wanted.
///
/// Each provider is asked at most once per request, and in order, never at
/// the same time: asking all at once would send the same data to every one of
/// them and bill each, which consent (§9.3) names one provider at a time.
class FallbackTextClient implements TextGenerationClient {
  FallbackTextClient(this.links) : assert(links.isNotEmpty);

  final List<FallbackLink> links;

  /// The label of the provider that answered the last request, or null before
  /// one has, or when none did. Shown so a person can tell which one was used.
  String? lastAnswered;

  /// Labels of providers that failed on the last request, in the order tried.
  final List<String> lastFailed = [];

  @override
  Future<String> complete({
    required String system,
    required String user,
    int maxTokens = 600,
  }) async {
    lastAnswered = null;
    lastFailed.clear();
    AiException? first;
    for (final link in links) {
      try {
        final answer = await link.client.complete(
          system: system,
          user: user,
          maxTokens: maxTokens,
        );
        lastAnswered = link.label;
        return answer;
      } on AiException catch (e) {
        first ??= e;
        lastFailed.add(link.label);
      }
    }
    throw first!;
  }
}
