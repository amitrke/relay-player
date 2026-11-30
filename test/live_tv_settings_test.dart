import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:relay_player/core/platform/device_kind.dart';
import 'package:relay_player/core/theme/relay_theme.dart';
import 'package:relay_player/core/theme/relay_tokens.dart';
import 'package:relay_player/data/xtream/xtream_account_store.dart';
import 'package:relay_player/data/xtream/xtream_client.dart';
import 'package:relay_player/features/advanced_sources/category_picker_screen.dart';
import 'package:relay_player/features/advanced_sources/channel_checker.dart';
import 'package:relay_player/features/advanced_sources/channel_picker_screen.dart';
import 'package:relay_player/features/advanced_sources/hidden_words_controller.dart';
import 'package:relay_player/features/advanced_sources/xtream_controller.dart';
import 'package:relay_player/i18n/strings.g.dart';

/// Settings, Advanced sources, Live TV (#48): the choice is kept however the
/// screen is left, search can look for channels, and the channel model the
/// search writes is the one the channel picker writes. Made-up names
/// (CLAUDE.md §1).
void main() {
  group('toggleChannelKept', () {
    XtreamChannel ch(String id, [String cat = '10']) =>
        XtreamChannel(streamId: id, name: 'C$id', categoryId: cat);
    const inCat = ['1', '2', '3'];

    test('ticking a channel in a category not kept keeps the category, '
        'narrowed to it', () {
      final r = toggleChannelKept(
        channel: ch('2'),
        selected: {},
        picks: {},
        inCategory: inCat,
      );
      expect(r.selected, {'10'});
      expect(r.picks, {
        '10': ['2'],
      });
    });

    test('unticking one from a whole category keeps all the others', () {
      final r = toggleChannelKept(
        channel: ch('2'),
        selected: {'10'},
        picks: {},
        inCategory: inCat,
      );
      expect(r.selected, {'10'});
      expect(r.picks['10'], ['1', '3']);
    });

    test('unticking the last pick drops the category rather than leaving it '
        'to read as whole', () {
      final r = toggleChannelKept(
        channel: ch('2'),
        selected: {'10'},
        picks: {
          '10': ['2'],
        },
        inCategory: inCat,
      );
      expect(r.selected, isEmpty);
      expect(r.picks, isEmpty);
    });

    test('ticking the last missing channel stores the category as whole', () {
      final r = toggleChannelKept(
        channel: ch('3'),
        selected: {'10'},
        picks: {
          '10': ['1', '2'],
        },
        inCategory: inCat,
      );
      expect(r.selected, {'10'});
      expect(r.picks.containsKey('10'), isFalse);
    });

    test('other categories are left alone', () {
      final r = toggleChannelKept(
        channel: ch('2'),
        selected: {'10', '20'},
        picks: {
          '20': ['9'],
        },
        inCategory: inCat,
      );
      expect(r.picks['20'], ['9']);
      expect(r.selected, contains('20'));
    });
  });

  group('the category screen', () {
    const categories = [
      XtreamCategory(id: '1', name: 'DE | News'),
      XtreamCategory(id: '4', name: 'DE | Kids'),
      XtreamCategory(id: '6', name: 'XX | Hidden stuff'),
    ];
    const everyChannel = [
      XtreamChannel(streamId: '11', name: 'Morning News', categoryId: '1'),
      XtreamChannel(streamId: '41', name: 'Cartoon Hour', categoryId: '4'),
      XtreamChannel(streamId: '42', name: 'News for Kids', categoryId: '4'),
      XtreamChannel(streamId: '61', name: 'News Elsewhere', categoryId: '6'),
    ];

    late List<XtreamAccount> saved;
    late int fullFetches;

    Future<void> pump(
      WidgetTester tester, {
      List<String> chosen = const ['1'],
    }) async {
      DeviceKind.debugSetTelevision(false);
      tester.view.physicalSize = const Size(640, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      saved = [];
      fullFetches = 0;
      final account = XtreamAccount(
        id: 'a',
        name: 'TV subscription',
        host: 'http://panel-host.example.invalid',
        username: 'user',
        liveCategoryIds: chosen,
      );
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: TextButton(
                onPressed: () => context.push('/picker'),
                child: const Text('open'),
              ),
            ),
          ),
          GoRoute(
            path: '/picker',
            builder: (_, _) => const CategoryPickerScreen(
              accountId: 'a',
              catalogue: XtreamCatalogue.live,
            ),
          ),
          GoRoute(
            path: '/live/:accountId/:streamId',
            builder: (_, state) => Scaffold(
              body: Text(
                'playing ${state.pathParameters['streamId']} ${state.extra}',
              ),
            ),
          ),
          GoRoute(
            path: '/advanced/xtream/:accountId/channels/:categoryId',
            builder: (_, state) => ChannelPickerScreen(
              accountId: state.pathParameters['accountId']!,
              categoryId: state.pathParameters['categoryId']!,
              args: state.extra! as ChannelPickerArgs,
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            xtreamAccountsProvider.overrideWith(() => _Saving(account, saved)),
            xtreamCategoriesProvider.overrideWith((ref, _) async => categories),
            xtreamCategoryChannelsProvider.overrideWith(
              (ref, arg) async => [
                for (final c in everyChannel)
                  if (c.categoryId == arg.$2) c,
              ],
            ),
            xtreamAllLiveChannelsProvider.overrideWith((ref, _) async {
              fullFetches++;
              return everyChannel;
            }),
            hiddenWordsProvider.overrideWith(_HideXx.new),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            builder: (_, child) => RelayTheme(
              tokens: RelayPalettes.midnight,
              palette: RelayPalette.midnight,
              child: child!,
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    testWidgets('a tick is kept when the screen is left with Back, without '
        'pressing Done', (tester) async {
      await pump(tester);
      await tester.tap(find.text('DE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kids'));
      await tester.pumpAndSettle();
      expect(saved, isEmpty, reason: 'written on the way out, not per tap');

      await back(tester); // out of the group
      await back(tester); // out of the screen
      expect(find.text('open'), findsOneWidget);
      expect(saved, hasLength(1));
      expect(saved.single.liveCategoryIds, ['1', '4']);
    });

    testWidgets('leaving with nothing changed writes nothing (the control)', (
      tester,
    ) async {
      await pump(tester);
      await back(tester);
      expect(find.text('open'), findsOneWidget);
      expect(saved, isEmpty);
    });

    testWidgets('Done writes once and leaves', (tester) async {
      await pump(tester);
      await tester.tap(find.text('DE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kids'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr.xtream.picker.done));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
      expect(saved, hasLength(1), reason: 'not again from dispose');
    });

    testWidgets('channels picked and then backed out of are kept', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('DE'));
      await tester.pumpAndSettle();
      // Kids' channels; the category is not yet chosen.
      await tester.tap(find.text(tr.xtream.picker.channels).last);
      await tester.pumpAndSettle();
      // Whole category to start with: unticking one keeps the other.
      expect(find.text(tr.xtream.channels.allTicked(n: 2)), findsOneWidget);
      await tester.tap(find.text('Cartoon Hour'));
      await tester.pumpAndSettle();
      // The line above the list follows the ticks.
      expect(
        find.text(tr.xtream.channels.someTicked(picked: 1, total: 2)),
        findsOneWidget,
      );
      await back(tester); // out of the channel picker, no Done
      expect(find.text(tr.xtream.picker.channelsPicked(n: 1)), findsOneWidget);
      await back(tester);
      await back(tester);
      expect(saved.single.liveCategoryIds, ['1', '4']);
      expect(saved.single.liveChannelPicks, {
        '4': ['42'],
      });
    });

    testWidgets('after a check, the list can show only working or only '
        'failed channels, and a channel can be played to confirm it', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('DE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr.xtream.picker.channels).last);
      await tester.pumpAndSettle();
      expect(
        find.text(tr.xtream.check.showWorking),
        findsNothing,
        reason: 'no filter before anything is checked',
      );

      // Results as a run would leave them.
      final checks = ProviderScope.containerOf(
        tester.element(find.byType(ChannelPickerScreen)),
      ).read(channelChecksProvider.notifier);
      checks.record(
        'a',
        '41',
        const ChannelCheck.failed(ChannelFailure.timeout),
      );
      checks.record(
        'a',
        '42',
        const ChannelCheck.working(Duration(seconds: 3)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(tr.xtream.check.showWorking));
      await tester.pumpAndSettle();
      expect(find.text('News for Kids'), findsOneWidget);
      expect(find.text('Cartoon Hour'), findsNothing);

      await tester.tap(find.text(tr.xtream.check.showFailed));
      await tester.pumpAndSettle();
      expect(find.text('Cartoon Hour'), findsOneWidget);
      expect(find.text('News for Kids'), findsNothing);

      await tester.tap(
        find.byTooltip(tr.xtream.check.play(name: 'Cartoon Hour')),
      );
      await tester.pumpAndSettle();
      expect(find.text('playing 41 Cartoon Hour'), findsOneWidget);
    });

    testWidgets('opening a channel list and backing out unchanged changes '
        'nothing (the control)', (tester) async {
      await pump(tester);
      await tester.tap(find.text('DE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr.xtream.picker.channels).last);
      await tester.pumpAndSettle();
      await back(tester);
      await back(tester);
      await back(tester);
      expect(saved, isEmpty);
    });

    testWidgets('search finds channels across the categories the hidden words '
        'leave in, and ticking one keeps it', (tester) async {
      await pump(tester);
      await tester.enterText(find.byType(TextField), 'news');
      await tester.pumpAndSettle();
      expect(fullFetches, 0, reason: 'only when Channels is asked for');

      // The scope chip, above the category rows' own Channels buttons.
      await tester.tap(find.text(tr.xtream.picker.scopeChannels).first);
      await tester.pumpAndSettle();
      expect(fullFetches, 1);
      expect(find.text('Morning News'), findsOneWidget);
      expect(find.text('News for Kids'), findsOneWidget);
      // In a category "XX" hides.
      expect(find.text('News Elsewhere'), findsNothing);

      await tester.tap(find.text('News for Kids'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr.xtream.picker.done));
      await tester.pumpAndSettle();
      expect(saved.single.liveCategoryIds, ['1', '4']);
      expect(saved.single.liveChannelPicks, {
        '4': ['42'],
      });
    });
  });
}

class _Saving extends XtreamAccountsController {
  _Saving(this.account, this.saved);

  final XtreamAccount account;
  final List<XtreamAccount> saved;

  @override
  List<XtreamAccount> build() => [account];

  @override
  Future<void> save(XtreamAccount account, {String? password}) async {
    saved.add(account);
    state = [account];
  }
}

class _HideXx extends HiddenWordsController {
  @override
  List<String> build() => const ['XX'];
}
