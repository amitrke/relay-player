import 'package:dio/dio.dart';

import '../whats_on/web_result.dart';
import 'text_client.dart';
import '../../i18n/strings.g.dart';

/// Gemini answering with Google Search grounding, for What's on (#50).
///
/// **Why Gemini's own API and not the OpenAI-compatible one** the rest of
/// the app uses for Gemini (ai_provider.dart): grounding is turned on with a
/// `google_search` tool in `generateContent`, and what comes back beside the
/// answer is the point. `groundingMetadata` lists the pages Google's search
/// returned (`groundingChunks`) and which stretch of the answer each one
/// supports (`groundingSupports`). That is Google's own record of where a
/// sentence came from, which the Brave path can only approximate by asking
/// the model for a result number.
///
/// **Why it was added (2026-11-28).** The first test pass on Brave with a
/// free OpenRouter model (WHATS_ON_TEST_RESULTS.md) gave 4 empty lookups out
/// of 5 and one wrong one. A stronger model that searches for itself removes
/// the second key and the hand-off between search and model.
///
/// **Costs and limits, from third-party summaries of Google's pricing on
/// 2026-11-28 (read Google's own before relying on them):** grounded
/// requests beyond a monthly free allowance are billed per search, and the
/// Gemini Developer API caps grounding at 1,500 requests a day per project.
/// A summary also says Google asks for its "Search Suggestions" to be shown
/// with grounded answers; the screen shows the searches Gemini ran as links
/// to Google (whats_on_view.dart), and **whether that meets Google's display
/// terms is unchecked**.
class GeminiGroundedClient {
  GeminiGroundedClient({required this.apiKey, required String model, Dio? dio})
    : model = model.replaceFirst(RegExp('^models/'), ''),
      _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
              connectTimeout: const Duration(seconds: 10),
              // A grounded answer runs one or more searches first.
              receiveTimeout: const Duration(seconds: 90),
            ),
          );

  final String apiKey;
  final String model;
  final Dio _dio;

  Future<GroundedAnswer> ask({
    required String system,
    required String user,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/models/$model:generateContent',
        data: {
          'systemInstruction': {
            'parts': [
              {'text': system},
            ],
          },
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': user},
              ],
            },
          ],
          'tools': [
            {'google_search': <String, Object?>{}},
          ],
          'generationConfig': {'temperature': 0.2, 'maxOutputTokens': 4096},
        },
        options: Options(headers: {'x-goog-api-key': apiKey}),
      );
      final answer = parseGroundedAnswer(response.data);
      if (answer.text.trim().isEmpty) throw AiException(tr.ai.errors.empty);
      return answer;
    } on DioException catch (e) {
      throw AiException(OpenAiCompatibleClient.explain(e));
    }
  }
}

/// One stretch of the answer and the pages that support it.
class GroundingSupport {
  const GroundingSupport(this.text, this.chunks);

  final String text;

  /// Indexes into [GroundedAnswer.chunks].
  final List<int> chunks;
}

/// Gemini's answer with its grounding.
class GroundedAnswer {
  const GroundedAnswer({
    required this.text,
    this.chunks = const [],
    this.supports = const [],
    this.queries = const [],
  });

  final String text;

  /// The pages Google's search returned, as [WebResult]s whose [url] is
  /// Google's redirect to the page and whose site is Google's name for it.
  final List<WebResult> chunks;
  final List<GroundingSupport> supports;

  /// The searches Gemini ran, shown so the person can repeat them.
  final List<String> queries;
}

/// `generateContent`'s reply as a [GroundedAnswer]. Anything missing is left
/// empty rather than guessed: an answer with no grounding gets no sources,
/// and then every item fails the source check.
GroundedAnswer parseGroundedAnswer(Map<String, dynamic>? data) {
  final candidates = data?['candidates'];
  final first = candidates is List && candidates.isNotEmpty
      ? candidates.first
      : null;
  if (first is! Map) return const GroundedAnswer(text: '');
  final parts = first['content'] is Map ? first['content']['parts'] : null;
  final text = parts is List
      ? [
          for (final p in parts)
            if (p is Map && p['text'] is String && p['thought'] != true)
              p['text'] as String,
        ].join()
      : '';
  final meta = first['groundingMetadata'];
  if (meta is! Map) return GroundedAnswer(text: text);

  final chunks = <WebResult>[];
  final rawChunks = meta['groundingChunks'];
  if (rawChunks is List) {
    for (final c in rawChunks) {
      final web = c is Map ? c['web'] : null;
      final uri = web is Map ? web['uri'] : null;
      final title = web is Map ? web['title'] : null;
      // A placeholder keeps the indexes in step with the supports.
      chunks.add(
        WebResult(
          title: title is String ? title : '',
          url: uri is String && RegExp(r'^https?://').hasMatch(uri) ? uri : '',
          snippet: '',
          site: title is String && title.isNotEmpty ? title : null,
        ),
      );
    }
  }
  final supports = <GroundingSupport>[];
  final rawSupports = meta['groundingSupports'];
  if (rawSupports is List) {
    for (final s in rawSupports) {
      if (s is! Map) continue;
      final segment = s['segment'];
      final segText = segment is Map ? segment['text'] : null;
      final indices = s['groundingChunkIndices'];
      if (segText is! String || indices is! List) continue;
      supports.add(
        GroundingSupport(segText, [
          for (final i in indices)
            if (i is int && i >= 0 && i < chunks.length) i,
        ]),
      );
    }
  }
  final queries = meta['webSearchQueries'];
  return GroundedAnswer(
    text: text,
    chunks: chunks,
    supports: supports,
    queries: queries is List
        ? [
            for (final q in queries)
              if (q is String && q.trim().isNotEmpty) q.trim(),
          ]
        : const [],
  );
}

/// The page an item of a grounded answer came from, or null.
///
/// First Google's own word: a supported stretch of the answer that holds the
/// item's start time or its event name, and the first page it cites. Failing
/// that, the site the model named in `source`, if it is one Google's search
/// actually returned. Only a page with a working address counts.
WebResult? groundedSourceOf(Map<Object?, Object?> item, GroundedAnswer a) {
  WebResult? usable(int i) => a.chunks[i].url.isEmpty ? null : a.chunks[i];
  final start = '${item['start'] ?? ''}'.trim();
  final event = '${item['event'] ?? ''}'.trim();
  for (final s in a.supports) {
    final hit =
        (start.isNotEmpty && s.text.contains(start)) ||
        (event.length >= 4 && s.text.contains(event));
    if (!hit) continue;
    for (final i in s.chunks) {
      if (usable(i) case final r?) return r;
    }
  }
  final host = Uri.tryParse('${item['source'] ?? ''}'.trim())?.host
      .toLowerCase()
      .replaceFirst(RegExp(r'^www\.'), '');
  if (host == null || host.isEmpty) return null;
  for (final (i, c) in a.chunks.indexed) {
    final site = (c.site ?? '').toLowerCase().replaceFirst(
      RegExp(r'^www\.'),
      '',
    );
    if (site.isEmpty) continue;
    if (host == site || host.endsWith('.$site')) {
      if (usable(i) case final r?) return r;
    }
  }
  return null;
}
