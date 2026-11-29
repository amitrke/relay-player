import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/data/ai/ai_provider.dart';
import 'package:relay_player/data/ai/gemini_grounded.dart';
import 'package:relay_player/data/ai/text_client.dart';
import 'package:relay_player/data/search/brave_search.dart';
import 'package:relay_player/data/whats_on/whats_on.dart';
import 'package:relay_player/features/ai/ai_controller.dart';
import 'package:relay_player/features/whats_on/whats_on_controller.dart';

/// What's on through Gemini with Google Search grounding (#50,
/// gemini_grounded.dart): reading the grounding Google returns, tying each
/// item to a page Google's search actually found, and using no Brave key.
void main() {
  final now = DateTime.utc(2026, 11, 29, 12);

  Map<String, dynamic> reply({
    required String text,
    List<Map<String, Object?>> chunks = const [],
    List<Map<String, Object?>> supports = const [],
    List<String> queries = const [],
  }) => {
    'candidates': [
      {
        'content': {
          'parts': [
            {'text': 'thinking...', 'thought': true},
            {'text': text},
          ],
        },
        'groundingMetadata': {
          'webSearchQueries': queries,
          'groundingChunks': chunks,
          'groundingSupports': supports,
        },
      },
    ],
  };

  Map<String, Object?> chunk(String site) => {
    'web': {
      'uri': 'https://vertexaisearch.cloud.google.com/grounding/$site',
      'title': site,
    },
  };

  const start = '2026-11-30T19:30:00-05:00';
  final item = {
    'event': 'Flyers at Maple Leafs',
    'start': start,
    'network': 'Sportsnet',
    'national': true,
    'finished': false,
    'source': 'https://www.nhl.com/schedule',
  };
  final itemJson = jsonEncode([item]);

  group('parseGroundedAnswer', () {
    test('reads the text without thoughts, the pages, the supports and the '
        'searches', () {
      final a = parseGroundedAnswer(
        reply(
          text: itemJson,
          chunks: [chunk('nhl.com'), chunk('example-fan.site')],
          supports: [
            {
              'segment': {'text': '"start":"$start"'},
              'groundingChunkIndices': [0, 7],
            },
          ],
          queries: ['Maple Leafs next game'],
        ),
      );
      expect(a.text, itemJson);
      expect(a.chunks.map((c) => c.siteName), ['nhl.com', 'example-fan.site']);
      expect(a.supports.single.chunks, [0], reason: 'index 7 does not exist');
      expect(a.queries, ['Maple Leafs next game']);
    });

    test('no grounding gives no sources; nothing gives an empty answer', () {
      expect(
        parseGroundedAnswer({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': '[]'},
                ],
              },
            },
          ],
        }).chunks,
        isEmpty,
      );
      expect(parseGroundedAnswer(null).text, isEmpty);
      expect(parseGroundedAnswer({'candidates': []}).text, isEmpty);
    });
  });

  group('groundedSourceOf', () {
    test('a supported stretch holding the start time gives its page', () {
      final a = GroundedAnswer(
        text: itemJson,
        chunks: const [
          WebResult(title: 'a', url: 'https://g/a', snippet: '', site: 'a.com'),
          WebResult(
            title: 'nhl',
            url: 'https://g/nhl',
            snippet: '',
            site: 'nhl.com',
          ),
        ],
        supports: const [
          GroundingSupport('"start": "$start"', [1]),
        ],
      );
      expect(groundedSourceOf(item, a)?.siteName, 'nhl.com');
    });

    test('with no support, the site the model named counts only if Google '
        'returned it', () {
      const chunks = [
        WebResult(
          title: 'nhl',
          url: 'https://g/nhl',
          snippet: '',
          site: 'nhl.com',
        ),
      ];
      final a = GroundedAnswer(text: itemJson, chunks: chunks);
      expect(groundedSourceOf(item, a)?.url, 'https://g/nhl');
      // The control: a site Google did not return is not a source.
      expect(
        groundedSourceOf({...item, 'source': 'https://made-up.example/x'}, a),
        isNull,
      );
      expect(groundedSourceOf({...item, 'source': null}, a), isNull);
    });

    test('a page with no usable address is not a source', () {
      final a = GroundedAnswer(
        text: itemJson,
        chunks: const [
          WebResult(title: 'nhl', url: '', snippet: '', site: 'nhl.com'),
        ],
        supports: const [
          GroundingSupport(start, [0]),
        ],
      );
      expect(groundedSourceOf(item, a), isNull);
    });

    test('the checks apply to a grounded answer as to any other', () {
      final a = parseGroundedAnswer(
        reply(text: itemJson, chunks: [chunk('nhl.com')]),
      );
      final check = checkWhatsOn(a.text, now, (i) => groundedSourceOf(i, a));
      expect(check.events.single.source.siteName, 'nhl.com');
      expect(check.events.single.nationalTime, isTrue);
      final none = parseGroundedAnswer(reply(text: itemJson));
      expect(
        checkWhatsOn(none.text, now, (i) => groundedSourceOf(i, none)).dropped,
        {WhatsOnDrop.noSource: 1},
      );
    });
  });

  group('the lookup with Gemini', () {
    late _Search brave;
    late _Gemini gemini;

    ProviderContainer container() {
      brave = _Search();
      gemini = _Gemini(
        GroundedAnswer(
          text: itemJson,
          chunks: const [
            WebResult(
              title: 'nhl',
              url: 'https://g/nhl',
              snippet: '',
              site: 'nhl.com',
            ),
          ],
          queries: const ['Maple Leafs next game'],
        ),
      );
      final c = ProviderContainer(
        overrides: [
          aiSetupProvider.overrideWith(_GeminiSetup.new),
          aiClientProvider.overrideWithValue(_NoChat()),
          aiConsentProvider.overrideWith(
            () => _Consent({
              AiConsentController.keyFor(AiFeature.whatsOn, _gemini): now
                  .toIso8601String(),
            }),
          ),
          braveKeyProvider.overrideWith(_NoKey.new),
          webSearchClientFactoryProvider.overrideWithValue((_) => brave),
          geminiGroundedFactoryProvider.overrideWithValue((_, _) => gemini),
          whatsOnClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test(
      'is offered with no Brave key, and searches Google, not Brave',
      () async {
        final c = container();
        await c.read(aiSetupProvider.future);
        await c.read(braveKeyProvider.future);
        expect(c.read(whatsOnAvailableProvider), isTrue);

        final r = await c.read(whatsOnProvider('Maple Leafs next game').future);
        expect(r.engine, WhatsOnEngine.google);
        expect(r.events.single.title, 'Flyers at Maple Leafs');
        expect(r.queries, ['Maple Leafs next game']);
        expect(brave.queries, isEmpty);
        expect(gemini.lastUser, contains('Looking for: Maple Leafs next game'));
        // Only the time and the query: nothing about channels or sources.
        expect(gemini.lastUser!.split('\n'), hasLength(2));
      },
    );
  });
}

const _gemini = AiProviderConfig(
  preset: AiPreset.gemini,
  baseUrl: 'https://generativelanguage.googleapis.com/v1beta/openai',
  model: 'gemini-test',
);

class _GeminiSetup extends AiSetupController {
  @override
  Future<AiSetup?> build() async => AiSetup(_gemini, 'test-key');
}

class _Consent extends AiConsentController {
  _Consent(this._granted);
  final Map<String, String> _granted;
  @override
  Map<String, String> build() => _granted;
}

class _NoKey extends BraveKeyController {
  @override
  Future<String?> build() async => null;
}

class _Search implements WebSearchClient {
  final queries = <String>[];
  @override
  Future<List<WebResult>> search(String query, {int count = 8}) async {
    queries.add(query);
    return const [];
  }
}

class _NoChat implements TextGenerationClient {
  @override
  Future<String> complete({
    required String system,
    required String user,
    int maxTokens = 600,
  }) => throw StateError('the grounded path must not use the chat client');
}

class _Gemini extends GeminiGroundedClient {
  _Gemini(this.answer) : super(apiKey: 'k', model: 'm');
  final GroundedAnswer answer;
  String? lastUser;
  @override
  Future<GroundedAnswer> ask({
    required String system,
    required String user,
  }) async {
    lastUser = user;
    return answer;
  }
}
