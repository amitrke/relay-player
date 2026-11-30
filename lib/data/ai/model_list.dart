import 'package:dio/dio.dart';

import 'text_client.dart';

/// The model ids a provider offers, from its OpenAI-style `GET /models`.
///
/// So a person picks from a list instead of knowing an id (ai_provider.dart).
/// Nothing is cached or stored: a provider's catalogue changes, and the list
/// is wanted only while the setup form is open.
///
/// With [freeFirst] (OpenRouter, which prices every model in the response) the
/// free models, those costing nothing for both prompt and reply or with an id
/// ending `:free`, come first, since a free model is what most people setting
/// up here want. Everything else follows, so a paid model is still reachable.
List<String> parseModelIds(Object? json, {bool freeFirst = false}) {
  final data = json is Map ? json['data'] : json;
  if (data is! List) return const [];
  final free = <String>[];
  final rest = <String>[];
  for (final m in data) {
    if (m is! Map) continue;
    final id = m['id'];
    if (id is! String || id.isEmpty) continue;
    if (freeFirst && _isFree(m, id)) {
      free.add(id);
    } else {
      rest.add(id);
    }
  }
  free.sort();
  rest.sort();
  return [...free, ...rest];
}

bool _isFree(Map<Object?, Object?> model, String id) {
  if (id.endsWith(':free')) return true;
  final pricing = model['pricing'];
  if (pricing is! Map) return false;
  num? cost(Object? v) => v is num ? v : (v is String ? num.tryParse(v) : null);
  final prompt = cost(pricing['prompt']);
  final completion = cost(pricing['completion']);
  return prompt != null && completion != null && prompt == 0 && completion == 0;
}

/// Asks the provider at [baseUrl] for its models. Throws [AiException] with a
/// message fit to show. [apiKey] is sent as a bearer token, the one place the
/// key is used besides a request itself; nothing is stored.
Future<List<String>> fetchModelIds({
  required String baseUrl,
  String? apiKey,
  bool freeFirst = false,
  Dio? dio,
}) async {
  final client =
      dio ??
      Dio(
        BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );
  try {
    final r = await client.get<Object?>(
      '/models',
      options: Options(
        headers: {
          if (apiKey != null && apiKey.isNotEmpty)
            'Authorization': 'Bearer $apiKey',
          'X-Title': 'Subnext Player',
        },
      ),
    );
    return parseModelIds(r.data, freeFirst: freeFirst);
  } on DioException catch (e) {
    throw AiException(OpenAiCompatibleClient.explain(e));
  }
}
