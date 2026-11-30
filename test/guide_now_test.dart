import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/core/platform/device_kind.dart';
import 'package:relay_player/core/theme/relay_theme.dart';
import 'package:relay_player/core/theme/relay_tokens.dart';
import 'package:relay_player/data/guide/guide_now.dart';
import 'package:relay_player/data/xtream/xtream_account_store.dart';
import 'package:relay_player/data/xtream/xtream_client.dart';
import 'package:relay_player/features/advanced_sources/xtream_controller.dart';
import 'package:relay_player/features/favorites_history/favorites_controller.dart';
import 'package:relay_player/features/live_tv/guide_now_provider.dart';
import 'package:relay_player/features/live_tv/live_tv_tab.dart';
import 'package:relay_player/features/whats_on/guide_store.dart';

/// What is on now, under a channel in Live TV (guide_now.dart, 2026-11-29).
/// Channel and programme names are made up (CLAUDE.md section 1).
void main() {
  // 12:00 UTC.
  final now = DateTime.utc(2026, 11, 29, 12);

  const xml = '''<?xml version="1.0"?>
<tv>
  <channel id="alpha.example"><display-name>Alpha</display-name></channel>
  <channel id="beta.example">
    <display-name>Beta News</display-name><display-name>BETA</display-name>
  </channel>
  <channel id="twin.a"><display-name>Twin</display-name></channel>
  <channel id="twin.b"><display-name>Twin</display-name></channel>
  <programme start="20261129110000 +0000" stop="20261129120000 +0000"
      channel="alpha.example"><title>Earlier Show</title></programme>
  <programme start="20261129120000 +0000" stop="20261129130000 +0000"
      channel="alpha.example"><title>Alpha Now</title><desc>long text</desc></programme>
  <programme start="20261129130000 +0000" stop="20261129140000 +0000"
      channel="alpha.example"><title>Alpha Next</title></programme>
  <programme start="20261129150000 +0000" stop="20261129160000 +0000"
      channel="alpha.example"><title>Alpha Later</title></programme>
  <programme start="20261129113000 +0000" stop="20261129123000 +0000"
      channel="beta.example"><title>Beta Now</title></programme>
</tv>''';

  Future<GuideIndex> index() =>
      scanGuideNow(Stream.value(xml), now);

  group('normalised names', () {
    test('country prefix, quality tags and brackets come off; letters and '
        'digits stay', () {
      expect(normalizeChannelName('CA: CBC HD'), 'cbc');
      expect(normalizeChannelName('US - Alpha Channel (East) FHD'), 'alphachannel');
      expect(normalizeChannelName('Channel 4+1'), 'channel41');
    });

    test('only a region prefix is taken off, not any short word', () {
      expect(normalizeChannelName('TV: Alpha'), 'tvalpha');
      expect(normalizeChannelName('CAN-DO Network'), 'candonetwork');
    });
  });

  group('reading a guide', () {
    test('keeps the programme on now and the next one, not the rest',
        () async {
      final i = await index();
      final alpha = i.byId['alpha.example']!;
      expect(alpha.now!.title, 'Alpha Now');
      expect(alpha.next!.title, 'Alpha Next');
      // Control: the finished one and the later one are not what was kept.
      expect(alpha.now!.title, isNot('Earlier Show'));
      expect(alpha.next!.title, isNot('Alpha Later'));
      expect(i.byId['beta.example']!.now!.title, 'Beta Now');
      expect(i.byId['beta.example']!.next, isNull);
    });
  });

  group('matching a channel to a guide channel', () {
    test('by the line\'s own id, in any letter case', () async {
      final i = await index();
      expect(i.match(epgId: 'ALPHA.Example', name: 'Whatever'), 'alpha.example');
    });

    test('by an identical name once prefix and quality are off', () async {
      final i = await index();
      expect(i.match(name: 'CA: Alpha HD'), 'alpha.example');
      // The guide's second display name counts too.
      expect(i.match(name: 'US: BETA'), 'beta.example');
    });

    test('a name that fits two guide channels, or none, shows nothing',
        () async {
      final i = await index();
      expect(i.match(name: 'Twin'), isNull);
      expect(i.match(name: 'Alpha Plus'), isNull);
      expect(i.match(name: ''), isNull);
    });

    test('a wrong id does not stop an exact name from matching', () async {
      final i = await index();
      expect(i.match(epgId: 'nobody', name: 'Alpha'), 'alpha.example');
    });
  });

  group('what is on at a time', () {
    test('the running programme, then the next once it has started, then '
        'nothing when both are over', () async {
      final i = await index();
      GuideNow? at(DateTime t) =>
          i.nowOn(epgId: 'alpha.example', name: 'x', at: t);
      expect(at(now.add(const Duration(minutes: 10)))!.title, 'Alpha Now');
      // The pass is half an hour old and the next one has begun.
      expect(at(now.add(const Duration(minutes: 70)))!.title, 'Alpha Next');
      expect(at(now.add(const Duration(hours: 3))), isNull);
    });

    test('several guides are asked in order, the first sure one answers',
        () async {
      final first = await scanGuideNow(
        Stream.value('<tv><channel id="a"><display-name>Other</display-name>'
            '</channel></tv>'),
        now,
      );
      final set = GuideIndexSet([first, await index()]);
      expect(
        set.nowOn(name: 'Alpha', at: now.add(const Duration(minutes: 5)))!.title,
        'Alpha Now',
      );
    });
  });

  group('the Live TV row', () {
    const account = XtreamAccount(
      id: 'a',
      name: 'Line',
      host: 'http://panel-host.example.invalid',
      username: 'user',
      liveCategoryIds: ['10'],
      liveCategoryNames: {'10': 'News'},
    );
    const channels = [
      XtreamChannel(streamId: '1', name: 'CA: Alpha HD', categoryId: '10'),
      XtreamChannel(streamId: '2', name: 'CA: Unknown Channel', categoryId: '10'),
    ];

    Future<void> pump(WidgetTester tester, GuideIndexSet? guide) async {
      DeviceKind.debugSetTelevision(false);
      tester.view.physicalSize = const Size(600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            xtreamAccountsProvider.overrideWith(() => _Accounts(account)),
            xtreamChannelsProvider.overrideWith((ref, _) async => channels),
            xtreamCategoriesProvider.overrideWith(
              (ref, _) async => const [XtreamCategory(id: '10', name: 'News')],
            ),
            favoritesProvider.overrideWith(_Favourites.new),
            guideNowIndexProvider.overrideWith((ref) async => guide),
          ],
          child: MaterialApp(
            home: RelayTheme(
              tokens: RelayPalettes.midnight,
              palette: RelayPalette.midnight,
              child: const Scaffold(body: LiveTvTab()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a channel placed for certain shows what is on, and one that '
        'is not shows nothing under its name', (tester) async {
      // The guide above is dated to a fixed day, so build a current one.
      final current = await scanGuideNow(
        Stream.value(_currentGuide(DateTime.now().toUtc())),
        DateTime.now(),
      );
      await pump(tester, GuideIndexSet([current]));
      expect(find.textContaining('Alpha Show'), findsOneWidget);
      expect(find.textContaining('until'), findsOneWidget);
      // Both channels are listed; only the placed one has a second line.
      expect(find.text('CA: Alpha HD'), findsOneWidget);
      expect(find.text('CA: Unknown Channel'), findsOneWidget);
    });

    testWidgets('with no guide read, the list is what it always was',
        (tester) async {
      await pump(tester, null);
      expect(find.text('CA: Alpha HD'), findsOneWidget);
      expect(find.textContaining('until'), findsNothing);
    });
  });

  test('nothing is read until the rows have been there a while, and leaving '
      'first cancels it', () async {
    var asked = false;
    final container = ProviderContainer(
      overrides: [
        guideUrlsProvider.overrideWith(() => _Urls(['http://guide.invalid/x'])),
        // Long enough that it cannot fire during the test.
        guideNowDelayProvider.overrideWithValue(const Duration(minutes: 10)),
      ],
    );
    final sub = container.listen(guideNowIndexProvider, (_, _) => asked = true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(guideNowIndexProvider).isLoading, isTrue);
    expect(asked, isFalse);
    // Leaving the tab drops the listener and the provider with it; nothing is
    // left pending (the test would fail on a live timer).
    sub.close();
    container.dispose();
  });
}

/// A guide with one channel and a programme that is on whenever the test runs.
String _currentGuide(DateTime nowUtc) {
  String t(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}${d.hour.toString().padLeft(2, '0')}'
      '${d.minute.toString().padLeft(2, '0')}00 +0000';
  return '<tv><channel id="alpha.example"><display-name>Alpha</display-name>'
      '</channel><programme start="${t(nowUtc.subtract(const Duration(minutes: 10)))}" '
      'stop="${t(nowUtc.add(const Duration(minutes: 50)))}" '
      'channel="alpha.example"><title>Alpha Show</title></programme></tv>';
}

class _Accounts extends XtreamAccountsController {
  _Accounts(this._account);
  final XtreamAccount _account;
  @override
  List<XtreamAccount> build() => [_account];
}

class _Favourites extends FavoritesController {
  @override
  Set<String> build() => const {};
}

class _Urls extends GuideUrlsController {
  _Urls(this._urls);
  final List<String> _urls;
  @override
  Future<List<String>> build() async => _urls;
}
