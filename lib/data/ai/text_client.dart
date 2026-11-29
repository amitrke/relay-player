import 'package:dio/dio.dart';
import '../../i18n/strings.g.dart';

class AiException implements Exception {
  const AiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The reply limit for a request that only needs a short list of numbers.
///
/// Not 120, though the answer is a few dozen characters: a reasoning model spends
/// this limit on its thinking first, and with 120 it ran out before writing the
/// answer, so the provider sent back an empty reply. Seen 2026-10-09 against an
/// OpenRouter free model, intermittently, which is how a router that picks a
/// different model per request behaves. Providers bill for tokens generated, not
/// for the limit, so a generous cap costs nothing when the model is brief.
const aiPickMaxTokens = 1500;

/// Text in, text out (section 9.1's `TextGenerationClient`).
abstract class TextGenerationClient {
  Future<String> complete({
    required String system,
    required String user,
    int maxTokens = 600,
  });
}

/// The OpenAI Chat Completions wire format, which OpenRouter, OpenAI, Ollama
/// and most self-hosted servers all speak.
class OpenAiCompatibleClient implements TextGenerationClient {
  OpenAiCompatibleClient({
    required String baseUrl,
    required this.model,
    this.apiKey,
    this.extraBody = const {},
    Dio? dio,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl,
               connectTimeout: const Duration(seconds: 10),
               // Free and local models can be slow; a long answer from a small
               // box on the LAN is normal, not a failure.
               // 150 s: free hosted models answered a long prompt in 50 to
              // 100 s in the 2026-11-29 eval, and one read timed out at 180.
              receiveTimeout: const Duration(seconds: 150),
             ),
           );

  final String model;
  final String? apiKey;

  /// Extra top-level request fields, for a provider that has them. Never sent
  /// to a provider that does not: OpenAI's own API answers an unknown field with
  /// a 400.
  final Map<String, Object?> extraBody;
  final Dio _dio;

  @override
  Future<String> complete({
    required String system,
    required String user,
    int maxTokens = 600,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/chat/completions',
        data: {
          'model': model,
          'messages': [
            {'role': 'system', 'content': system},
            {'role': 'user', 'content': user},
          ],
          // Low: this picks from a list and a repeatable answer is the point.
          'temperature': 0.2,
          'max_tokens': maxTokens,
          ...extraBody,
        },
        options: Options(
          headers: {
            if (apiKey != null && apiKey!.isNotEmpty)
              'Authorization': 'Bearer $apiKey',
            // Names the app to OpenRouter, which asks for it. No user data.
            'X-Title': 'Subnext Player',
          },
        ),
      );
      final choices = response.data?['choices'];
      final content = choices is List && choices.isNotEmpty
          ? (choices.first as Map?)?['message']?['content']
          : null;
      if (content is! String || content.trim().isEmpty) {
        // `finish_reason: length` with null content is a reasoning model that
        // spent its whole reply budget thinking and never wrote an answer. Seen
        // 2026-10-09 from an OpenRouter free model, intermittently, because the
        // `openrouter/free` router picks a different model per request.
        final first = choices is List && choices.isNotEmpty
            ? choices.first
            : null;
        if (first is Map && first['finish_reason'] == 'length') {
          throw AiException(tr.ai.errors.ranOutThinking);
        }

        throw AiException(tr.ai.errors.empty);
      }
      return content;
    } on DioException catch (e) {
      throw AiException(explain(e));
    }
  }

  /// A failed request in words fit to show. Shared with the Gemini client
  /// (gemini_grounded.dart), whose errors come in the same shape.
  static String explain(DioException e) {
    final status = e.response?.statusCode;
    final detail = _detail(e.response?.data);
    final suffix = detail == null ? '' : ' ($detail)';
    return switch (status) {
      401 || 403 => tr.ai.errors.rejectedKey(suffix: suffix),
      402 => tr.ai.errors.noCredit(suffix: suffix),
      404 => tr.ai.errors.unknownModel(suffix: suffix),
      429 => tr.ai.errors.rateLimited(suffix: suffix),
      final s? when s >= 500 =>
        tr.ai.errors.serverError(status: s, suffix: suffix),
      _ => switch (e.type) {
        DioExceptionType.connectionTimeout || DioExceptionType.receiveTimeout =>
          tr.ai.errors.timeout,
        DioExceptionType.connectionError => tr.ai.errors.unreachable,
        _ =>
          status == null
              ? tr.ai.errors.failed(suffix: suffix)
              : tr.ai.errors.failedStatus(status: status, suffix: suffix),
      },
    };
  }

  /// The provider's own one-line reason, when it gave one. Short, because it is
  /// shown on screen.
  static String? _detail(Object? data) {
    if (data is! Map) return null;
    final error = data['error'];
    final message = error is Map ? error['message'] : error;
    if (message is! String || message.isEmpty) return null;
    return message.length > 120 ? '${message.substring(0, 120)}...' : message;
  }
}
