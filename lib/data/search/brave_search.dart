import 'package:dio/dio.dart';

import '../../i18n/strings.g.dart';

/// One web result: what Brave returns that the lookup uses.
class WebResult {
  const WebResult({
    required this.title,
    required this.url,
    required this.snippet,
    this.age,
    this.site,
  });

  final String title;
  final String url;

  /// The site to name on screen, when [url] does not say it: Google's
  /// grounding links go through a Google redirect, and its own name for the
  /// site is the chunk's title (gemini_grounded.dart). Null means use the
  /// host of [url].
  final String? site;

  /// What the screen calls the page's site.
  String get siteName => site ?? Uri.tryParse(url)?.host ?? url;

  /// Brave's description of the page, with its `<strong>` marks removed.
  final String snippet;

  /// How old Brave says the page is ("2 days ago"), when it says.
  final String? age;
}

class WebSearchException implements Exception {
  const WebSearchException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Web search for What's on (#50): the person's own Brave Search API key.
///
/// The interface is one method so another search can stand in later; §21.3
/// noted that Anthropic, OpenAI and Gemini have search built in, and a
/// provider that has it would not need this at all. Brave is first because
/// it works with any AI provider, the local Ollama path included, which has
/// no search of its own.
///
/// **What Brave's terms mean here (checked 2026-11-28, from third-party
/// summaries of them; read Brave's own before a release):** no free plan,
/// $5 per 1,000 requests with $5 of monthly credit, a card on file, results
/// not to be stored beyond transient use, and attribution to keep the
/// credit. So nothing from a search is written to disk: the lookup holds it
/// in memory while the screen is open, and the screen says "Search by
/// Brave". One lookup is one request.
abstract class WebSearchClient {
  Future<List<WebResult>> search(String query, {int count = 8});
}

class BraveSearchClient implements WebSearchClient {
  BraveSearchClient(this.apiKey, {Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: 'https://api.search.brave.com/res/v1',
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 20),
            ),
          );

  final String apiKey;
  final Dio _dio;

  /// Only [query] is sent, with the count. No locale, no location, nothing
  /// about the person or their sources (#50).
  @override
  Future<List<WebResult>> search(String query, {int count = 8}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/web/search',
        queryParameters: {'q': query, 'count': count},
        options: Options(
          headers: {
            'Accept': 'application/json',
            'X-Subscription-Token': apiKey,
          },
        ),
      );
      return parseBraveResults(response.data);
    } on DioException catch (e) {
      throw WebSearchException(switch (e.response?.statusCode) {
        401 || 403 => tr.whatsOn.errors.badKey,
        402 => tr.whatsOn.errors.noCredit,
        422 => tr.whatsOn.errors.badKey,
        429 => tr.whatsOn.errors.rateLimited,
        final s? when s >= 500 => tr.whatsOn.errors.searchDown,
        _ => switch (e.type) {
          DioExceptionType.connectionTimeout ||
          DioExceptionType.receiveTimeout => tr.whatsOn.errors.timeout,
          _ => tr.whatsOn.errors.unreachable,
        },
      });
    }
  }
}

/// Brave's `web.results`, as [WebResult]s. Anything without a title and an
/// http(s) address is left out rather than guessed at.
List<WebResult> parseBraveResults(Map<String, dynamic>? data) {
  final web = data?['web'];
  final results = web is Map ? web['results'] : null;
  if (results is! List) return const [];
  return [
    for (final r in results)
      if (r is Map &&
          r['title'] is String &&
          r['url'] is String &&
          // http:// or https:// only, not anything that starts with
          // "http" (test finding 12, 2026-11-28).
          RegExp(r'^https?://').hasMatch(r['url'] as String))
        WebResult(
          title: _plain(r['title'] as String),
          url: r['url'] as String,
          snippet: _plain('${r['description'] ?? ''}'),
          age: r['age'] is String ? r['age'] as String : null,
        ),
  ];
}

/// Brave marks matches with `<strong>` and escapes a few entities.
String _plain(String s) => s
    .replaceAll(RegExp('<[^>]+>'), '')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#x27;', "'")
    .replaceAll('&#39;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .trim();
