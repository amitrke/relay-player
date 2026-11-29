import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/data/ai/ai_provider.dart';
import 'package:relay_player/data/ai/text_client.dart';
import 'package:relay_player/data/search/brave_search.dart';
import 'package:relay_player/data/whats_on/channel_match.dart';
import 'package:relay_player/data/whats_on/whats_on.dart';
import 'package:relay_player/features/ai/ai_controller.dart';
import 'package:relay_player/features/whats_on/whats_on_controller.dart';
import 'package:relay_player/features/whats_on/whats_on_view.dart';
import 'package:relay_player/i18n/strings.g.dart';

/// What's on (#50): the checks that stand between a model's reading of a web
/// page and a time on screen, the on-device channel matching, and what is
/// sent where. Channel names are made up (CLAUDE.md §1).
void main() {
  final now = DateTime.utc(2026, 11, 29, 12); // 07:00 in UTC-5
  final results = [
    for (var i = 1; i <= 3; i++)
      WebResult(
        title: 'Schedule page $i',
        url: 'https://site$i.example/schedule',
        snippet: 'Game at 7 PM ET on Network $i',
      ),
  ];

  String answer(List<Map<String, Object?>> items) => jsonEncode(items);
  Map<String, Object?> item({
    String event = 'Team A at Team B',
    String start = '2026-11-29T19:00:00-05:00',
    String network = 'Sportsnet',
    Object? source = 1,
    bool national = false,
  }) => {
    'event': event,
    'start': start,
    'network': network,
    'source': source,
    'national': national,
  };

  group('parseWhatsOn', () {
    test('a valid answer becomes an event in UTC with its source', () {
      final e = parseWhatsOn(answer([item()]), results, now).single;
      expect(e.start, DateTime.utc(2026, 11, 30, 0));
      expect(e.network, 'Sportsnet');
      expect(e.source.url, 'https://site1.example/schedule');
      expect(e.nationalTime, isFalse);
    });

    test('a time without an offset is dropped, not read as local', () {
      expect(
        parseWhatsOn(
          answer([item(start: '2026-11-29T19:00:00')]),
          results,
          now,
        ),
        isEmpty,
      );
      // The control: the same time with Z is kept.
      expect(
        parseWhatsOn(
          answer([item(start: '2026-11-29T19:00:00Z')]),
          results,
          now,
        ),
        hasLength(1),
      );
    });

    test('a source that is not one of the results is dropped', () {
      for (final bad in [0, 4, -1, 'x', null]) {
        expect(
          parseWhatsOn(answer([item(source: bad)]), results, now),
          isEmpty,
          reason: 'source $bad',
        );
      }
      expect(
        parseWhatsOn(answer([item(source: '3')]), results, now),
        hasLength(1),
      );
    });

    test(
      'long past and far future are dropped; one that just started stays',
      () {
        expect(
          parseWhatsOn(
            answer([item(start: '2026-11-28T19:00:00-05:00')]),
            results,
            now,
          ),
          isEmpty,
        );
        expect(
          parseWhatsOn(
            answer([item(start: '2027-02-01T19:00:00-05:00')]),
            results,
            now,
          ),
          isEmpty,
        );
        expect(
          parseWhatsOn(
            answer([item(start: '2026-11-29T11:00:00Z')]),
            results,
            now,
          ),
          hasLength(1),
          reason: 'started an hour ago, still on',
        );
        // Finding 1: 3 h 39 min after the start is now too long ago...
        expect(
          parseWhatsOn(
            answer([item(start: '2026-11-29T08:21:00Z')]),
            results,
            now,
          ),
          isEmpty,
        );
        // ...and a model that saw a final score says so.
        expect(
          parseWhatsOn(
            answer([
              {...item(start: '2026-11-29T11:00:00Z'), 'finished': true},
            ]),
            results,
            now,
          ),
          isEmpty,
        );
      },
    );

    test('impossible times are dropped (finding 4)', () {
      for (final bad in [
        '2026-11-29T19:00:00+25:00',
        '2026-11-29T19:00:00+14:30',
        '2026-11-29T19:00:00-13:00',
        '2026-11-29T24:00:00-05:00',
        '2026-11-29T19:60:00-05:00',
        '2026-02-30T19:00:00-05:00',
        '2026-11-29T19:00:00+05:20',
      ]) {
        expect(parseStrictTime(bad), isNull, reason: bad);
      }
      // The controls: real offsets, including half and three-quarter hours.
      expect(
        parseStrictTime('2026-11-29T19:00:00+05:30'),
        DateTime.utc(2026, 11, 29, 13, 30),
      );
      expect(
        parseStrictTime('2026-11-29T19:00:00+05:45'),
        DateTime.utc(2026, 11, 29, 13, 15),
      );
      expect(
        parseStrictTime('2026-11-29T19:00:00+14:00'),
        DateTime.utc(2026, 11, 29, 5),
      );
    });

    test('across a daylight-saving change, the offset given is the one used '
        '(finding 10)', () {
      // US clocks went back at 02:00 on 2026-11-01, so 01:30 happened twice:
      // once at -04:00 and an hour later at -05:00. The two must not be
      // read as the same instant.
      final before = parseStrictTime('2026-11-01T01:30:00-04:00')!;
      final after = parseStrictTime('2026-11-01T01:30:00-05:00')!;
      expect(before, DateTime.utc(2026, 11, 1, 5, 30));
      expect(after.difference(before), const Duration(hours: 1));
      // And a summer evening game is four hours off UTC, a winter one five.
      expect(
        parseStrictTime('2026-10-01T19:00:00-04:00'),
        DateTime.utc(2026, 10, 1, 23),
      );
      expect(
        parseStrictTime('2026-12-01T19:00:00-05:00'),
        DateTime.utc(2026, 12, 2, 0),
      );
    });

    test('an empty result says which checks emptied it (finding 3)', () {
      final check = checkWhatsOnNumbered(
        answer([
          item(start: '2026-11-29T19:00:00'),
          item(source: 9),
          item(start: '2026-11-29T05:00:00Z'),
        ]),
        results,
        now,
      );
      expect(check.events, isEmpty);
      expect(check.listed, 3);
      expect(check.dropped, {
        WhatsOnDrop.noZone: 1,
        WhatsOnDrop.noSource: 1,
        WhatsOnDrop.over: 1,
      });
      final why = emptyReason(check)!;
      expect(why, contains(tr.whatsOn.why.noZone(n: 1)));
      expect(why, contains(tr.whatsOn.why.noSource(n: 1)));
      expect(
        emptyReason(checkWhatsOnNumbered('nonsense', results, now)),
        tr.whatsOn.why.unreadable,
      );
      expect(
        emptyReason(checkWhatsOnNumbered('[]', results, now)),
        tr.whatsOn.why.noneListed,
      );
      expect(emptyReason(null), isNull);
    });

    test('the time sent to the model carries no zone name (finding 9)', () {
      final message = whatsOnUserMessage('x', results, now);
      final line = message.split('\n').first;
      expect(
        line,
        matches(RegExp(r'^Now: \d{4}-\d{2}-\d{2}T\d{2}:\d{2}[+-]\d{2}:\d{2}$')),
      );
    });

    test('no network or no event name is dropped', () {
      expect(parseWhatsOn(answer([item(network: ' ')]), results, now), isEmpty);
      expect(parseWhatsOn(answer([item(event: '')]), results, now), isEmpty);
    });

    test('takes an array wrapped in a code fence; nonsense gives nothing', () {
      final fenced = 'Here you go:\n```json\n${answer([item()])}\n```';
      expect(parseWhatsOn(fenced, results, now), hasLength(1));
      expect(parseWhatsOn('no idea', results, now), isEmpty);
      expect(parseWhatsOn('[{"event": ', results, now), isEmpty);
      expect(parseWhatsOn('[]', results, now), isEmpty);
    });

    test('the same airing from two pages is one result, soonest first', () {
      final events = parseWhatsOn(
        answer([
          item(start: '2026-12-01T19:00:00-05:00', event: 'Later'),
          item(source: 1),
          item(source: 2),
        ]),
        results,
        now,
      );
      expect([for (final e in events) e.title], ['Team A at Team B', 'Later']);
    });

    test('national is carried through', () {
      expect(
        parseWhatsOn(
          answer([item(national: true)]),
          results,
          now,
        ).single.nationalTime,
        isTrue,
      );
    });
  });

  test('hasExplicitOffset', () {
    expect(hasExplicitOffset('2026-11-29T19:00:00-05:00'), isTrue);
    expect(hasExplicitOffset('2026-11-29T19:00+0530'), isTrue);
    expect(hasExplicitOffset('2026-11-29T19:00:00Z'), isTrue);
    expect(hasExplicitOffset('2026-11-29T19:00:00'), isFalse);
    expect(hasExplicitOffset('2026-11-29'), isFalse);
    expect(hasExplicitOffset('7 PM ET'), isFalse);
  });

  test('relativeStart', () {
    expect(
      relativeStart(now.add(const Duration(minutes: 25)), now),
      tr.whatsOn.inMinutes(n: 25),
    );
    expect(
      relativeStart(now.add(const Duration(hours: 3)), now),
      tr.whatsOn.inHours(n: 3),
    );
    expect(
      relativeStart(now.add(const Duration(days: 3)), now),
      tr.whatsOn.inDays(n: 3),
    );
    expect(
      relativeStart(now.subtract(const Duration(minutes: 40)), now),
      tr.whatsOn.startedAgo(n: 40),
    );
    expect(
      relativeStart(now.subtract(const Duration(minutes: 120)), now),
      tr.whatsOn.mayBeOver(n: 120),
    );
  });

  test('Brave results: marks stripped, non-web addresses left out', () {
    final parsed = parseBraveResults({
      'web': {
        'results': [
          {
            'title': '<strong>NHL</strong> schedule',
            'url': 'https://a.example',
            'description': 'Tonight &amp; tomorrow',
            'age': '2 days ago',
          },
          {'title': 'No address'},
          {'title': 'Odd', 'url': 'javascript:alert(1)'},
          {'title': 'Not web', 'url': 'httpx://a.example'},
        ],
      },
    });
    expect(parsed, hasLength(1));
    expect(parsed.single.title, 'NHL schedule');
    expect(parsed.single.snippet, 'Tonight & tomorrow');
    expect(parseBraveResults(null), isEmpty);
    expect(parseBraveResults({'web': 'nope'}), isEmpty);
  });

  group('matchChannels', () {
    const channels = [
      'CA: Sportsnet One HD',
      'CA: Sportsnet ONE FHD',
      'Sportsnet One East',
      'CA | Sportsnet 360',
      'US - NBC (East)',
      'NBC Sports Bay',
      'NBCSN',
      'UK: Cooking Channel',
      'ESPN 2',
      'ESPN+ Events',
    ];
    List<String> match(String network) =>
        matchChannels(network, channels, (c) => c);

    test('prefixes, quality tags and case are ignored; exact matches only when '
        'there are any', () {
      expect(match('Sportsnet One'), [
        'CA: Sportsnet One HD',
        'CA: Sportsnet ONE FHD',
      ]);
    });

    test('partial matches are offered when nothing matches exactly', () {
      expect(match('Sportsnet'), [
        'CA: Sportsnet One HD',
        'CA: Sportsnet ONE FHD',
        'Sportsnet One East',
        'CA | Sportsnet 360',
      ]);
    });

    test('the first test pass\'s misses now match (findings 5 to 8)', () {
      List<String> m(String network, List<String> names) =>
          matchChannels(network, names, (c) => c);
      // Hyphens are part of the name, not a country prefix.
      expect(m('TSN', ['TSN-3']), ['TSN-3']);
      expect(m('beIN Sports', ['BEIN-SPORTS-1']), ['BEIN-SPORTS-1']);
      // Spacing does not matter.
      expect(m('ESPN 2', ['ESPN2', 'ESPN-2']), ['ESPN2', 'ESPN-2']);
      expect(m('ESPN2', ['ESPN 2 HD']), ['ESPN 2 HD']);
      expect(m('Sportsnet 360', ['Sportsnet360']), ['Sportsnet360']);
      // Accents are folded.
      expect(m('Télé-Québec', ['Tele-Quebec', 'TELE QUEBEC HD']), [
        'Tele-Quebec',
        'TELE QUEBEC HD',
      ]);
      // Exact beats partial: ABC no longer offers other networks.
      expect(m('ABC', ['ABC', 'ABC News 24', 'ABC Family']), ['ABC']);
      // A real country prefix still goes.
      expect(m('RDS', ['CA: RDS', 'FR | RDS', 'UK - RDS']), hasLength(3));
    });

    test('a different network that shares a word does not match (control)', () {
      expect(match('Sportsnet One'), isNot(contains('CA | Sportsnet 360')));
      expect(match('NBC'), isNot(contains('NBCSN')));
      expect(match('Food Network'), isEmpty);
    });

    test('NBC matches NBC, and not NBC Sports beside it', () {
      expect(match('NBC'), ['US - NBC (East)']);
    });

    test('a list of networks is split and each tried', () {
      expect(match('ESPN 2 / NBC'), ['US - NBC (East)', 'ESPN 2']);
    });

    test('nothing to match on gives nothing', () {
      expect(match(''), isEmpty);
      expect(match('HD'), isEmpty);
    });
  });

  test('offered only with both a Brave key and an AI provider', () async {
    Future<bool> available(List overrides) async {
      final c = ProviderContainer(overrides: [...overrides]);
      addTearDown(c.dispose);
      await c.read(aiSetupProvider.future);
      await c.read(braveKeyProvider.future);
      return c.read(whatsOnAvailableProvider);
    }

    expect(
      await available([
        braveKeyProvider.overrideWith(_Key.new),
        aiSetupProvider.overrideWith(() => _Setup(_local)),
      ]),
      isTrue,
    );
    expect(
      await available([
        braveKeyProvider.overrideWith(_NoKey.new),
        aiSetupProvider.overrideWith(() => _Setup(_local)),
      ]),
      isFalse,
    );
    expect(
      await available([
        braveKeyProvider.overrideWith(_Key.new),
        aiSetupProvider.overrideWith(_NoSetup.new),
      ]),
      isFalse,
    );
  });

  group('the lookup', () {
    late _Search search;
    late _Ai ai;

    ProviderContainer container({
      AiProviderConfig config = _local,
      Map<String, String> consent = const {},
    }) {
      search = _Search(results);
      ai = _Ai(answer([item()]));
      final c = ProviderContainer(
        overrides: [
          aiSetupProvider.overrideWith(() => _Setup(config)),
          aiClientProvider.overrideWithValue(ai),
          aiConsentProvider.overrideWith(() => _Consent(consent)),
          braveKeyProvider.overrideWith(_Key.new),
          webSearchClientFactoryProvider.overrideWithValue((_) => search),
          whatsOnClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    Future<void> ready(ProviderContainer c) async {
      await c.read(aiSetupProvider.future);
      await c.read(braveKeyProvider.future);
    }

    test('a local AI provider does not excuse the consent: Brave is a third '
        'party', () async {
      final c = container();
      await ready(c);
      expect(
        c.read(aiConsentProvider.notifier).allows(AiFeature.whatsOn, _local),
        isFalse,
      );
      // The control: the same local provider needs none for library search.
      expect(
        c
            .read(aiConsentProvider.notifier)
            .allows(AiFeature.naturalSearch, _local),
        isTrue,
      );
      await expectLater(
        c.read(whatsOnProvider('Canada NHL').future),
        throwsA(isA<WebSearchException>()),
      );
      expect(search.queries, isEmpty, reason: 'nothing sent without consent');
      expect(ai.calls, 0);
    });

    test('with consent: only the query goes to the search, and the answer '
        'is checked', () async {
      final c = container(
        consent: {
          AiConsentController.keyFor(AiFeature.whatsOn, _local): now
              .toIso8601String(),
        },
      );
      await ready(c);
      final r = await c.read(whatsOnProvider('Canada NHL').future);
      expect(search.queries, ['Canada NHL']);
      expect(r.events.single.source.url, 'https://site1.example/schedule');
      expect(ai.lastUser, contains('Looking for: Canada NHL'));
      expect(ai.lastUser, contains('https://site2.example/schedule'));
    });
  });
}

class _NoKey extends BraveKeyController {
  @override
  Future<String?> build() async => null;
}

class _NoSetup extends AiSetupController {
  @override
  Future<AiSetup?> build() async => null;
}

const _local = AiProviderConfig(
  preset: AiPreset.ollama,
  baseUrl: 'http://localhost:11434/v1',
  model: 'm',
);

class _Setup extends AiSetupController {
  _Setup(this._config);
  final AiProviderConfig _config;
  @override
  Future<AiSetup?> build() async => AiSetup(_config, null);
}

class _Consent extends AiConsentController {
  _Consent(this._granted);
  final Map<String, String> _granted;
  @override
  Map<String, String> build() => _granted;
}

class _Key extends BraveKeyController {
  @override
  Future<String?> build() async => 'test-key';
}

class _Search implements WebSearchClient {
  _Search(this.results);
  final List<WebResult> results;
  final queries = <String>[];
  @override
  Future<List<WebResult>> search(String query, {int count = 8}) async {
    queries.add(query);
    return results;
  }
}

class _Ai implements TextGenerationClient {
  _Ai(this.reply);
  final String reply;
  int calls = 0;
  String? lastUser;
  @override
  Future<String> complete({
    required String system,
    required String user,
    int maxTokens = 600,
  }) async {
    calls++;
    lastUser = user;
    return reply;
  }
}
