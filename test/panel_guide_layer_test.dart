import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/core/platform/device_kind.dart';
import 'package:relay_player/core/theme/relay_theme.dart';
import 'package:relay_player/core/theme/relay_tokens.dart';
import 'package:relay_player/data/xtream/xtream_account_store.dart';
import 'package:relay_player/data/xtream/xtream_client.dart';
import 'package:relay_player/features/advanced_sources/xtream_controller.dart';
import 'package:relay_player/features/favorites_history/favorites_controller.dart';
import 'package:relay_player/features/live_tv/channel_guide_screen.dart';
import 'package:flutter/services.dart';
import 'package:relay_player/features/live_tv/guide_grid_screen.dart';
import 'package:relay_player/features/live_tv/guide_now_provider.dart';
import 'package:relay_player/features/live_tv/live_tv_tab.dart';
import 'package:relay_player/features/live_tv/panel_guide.dart';
import 'package:relay_player/features/settings/tv_guide_section.dart';

/// The panel's own guide beyond the player (architecture.md §5, "A panel with
/// its own guide", 2026-12-08): detection, the Live TV row, the channel
/// guide, catch-up addresses and the What's on offer.
///
/// Against a fake client with made-up channels and titles (CLAUDE.md §1).
/// This proves the rules about when the panel is asked and what is shown; it
/// does not prove how a real panel answers, which is PHASE0_FINDINGS.md Q8,
/// nor how any of it looks or feels on a TV.
void main() {
  const account = XtreamAccount(
    id: 'a',
    name: 'Line',
    host: 'http://panel-host.example.invalid:8080',
    username: 'user',
    liveCategoryIds: ['10'],
    liveCategoryNames: {'10': 'News'},
  );

  group('detection', () {
    Future<bool> detect(List<XtreamChannel> channels, _FakeClient client) {
      final container = ProviderContainer(
        overrides: [
          xtreamChannelsProvider.overrideWith((ref, _) async => channels),
          xtreamClientProvider.overrideWith((ref, _) async => client),
        ],
      );
      addTearDown(container.dispose);
      return container.read(panelGuideAvailableProvider(account).future);
    }

    test('no tagged channel: no guide, and the panel is never asked', () async {
      final client = _FakeClient({});
      final found = await detect(const [
        XtreamChannel(streamId: '1', name: 'A', categoryId: '10'),
      ], client);
      expect(found, isFalse);
      expect(client.asked, isEmpty);
    });

    test('a panel that answers empty: no guide after a few probes', () async {
      final client = _FakeClient({});
      final found = await detect([
        for (var i = 0; i < 40; i++)
          XtreamChannel(
            streamId: '$i',
            name: 'C$i',
            categoryId: '10',
            epgChannelId: 'c$i.example',
          ),
      ], client);
      expect(found, isFalse);
      expect(client.asked.length, lessThanOrEqualTo(panelGuideProbes));
    });

    test('one channel with listings is enough', () async {
      final client = _FakeClient({'0': _airing('News at Nine')});
      final found = await detect(const [
        XtreamChannel(
          streamId: '0',
          name: 'A',
          categoryId: '10',
          epgChannelId: 'a.example',
        ),
      ], client);
      expect(found, isTrue);
      expect(client.asked, ['0']);
    });

    test('a failing panel reads as no guide, never an error', () async {
      final found = await detect(const [
        XtreamChannel(
          streamId: '0',
          name: 'A',
          categoryId: '10',
          epgChannelId: 'a.example',
        ),
      ], _FakeClient({}, fail: true));
      expect(found, isFalse);
    });
  });

  group('the Live TV row', () {
    Future<_FakeClient> pump(WidgetTester tester, {required bool tagged}) async {
      DeviceKind.debugSetTelevision(false);
      tester.view.physicalSize = const Size(700, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = _FakeClient({'1': _airing('Morning Bulletin')});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            xtreamAccountsProvider.overrideWith(() => _Accounts(account)),
            xtreamChannelsProvider.overrideWith(
              (ref, _) async => [
                XtreamChannel(
                  streamId: '1',
                  name: 'Alpha News',
                  categoryId: '10',
                  epgChannelId: tagged ? 'alpha.example' : null,
                ),
              ],
            ),
            xtreamCategoriesProvider.overrideWith(
              (ref, _) async => const [XtreamCategory(id: '10', name: 'News')],
            ),
            xtreamClientProvider.overrideWith((ref, _) async => client),
            favoritesProvider.overrideWith(_Favourites.new),
            guideNowIndexProvider.overrideWith((ref) async => null),
            panelGuideDelayProvider.overrideWithValue(Duration.zero),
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
      return client;
    }

    testWidgets('a tagged channel shows what is on from the panel, and the '
        'guide entry points appear', (tester) async {
      await pump(tester, tagged: true);
      expect(find.textContaining('Morning Bulletin'), findsOneWidget);
      expect(find.byTooltip('Channel guide'), findsOneWidget);
      expect(find.byTooltip('TV guide'), findsOneWidget);
    });

    testWidgets('an untagged channel asks nothing and shows nothing extra',
        (tester) async {
      final client = await pump(tester, tagged: false);
      expect(find.textContaining('Morning Bulletin'), findsNothing);
      expect(client.asked, isEmpty);
      expect(find.byTooltip('TV guide'), findsNothing);
    });
  });

  group('the channel guide', () {
    testWidgets('a kept past airing offers catch-up, the one on now is marked, '
        'and placeholders are left out', (tester) async {
      DeviceKind.debugSetTelevision(false);
      tester.view.physicalSize = const Size(700, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = DateTime.now().toUtc();
      final full = [
        XtreamProgramme(
          title: 'Yesterday Film',
          start: now.subtract(const Duration(hours: 5)),
          stop: now.subtract(const Duration(hours: 3)),
          hasArchive: true,
        ),
        XtreamProgramme(
          title: 'Lost Show',
          start: now.subtract(const Duration(hours: 3)),
          stop: now.subtract(const Duration(hours: 1)),
        ),
        XtreamProgramme(
          title: 'Live Match',
          start: now.subtract(const Duration(hours: 1)),
          stop: now.add(const Duration(hours: 1)),
        ),
        XtreamProgramme(
          title: 'No EVENT Today',
          start: now.add(const Duration(hours: 1)),
          stop: now.add(const Duration(hours: 2)),
        ),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            xtreamAccountsProvider.overrideWith(() => _Accounts(account)),
            xtreamChannelsProvider.overrideWith(
              (ref, _) async => const [
                XtreamChannel(
                  streamId: '1',
                  name: 'Alpha Sports',
                  categoryId: '10',
                  archiveDays: 3,
                ),
              ],
            ),
            panelFullEpgProvider.overrideWith((ref, _) async => full),
          ],
          child: MaterialApp(
            home: RelayTheme(
              tokens: RelayPalettes.midnight,
              palette: RelayPalette.midnight,
              child: const ChannelGuideScreen(accountId: 'a', streamId: '1'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Alpha Sports'), findsOneWidget);
      expect(find.text('Yesterday Film'), findsOneWidget);
      expect(find.text('Watch from start'), findsOneWidget);
      expect(find.text('On now'), findsOneWidget);
      expect(find.text('Lost Show'), findsOneWidget);
      expect(find.text('No EVENT Today'), findsNothing);
      expect(find.textContaining('3 days'), findsOneWidget);
    });
  });

  group('the guide grid', () {
    testWidgets("shows the group's channels with their programmes, and Left "
        'and Right move the time', (tester) async {
      DeviceKind.debugSetTelevision(false);
      tester.view.physicalSize = const Size(1000, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = _FakeClient({'1': _airing('Morning Bulletin')});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            xtreamAccountsProvider.overrideWith(() => _Accounts(account)),
            xtreamChannelsProvider.overrideWith(
              (ref, _) async => const [
                XtreamChannel(
                  streamId: '1',
                  name: 'Alpha News',
                  categoryId: '10',
                  epgChannelId: 'alpha.example',
                ),
                XtreamChannel(streamId: '2', name: 'Beta', categoryId: '10'),
                XtreamChannel(streamId: '3', name: 'Elsewhere', categoryId: '99'),
              ],
            ),
            xtreamClientProvider.overrideWith((ref, _) async => client),
            favoritesProvider.overrideWith(_Favourites.new),
            panelGuideDelayProvider.overrideWithValue(Duration.zero),
          ],
          child: MaterialApp(
            home: RelayTheme(
              tokens: RelayPalettes.midnight,
              palette: RelayPalette.midnight,
              child: const GuideGridScreen(accountId: 'a', categoryId: '10'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Alpha News'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
      expect(find.text('Elsewhere'), findsNothing);
      expect(find.text('Morning Bulletin'), findsOneWidget);
      expect(find.text('No guide'), findsOneWidget);
      // The untagged channel was never asked.
      expect(client.asked.where((id) => id == '2'), isEmpty);
      final before = tester.getTopLeft(find.text('Morning Bulletin')).dx;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Morning Bulletin')).dx,
        lessThan(before),
      );
    });
  });

  group('catch-up address', () {
    final client = XtreamClient(
      host: 'http://panel-host.example.invalid',
      username: 'u',
      password: 'p',
    );

    test('written in the panel clock, minutes rounded down', () {
      expect(
        client.catchUpUrl(
          '42',
          start: DateTime.utc(2026, 12, 8, 19, 5),
          length: const Duration(minutes: 60, seconds: 30),
          ext: 'm3u8',
        ),
        'http://panel-host.example.invalid/timeshift/u/p/60/'
        '2026-12-08:19-05/42.m3u8',
      );
      // A panel two hours ahead of UTC, across midnight.
      expect(
        client.catchUpUrl(
          '42',
          start: DateTime.utc(2026, 12, 8, 23, 30),
          length: const Duration(minutes: 30),
          serverOffset: const Duration(hours: 2),
        ),
        'http://panel-host.example.invalid/timeshift/u/p/30/'
        '2026-12-09:01-30/42.ts',
      );
    });

    test('server clock offset from time_now and timestamp_now', () {
      // The shape measured: a UTC panel, read a few seconds apart.
      final utc = DateTime.utc(2026, 12, 9, 1, 26, 27);
      final epoch = utc.millisecondsSinceEpoch ~/ 1000;
      expect(
        serverClockOffset('2026-12-09 01:26:27', epoch),
        Duration.zero,
      );
      expect(
        serverClockOffset('2026-12-09 01:26:31', '$epoch'),
        Duration.zero,
      );
      expect(
        serverClockOffset('2026-12-08 20:26:27', epoch),
        const Duration(hours: -5),
      );
      expect(
        serverClockOffset('2026-12-09 06:56:27', epoch),
        const Duration(hours: 5, minutes: 30),
      );
      expect(serverClockOffset(null, epoch), isNull);
      expect(serverClockOffset('junk', epoch), isNull);
    });
  });

  group('What\'s on: the account\'s own guide', () {
    test('address and the already-added check', () {
      final url = accountGuideUrl(account, 'secret');
      expect(
        url,
        'http://panel-host.example.invalid:8080/xmltv.php'
        '?username=user&password=secret',
      );
      expect(isAccountGuide(url, account), isTrue);
      // Still recognised after the password changed.
      expect(
        isAccountGuide(accountGuideUrl(account, 'changed'), account),
        isTrue,
      );
      expect(
        isAccountGuide('https://guides.example.invalid/us.xml.gz', account),
        isFalse,
      );
    });
  });
}

List<XtreamProgramme> _airing(String title) {
  final now = DateTime.now().toUtc();
  return [
    XtreamProgramme(
      title: title,
      start: now.subtract(const Duration(minutes: 20)),
      stop: now.add(const Duration(minutes: 40)),
    ),
  ];
}

class _FakeClient extends XtreamClient {
  _FakeClient(this.answers, {this.fail = false})
    : super(
        host: 'http://panel-host.example.invalid',
        username: 'u',
        password: 'p',
      );

  final Map<String, List<XtreamProgramme>> answers;
  final bool fail;
  final asked = <String>[];

  @override
  Future<List<XtreamProgramme>> shortEpg(String streamId, {int limit = 3}) async {
    asked.add(streamId);
    if (fail) throw const XtreamException('down');
    return answers[streamId] ?? const [];
  }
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
