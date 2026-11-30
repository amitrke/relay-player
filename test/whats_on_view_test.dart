import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:relay_player/core/theme/relay_theme.dart';
import 'package:relay_player/core/theme/relay_tokens.dart';
import 'package:relay_player/data/guide/xmltv_guide.dart';
import 'package:relay_player/data/whats_on/whats_on.dart';
import 'package:relay_player/data/xtream/xtream_account_store.dart';
import 'package:relay_player/data/xtream/xtream_client.dart';
import 'package:relay_player/features/whats_on/whats_on_controller.dart';
import 'package:relay_player/features/whats_on/whats_on_view.dart';
import 'package:relay_player/i18n/strings.g.dart';

/// Tapping a What's on card (#50): one matching channel opens it, several
/// offer a choice, none says so. Channel names are made up.
void main() {
  final now = DateTime.utc(2026, 11, 29, 12);
  const account = XtreamAccount(
    id: 'acc',
    name: 'Line',
    host: 'http://panel.invalid',
    username: 'u',
  );
  final event = WhatsOnEvent.fromGuide(
    GuideAiring(
      title: 'Meet the Press',
      description: '',
      channelId: 'a.us',
      channelName: 'US - NBC Alpha TX',
      start: DateTime.utc(2026, 11, 29, 17),
      stop: DateTime.utc(2026, 11, 29, 18),
    ),
  );

  ChannelMatch match(String id, String name) => ChannelMatch(
    account,
    XtreamChannel(streamId: id, name: name, categoryId: '1'),
  );

  Future<GoRouter> show(WidgetTester tester, List<ChannelMatch> matches) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: WhatsOnView(query: 'q')),
        ),
        GoRoute(
          path: '/live/:account/:stream',
          builder: (_, state) =>
              Scaffold(body: Text('PLAYING ${state.pathParameters['stream']}')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          whatsOnClockProvider.overrideWithValue(() => now),
          whatsOnProvider('q').overrideWith(
            (ref) async => WhatsOnResult(
              at: now,
              searched: 1,
              engine: WhatsOnEngine.guide,
              check: WhatsOnCheck(
                events: [event],
                listed: 1,
                dropped: const {},
                readable: true,
              ),
            ),
          ),
          whatsOnChannelsProvider('q').overrideWith(
            (ref) async => WhatsOnChannels({event.channelKey: matches}),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => RelayTheme(
            tokens: RelayPalettes.midnight,
            palette: RelayPalette.midnight,
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('one matching channel: tapping the card plays it', (
    tester,
  ) async {
    await show(tester, [match('7', 'ALPHA-DT')]);
    await tester.tap(find.text('Meet the Press'));
    await tester.pumpAndSettle();
    expect(find.text('PLAYING 7'), findsOneWidget);
  });

  testWidgets('several matches: the card offers a choice, and plays the one '
      'picked', (tester) async {
    await show(tester, [match('7', 'ALPHA-DT'), match('8', 'NBC Alpha HD')]);
    await tester.tap(find.text('Meet the Press'));
    await tester.pumpAndSettle();
    expect(find.text(tr.whatsOn.chooseChannel), findsOneWidget);
    expect(find.textContaining('PLAYING'), findsNothing); // not chosen for them
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('NBC Alpha HD'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('PLAYING 8'), findsOneWidget);
  });

  testWidgets('a chip still opens its own channel', (tester) async {
    await show(tester, [match('7', 'ALPHA-DT'), match('8', 'NBC Alpha HD')]);
    await tester.tap(find.text('NBC Alpha HD'));
    await tester.pumpAndSettle();
    expect(find.text('PLAYING 8'), findsOneWidget);
  });

  testWidgets('no match: the card says so rather than doing nothing', (
    tester,
  ) async {
    await show(tester, const []);
    await tester.tap(find.text('Meet the Press'));
    await tester.pumpAndSettle();
    expect(find.text(tr.whatsOn.noChannelOfYours), findsOneWidget);
    expect(find.textContaining('PLAYING'), findsNothing);
  });
}
