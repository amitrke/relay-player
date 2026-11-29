import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/data/ai/ai_provider.dart';
import 'package:relay_player/data/ai/text_client.dart';
import 'package:relay_player/data/guide/xmltv_guide.dart';
import 'package:relay_player/data/whats_on/web_result.dart';
import 'package:relay_player/data/xtream/xtream_account_store.dart';
import 'package:relay_player/data/xtream/xtream_client.dart';
import 'package:relay_player/features/advanced_sources/xtream_controller.dart';
import 'package:relay_player/features/whats_on/guide_store.dart';
import 'package:relay_player/data/whats_on/channel_match.dart';
import 'package:relay_player/data/whats_on/whats_on.dart';
import 'package:relay_player/features/ai/ai_controller.dart';
import 'package:relay_player/features/whats_on/whats_on_controller.dart';
import 'package:relay_player/features/whats_on/whats_on_view.dart';
import 'package:relay_player/i18n/strings.g.dart';

/// What's on (#50): the checks that stand between a grounded model's reading
/// of a page and a time on screen, the guide path (times read by code, never
/// by a model), the channel matching with and without a model, and what is
/// sent where. Channel names are made up (CLAUDE.md §1).
///
/// The checks are exercised through a numbered-source mapping defined here:
/// the Brave path that used it in the app is gone (2026-11-29), but the rules
/// in [checkWhatsOn] are the same ones the grounded path runs.
WhatsOnCheck checkWhatsOnNumbered(
  String answer,
  List<WebResult> results,
  DateTime now,
) => checkWhatsOn(answer, now, (item) {
  final n = switch (item['source']) {
    final int n => n,
    final num n => n.toInt(),
    final String s => int.tryParse(s),
    _ => null,
  };
  return n == null || n < 1 || n > results.length ? null : results[n - 1];
});

List<WhatsOnEvent> parseWhatsOn(
  String answer,
  List<WebResult> results,
  DateTime now,
) => checkWhatsOnNumbered(answer, results, now).events;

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
      final message = whatsOnGroundedUserMessage('x', now);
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

  group('shortlist and picks', () {
    test(
      'a guide name finds a differently written channel (the eval case)',
      () {
        const list = [
          'WHIZ-DT',
          'WHIZ-TV Zanesville',
          'KNBN-DT',
          'NBC Universo',
          'Sports One FHD',
        ];
        final s = shortlistChannels(
          'US - NBC WHIZ Zanesville OH',
          list,
          (c) => c,
        );
        expect(s.first, anyOf('WHIZ-TV Zanesville', 'WHIZ-DT'));
        expect(s, contains('WHIZ-DT'));
        // A channel that shares nothing is not offered (control).
        expect(s, isNot(contains('Sports One FHD')));
      },
    );

    test('at most the limit, and nothing for a name with no words', () {
      final many = [for (var i = 0; i < 40; i++) 'NFL $i'];
      expect(shortlistChannels('NFL Network', many, (c) => c), hasLength(15));
      expect(shortlistChannels('HD', many, (c) => c), isEmpty);
    });

    test('picks are indexes into what was offered, and only those', () {
      final picks = parseChannelPicks('{"1": [2], "2": [], "3": [9, 0, 1]}', [
        3,
        3,
        3,
      ]);
      expect(picks, [
        [1],
        <int>[],
        [0],
      ]);
    });

    test('a family is cut down, and nonsense is told from "none"', () {
      final family = parseChannelPicks('{"1": [1,2,3,4,5,6]}', [10])!.single;
      expect(family, hasLength(whatsOnMaxPicks));
      expect(parseChannelPicks('no idea', [3]), isNull);
      expect(parseChannelPicks('{"1": []}', [3]), [<int>[]]);
      expect(parseChannelPicks('Sure!\n```json\n{"1": [1]}\n```', [3]), [
        [0],
      ]);
    });

    test('the channel message holds names only', () {
      final m = whatsOnChannelUserMessage([
        ('US - NBC WHIZ', ['WHIZ-DT', 'WHIZ-TV']),
      ]);
      expect(m, contains('Guide channel 1: US - NBC WHIZ'));
      expect(m, contains('1. WHIZ-DT'));
      expect(m, isNot(contains('http')));
    });

    test('the guide channel is shown without its country prefix', () {
      expect(
        displayChannelName('US - NBC WHIZ Zanesville OH'),
        'NBC WHIZ Zanesville OH',
      );
      expect(displayChannelName('PEACOCKTV - NBC NEWS NOW'), 'NBC NEWS NOW');
      expect(displayChannelName('ESPN'), 'ESPN');
    });
  });

  group('availability', () {
    Future<bool> available({
      required List<String> guides,
      required AiProviderConfig? config,
    }) async {
      final c = ProviderContainer(
        overrides: [
          guideUrlsProvider.overrideWith(() => _Guides(guides)),
          aiSetupProvider.overrideWith(
            () => config == null ? _NoSetup() : _Setup(config),
          ),
        ],
      );
      addTearDown(c.dispose);
      await c.read(guideUrlsProvider.future);
      await c.read(aiSetupProvider.future);
      return c.read(whatsOnAvailableProvider);
    }

    test('a guide is enough, with or without an AI provider', () async {
      expect(
        await available(guides: ['https://g.example/a.xml'], config: null),
        isTrue,
      );
      expect(
        await available(guides: ['https://g.example/a.xml'], config: _local),
        isTrue,
      );
    });

    test('with no guide, only Gemini offers it', () async {
      expect(await available(guides: [], config: null), isFalse);
      expect(await available(guides: [], config: _local), isFalse);
      expect(await available(guides: [], config: _gemini), isTrue);
    });
  });

  group('the lookup, from a guide', () {
    late _Ai ai;
    final airing = GuideAiring(
      title: 'Meet the Press',
      description: 'Sunday politics.',
      channelId: 'a.us',
      channelName: 'US - NBC Alpha TX',
      start: DateTime.utc(2026, 11, 29, 17),
      stop: DateTime.utc(2026, 11, 29, 18),
    );
    const account = XtreamAccount(
      id: 'acc',
      name: 'Line',
      host: 'http://panel.invalid',
      username: 'u',
      liveCategoryIds: ['1'],
    );
    const channels = [
      XtreamChannel(streamId: '1', name: 'ALPHA-DT', categoryId: '1'),
      XtreamChannel(streamId: '2', name: 'US| NBC Alpha HD', categoryId: '1'),
      XtreamChannel(streamId: '3', name: 'Other', categoryId: '1'),
      XtreamChannel(streamId: '4', name: 'NBC Alpha TX', categoryId: '1'),
    ];

    ProviderContainer container({
      TextGenerationClient? client,
      AiProviderConfig? config = _local,
      Map<String, String> consent = const {},
    }) {
      ai = client is _Ai ? client : _Ai('{"1": [1]}');
      final c = ProviderContainer(
        overrides: [
          guideUrlsProvider.overrideWith(
            () => _Guides(['https://g.example/a.xml']),
          ),
          guideFilesProvider.overrideWith((ref) async => [File('unused')]),
          guideSearchProvider.overrideWithValue((paths, words, at) async {
            lastWords = words;
            return [airing];
          }),
          aiSetupProvider.overrideWith(
            () => config == null ? _NoSetup() : _Setup(config),
          ),
          aiClientProvider.overrideWithValue(client ?? ai),
          aiConsentProvider.overrideWith(() => _Consent(consent)),
          xtreamAccountsProvider.overrideWith(() => _Accounts([account])),
          whatsOnScopeChannelsProvider(account).overrideWith((ref) async => channels),
          whatsOnClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('times come from the guide and no AI is asked to read them', () async {
      final c = container();
      final r = await lookup(c, 'Meet the Press');
      final e = r.events.single;
      expect(e.fromGuide, isTrue);
      expect(e.title, 'Meet the Press');
      expect(e.start, DateTime.utc(2026, 11, 29, 17));
      expect(e.network, 'NBC Alpha TX'); // prefix off for display
      expect(e.channelKey, 'US - NBC Alpha TX'); // full name for matching
      expect(r.engine, WhatsOnEngine.guide);
      expect(ai.calls, 0, reason: 'a lookup alone asks no model');
      expect(lastWords, ['meet', 'press']);
    });

    test(
      'a local provider needs no consent, so it picks the channels',
      () async {
        final c = container(); // local provider, no consent given
        // Local providers need no consent for other features, but What's on
        // now sends channel names, and a local provider is exempt (nothing
        // leaves the network): so with a local provider it IS asked.
        final found = await channelsFor(c, 'Meet the Press');
        expect(ai.calls, 1);
        expect(found.usedAi, isTrue);
        // The model chose one of the channels it was offered.
        final chosen = found.byKey['US - NBC Alpha TX']!;
        expect(chosen, hasLength(1));
        expect(ai.lastUser, contains(chosen.single.channel.name));
      },
    );

    test('a hosted provider without consent is not sent the names', () async {
      final c = container(config: _hosted);
      final found = await channelsFor(c, 'Meet the Press');
      expect(ai.calls, 0);
      expect(found.usedAi, isFalse);
      // The name rules still answer.
      expect(found.byKey['US - NBC Alpha TX'], isNotNull);
    });

    test(
      'with consent, the model sees guide and candidate names only',
      () async {
        final c = container(
          config: _hosted,
          consent: {
            AiConsentController.keyFor(AiFeature.whatsOn, _hosted): now
                .toIso8601String(),
          },
        );
        await channelsFor(c, 'Meet the Press');
        expect(ai.calls, 1);
        expect(ai.lastUser, contains('Guide channel 1: US - NBC Alpha TX'));
        expect(ai.lastUser, contains('ALPHA-DT'));
        expect(ai.lastUser, isNot(contains('panel.invalid')));
        expect(ai.lastUser, isNot(contains('Meet the Press')));
      },
    );

    test(
      'a model that fails leaves the name rules\' answer, not an error',
      () async {
        final c = container(client: _FailingAi());
        final found = await channelsFor(c, 'Meet the Press');
        expect(found.usedAi, isFalse);
        expect(found.byKey['US - NBC Alpha TX'], isNotNull);
      },
    );

    test('a model that says "none" does not erase a name match', () async {
      final c = container(client: _Ai('{"1": []}'));
      final found = await channelsFor(c, 'Meet the Press');
      expect(found.byKey['US - NBC Alpha TX'], isNotEmpty);
    });

    test(
      'Gemini with no guide still needs consent before anything is sent',
      () async {
        final c = ProviderContainer(
          overrides: [
            guideUrlsProvider.overrideWith(() => _Guides(const [])),
            aiSetupProvider.overrideWith(() => _Setup(_gemini)),
            aiClientProvider.overrideWithValue(_Ai('')),
            aiConsentProvider.overrideWith(() => _Consent(const {})),
            whatsOnClockProvider.overrideWithValue(() => now),
          ],
        );
        addTearDown(c.dispose);
        await expectLater(
          lookup(c, 'Canada NHL'),
          throwsA(isA<WhatsOnException>()),
        );
      },
    );
  });
}

List<String>? lastWords;

/// Reads a lookup while holding it open: an auto-disposed provider with no
/// listener is dropped before its awaited guide search finishes.
Future<WhatsOnResult> lookup(ProviderContainer c, String query) {
  c.listen(whatsOnProvider(query), (_, _) {});
  return c.read(whatsOnProvider(query).future);
}

Future<WhatsOnChannels> channelsFor(ProviderContainer c, String query) {
  c.listen(whatsOnChannelsProvider(query), (_, _) {});
  return c.read(whatsOnChannelsProvider(query).future);
}

class _Guides extends GuideUrlsController {
  _Guides(this._urls);
  final List<String> _urls;
  @override
  Future<List<String>> build() async => _urls;
}

class _Accounts extends XtreamAccountsController {
  _Accounts(this._accounts);
  final List<XtreamAccount> _accounts;
  @override
  List<XtreamAccount> build() => _accounts;
}

class _FailingAi implements TextGenerationClient {
  @override
  Future<String> complete({
    required String system,
    required String user,
    int maxTokens = 600,
  }) async => throw const AiException('down');
}

const _hosted = AiProviderConfig(
  preset: AiPreset.openRouter,
  baseUrl: 'https://openrouter.ai/api/v1',
  model: 'm',
);

const _gemini = AiProviderConfig(
  preset: AiPreset.gemini,
  baseUrl: 'https://generativelanguage.googleapis.com/v1beta/openai',
  model: 'm',
);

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
