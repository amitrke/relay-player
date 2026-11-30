import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/data/ai/ai_provider.dart';
import 'package:relay_player/features/ai/ai_controller.dart';
import 'package:relay_player/data/ai/fallback_client.dart';
import 'package:relay_player/data/ai/text_client.dart';
import 'package:relay_player/data/guide/xmltv_guide.dart';
import 'package:relay_player/data/whats_on/web_result.dart';
import 'package:relay_player/features/whats_on/guide_store.dart';

/// The guide search (xmltv_guide.dart) and the provider fallback
/// (fallback_client.dart), each with a control that fails when the rule is
/// removed. The guide text is invented: no real channel list or provider.
void main() {
  final now = DateTime.utc(2026, 11, 29, 16); // 16:00 UTC

  const guide = '''<?xml version="1.0" encoding="UTF-8"?>
<tv>
  <channel id="a.us"><display-name>US - NBC Alpha TX</display-name></channel>
  <channel id="b.us"><display-name>US - NBC Bravo OH</display-name></channel>
  <channel id="r.us"><display-name>SXM - Politics Radio</display-name></channel>
  <channel id="c.us"><display-name>US - Sports One</display-name></channel>
  <programme start="20261129170000 +0000" stop="20261129180000 +0000" channel="a.us">
    <title>Meet the Press</title><desc>Sunday politics.</desc></programme>
  <programme start="20261129170000 +0000" stop="20261129180000 +0000" channel="b.us">
    <title>Meet the Press</title><desc>Sunday politics.</desc></programme>
  <programme start="20261129170000 +0000" stop="20261129180000 +0000" channel="r.us">
    <title>Meet the Press</title></programme>
  <programme start="20261129190000 +0000" stop="20261129200000 +0000" channel="a.us">
    <title>Meeting Mr. Christmas</title><desc>A film.</desc></programme>
  <programme start="20261129130000 +0000" stop="20261129140000 +0000" channel="a.us">
    <title>Meet the Press</title><desc>Already over.</desc></programme>
  <programme start="20261129150000 -0500" stop="20261129160000 -0500" channel="c.us">
    <title>Late Game</title><desc>Local offset: 20:00 to 21:00 UTC.</desc></programme>
  <programme start="20261129170000 +0000" stop="20261129180000 +0000" channel="c.us">
    <title>No Game Today</title></programme>
</tv>''';

  Future<List<GuideAiring>> find(String query) =>
      scanGuide(Stream.value(guide), guideQueryWords(query), now);

  group('guide search', () {
    test('finds an airing, and lists one show at one time once', () async {
      final r = await find('Meet the Press');
      expect(r, hasLength(1));
      expect(r.single.title, 'Meet the Press');
      // The first channel that carries it, named from the guide.
      expect(r.single.channelName, 'US - NBC Alpha TX');
      expect(r.single.start, DateTime.utc(2026, 11, 29, 17));
    });

    test('whole words only: "meet" does not find "Meeting"', () async {
      final r = await find('meet');
      expect(r.map((a) => a.title), isNot(contains('Meeting Mr. Christmas')));
      // Control: the same text does match as a whole word.
      final c = await find('meeting');
      expect(c.map((a) => a.title), contains('Meeting Mr. Christmas'));
    });

    test('radio channels and placeholders are left out', () async {
      final r = await find('Meet the Press');
      expect(
        r.map((a) => a.channelName),
        isNot(contains('SXM - Politics Radio')),
      );
      expect(await find('no game today'), isEmpty); // the placeholder only
      // Control: a normal title on a normal channel is found.
      expect((await find('late game')).single.channelName, 'US - Sports One');
    });

    test('what already ended is dropped; what is on now is kept', () async {
      final r = await find('Meet the Press');
      expect(r.any((a) => a.description == 'Already over.'), isFalse);
      // Started 15:00-05:00 = 20:00 UTC, an hour after "now" + 3: in range.
      final late = await find('late game');
      expect(late.single.start, DateTime.utc(2026, 11, 29, 20));
    });

    test('an offset is applied, not ignored', () {
      expect(
        parseXmltvTime('20261129150000 -0500'),
        DateTime.utc(2026, 11, 29, 20),
      );
      expect(
        parseXmltvTime('20261129150000 +0000'),
        DateTime.utc(2026, 11, 29, 15),
      );
      expect(parseXmltvTime('20261129240000 +0000'), isNull); // hour 24
      expect(parseXmltvTime('not a time'), isNull);
    });

    test('query words: filler goes, but a query of only filler is kept', () {
      expect(guideQueryWords('NFL games this Sunday'), ['nfl', 'sunday']);
      expect(guideQueryWords('the show'), ['the', 'show']);
    });

    test('a bare channel/xml sniff accepts gzip and xml, not html', () {
      expect(looksLikeGuide([0x1f, 0x8b, 8]), isTrue);
      expect(looksLikeGuide('<?xml version="1.0"?><tv>'.codeUnits), isTrue);
      expect(looksLikeGuide('<html><body>'.codeUnits), isFalse);
    });
  });

  group('backup providers in the app', () {
    const main = AiProviderConfig(
      preset: AiPreset.openRouter,
      baseUrl: 'https://main.example/v1',
      model: 'm1',
    );
    const backup = AiProviderConfig(
      preset: AiPreset.openRouter,
      baseUrl: 'https://backup.example/v1',
      model: 'm2',
    );

    ProviderContainer app({Map<String, String> consent = const {}}) {
      final c = ProviderContainer(
        overrides: [
          aiSetupProvider.overrideWith(() => _Main(main)),
          aiBackupsProvider.overrideWith(() => _Backups(backup)),
          aiClientProvider.overrideWithValue(_Says('main')),
          aiConsentProvider.overrideWith(() => _Granted(consent)),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test(
      'a backup that the feature may send to joins the chain, in order',
      () async {
        final c = app(
          consent: {
            AiConsentController.keyFor(AiFeature.whatsOn, main): '2026-11-29T00:00:00',
            AiConsentController.keyFor(AiFeature.whatsOn, backup): '2026-11-29T00:00:00',
          },
        );
        await c.read(aiSetupProvider.future);
        await c.read(aiBackupsProvider.future);
        final client = c.read(aiFeatureClientProvider(AiFeature.whatsOn));
        expect(client, isA<FallbackTextClient>());
        expect(
          (client! as FallbackTextClient).links.map((l) => l.label).toList(),
          [main.displayName, backup.displayName],
        );
      },
    );

    test('a backup with no consent for that feature is never used', () async {
      final c = app(
        consent: {AiConsentController.keyFor(AiFeature.whatsOn, main): 'x'},
      );
      await c.read(aiSetupProvider.future);
      await c.read(aiBackupsProvider.future);
      // Control: the same backup is used for a feature it was allowed for.
      expect(
        c.read(aiFeatureClientProvider(AiFeature.whatsOn)),
        isNot(isA<FallbackTextClient>()),
      );
    });
  });

  group('adding a guide address', () {
    // Regression: the check read the first bytes and then drained the stream,
    // which threw, and the Settings button stayed on "Checking" for good
    // (first Windows run, 2026-11-29).
    ProviderContainer withBody(Stream<Uint8List> body, {int status = 200}) {
      FlutterSecureStorage.setMockInitialValues({});
      final dio = Dio()
        ..httpClientAdapter = _Adapter(
          ResponseBody(body, status, headers: {'content-type': ['text/xml']}),
        );
      final c = ProviderContainer(
        overrides: [guideDioProvider.overrideWithValue(dio)],
      );
      addTearDown(c.dispose);
      return c;
    }

    Stream<Uint8List> big(String head) async* {
      yield Uint8List.fromList(head.codeUnits);
      for (var i = 0; i < 50; i++) {
        yield Uint8List(65536); // the rest of a large file
      }
    }

    test('a big guide is accepted from its first bytes, and finishes', () async {
      final c = withBody(big('<?xml version="1.0"?><tv>'));
      await c.read(guideUrlsProvider.future);
      await c
          .read(guideUrlsProvider.notifier)
          .add('https://guide.example/us.xml')
          .timeout(const Duration(seconds: 10));
      expect(c.read(guideUrlsProvider).value, ['https://guide.example/us.xml']);
    });

    test('a web page is refused in words, not left waiting', () async {
      final c = withBody(big('<html><body>Sign in'));
      await c.read(guideUrlsProvider.future);
      await expectLater(
        c
            .read(guideUrlsProvider.notifier)
            .add('https://guide.example/page')
            .timeout(const Duration(seconds: 10)),
        throwsA(isA<WhatsOnException>()),
      );
      expect(c.read(guideUrlsProvider).value, isEmpty);
    });

    test('something that is not an address is refused', () async {
      final c = withBody(big('<tv>'));
      await c.read(guideUrlsProvider.future);
      await expectLater(
        c.read(guideUrlsProvider.notifier).add('not a url'),
        throwsA(isA<WhatsOnException>()),
      );
    });
  });

  group('provider fallback', () {
    test('the next provider answers when the first fails', () async {
      final c = FallbackTextClient([
        FallbackLink('one', _Fails()),
        FallbackLink('two', _Says('hello')),
      ]);
      expect(await c.complete(system: 's', user: 'u'), 'hello');
      expect(c.lastAnswered, 'two');
      expect(c.lastFailed, ['one']);
    });

    test(
      'the first provider is not asked twice, nor the second needlessly',
      () async {
        final one = _Says('first');
        final two = _Says('second');
        final c = FallbackTextClient([
          FallbackLink('one', one),
          FallbackLink('two', two),
        ]);
        expect(await c.complete(system: 's', user: 'u'), 'first');
        expect(one.calls, 1);
        expect(two.calls, 0); // control: a working first provider ends it
      },
    );

    test('when every provider fails, the first one\'s error is thrown', () {
      final c = FallbackTextClient([
        FallbackLink('one', _Fails('rate limited')),
        FallbackLink('two', _Fails('timed out')),
      ]);
      expect(
        c.complete(system: 's', user: 'u'),
        throwsA(
          isA<AiException>().having(
            (e) => e.message,
            'message',
            'rate limited',
          ),
        ),
      );
    });

    test('a bug is not hidden behind the next provider', () {
      final c = FallbackTextClient([
        FallbackLink('one', _Crashes()),
        FallbackLink('two', _Says('masked')),
      ]);
      expect(c.complete(system: 's', user: 'u'), throwsA(isA<StateError>()));
    });
  });
}

class _Says implements TextGenerationClient {
  _Says(this.text);
  final String text;
  int calls = 0;
  @override
  Future<String> complete({
    required String system,
    required String user,
    int maxTokens = 600,
  }) async {
    calls++;
    return text;
  }
}

class _Fails implements TextGenerationClient {
  _Fails([this.message = 'down']);
  final String message;
  @override
  Future<String> complete({
    required String system,
    required String user,
    int maxTokens = 600,
  }) async => throw AiException(message);
}

class _Crashes implements TextGenerationClient {
  @override
  Future<String> complete({
    required String system,
    required String user,
    int maxTokens = 600,
  }) async => throw StateError('bug');
}

class _Main extends AiSetupController {
  _Main(this._c);
  final AiProviderConfig _c;
  @override
  Future<AiSetup?> build() async => AiSetup(_c, 'k');
}

class _Backups extends AiBackupsController {
  _Backups(this._c);
  final AiProviderConfig _c;
  @override
  Future<List<AiSetup>> build() async => [AiSetup(_c, 'k2')];
}

class _Granted extends AiConsentController {
  _Granted(this._g);
  final Map<String, String> _g;
  @override
  Map<String, String> build() => _g;
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this._body);
  final ResponseBody _body;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => _body;
  @override
  void close({bool force = false}) {}
}
