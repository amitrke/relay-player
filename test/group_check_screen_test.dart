import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:relay_player/core/platform/device_kind.dart';
import 'package:relay_player/core/theme/relay_theme.dart';
import 'package:relay_player/core/theme/relay_tokens.dart';
import 'package:relay_player/core/theme/relay_widgets.dart';
import 'package:relay_player/data/xtream/xtream_account_store.dart';
import 'package:relay_player/data/xtream/xtream_client.dart';
import 'package:relay_player/features/advanced_sources/category_picker_screen.dart';
import 'package:relay_player/features/advanced_sources/group_check_screen.dart';
import 'package:relay_player/features/advanced_sources/hidden_words_controller.dart';
import 'package:relay_player/features/advanced_sources/xtream_controller.dart';
import 'package:relay_player/features/player/engine/playback_engine.dart';
import 'package:relay_player/i18n/strings.g.dart';

/// Checking every channel of the ticked categories in one run, then keeping
/// only the working ones (group_check_screen.dart, 2026-11-29). Names are made
/// up (CLAUDE.md section 1).
void main() {
  const categories = [
    XtreamCategory(id: '1', name: 'Place | News'),
    XtreamCategory(id: '2', name: 'Place | Kids'),
    XtreamCategory(id: '3', name: 'Place | Music'),
  ];

  XtreamChannel ch(String id, String cat) =>
      XtreamChannel(streamId: id, name: 'Channel $id', categoryId: cat);

  // 1: one works, one is dead, so it is narrowed. 2: none work, so it is
  // dropped. 3: all work, so it is kept whole.
  final channels = {
    '1': [ch('a', '1'), ch('b', '1')],
    '2': [ch('c', '2'), ch('d', '2')],
    '3': [ch('e', '3')],
  };
  const working = {'a', 'e'};
  const host = 'http://panel-host.example.invalid';

  late List<XtreamAccount> saved;

  Future<void> pump(WidgetTester tester) async {
    DeviceKind.debugSetTelevision(false);
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    saved = [];
    const account = XtreamAccount(
      id: 'a',
      name: 'TV subscription',
      host: host,
      username: 'user',
      liveCategoryIds: ['1', '2', '3'],
    );
    final engine = _FakeEngine({
      for (final id in ['a', 'b', 'c', 'd', 'e'])
        '$host/live/user/pw/$id.ts': working.contains(id)
            ? _Does.play
            : _Does.fail,
    });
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
          path: '/advanced/xtream/:accountId/check',
          builder: (_, state) => GroupCheckScreen(
            accountId: state.pathParameters['accountId']!,
            args: state.extra! as GroupCheckArgs,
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
            (ref, arg) async => channels[arg.$2]!,
          ),
          xtreamClientProvider.overrideWith(
            (ref, a) async =>
                XtreamClient(host: host, username: 'user', password: 'pw'),
          ),
          xtreamLiveFormatProvider.overrideWith((ref, a) async => 'ts'),
          playbackEngineFactoryProvider.overrideWithValue((output) => engine),
          hiddenWordsProvider.overrideWith(_NoHiddenWords.new),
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

  /// Presses Start and lets the run go on until nothing is left to check.
  ///
  /// In real time and outside the test's fake clock: the checker's own timers
  /// (its gap between channels) and the chain of awaits behind them did not
  /// advance under pump, so the run is started in the real zone. A dead channel
  /// here fails at once, so the 12 s timeout is never waited for.
  Future<void> startAndFinish(WidgetTester tester) async {
    final start = tester.widget<RelayButton>(
      find.widgetWithText(RelayButton, tr.xtream.groupCheck.start),
    );
    await tester.runAsync(() async => start.onPressed!());
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      if (find.text(tr.xtream.groupCheck.allDone).evaluate().isNotEmpty) return;
    }
    fail('the check did not finish');
  }

  testWidgets(
    'checks every ticked category in one run, and keeping the working ones '
    'narrows, drops and keeps whole as each deserves',
    (tester) async {
      await pump(tester);
      await tester.tap(find.text(tr.xtream.groupCheck.open));
      await tester.pumpAndSettle();

      // Everything is read first: 5 channels in 3 categories.
      expect(
        find.text(tr.xtream.groupCheck.intro(n: 5, m: 3, minutes: 1)),
        findsOneWidget,
      );
      await startAndFinish(tester);

      expect(
        find.text(tr.xtream.groupCheck.row(ok: 1, bad: 1, left: 0)),
        findsOneWidget,
      );
      expect(
        find.text(tr.xtream.groupCheck.row(ok: 0, bad: 2, left: 0)),
        findsOneWidget,
      );
      expect(
        find.text(tr.xtream.groupCheck.row(ok: 1, bad: 0, left: 0)),
        findsOneWidget,
      );

      await tester.tap(find.text(tr.xtream.groupCheck.keep));
      await tester.pumpAndSettle();
      expect(find.text(tr.xtream.groupCheck.confirmTitle), findsOneWidget);
      await tester.tap(find.text(tr.xtream.groupCheck.confirm));
      await tester.pumpAndSettle();

      // Back on the picker, with the outcome said, and nothing written yet:
      // like every other change there, it is written when the screen is left.
      expect(find.text(tr.xtream.groupCheck.applied(n: 1)), findsOneWidget);
      expect(saved, isEmpty);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      final account = saved.last;
      // Category 2 dropped, 3 kept whole (no narrowing stored), 1 narrowed to
      // the channel that played.
      expect(account.liveCategoryIds, ['1', '3']);
      expect(account.liveChannelPicks, {
        '1': ['a'],
      });
    },
  );

  testWidgets('declining the confirmation changes nothing', (tester) async {
    await pump(tester);
    await tester.tap(find.text(tr.xtream.groupCheck.open));
    await tester.pumpAndSettle();
    await startAndFinish(tester);
    await tester.tap(find.text(tr.xtream.groupCheck.keep));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.xtream.groupCheck.cancel));
    await tester.pumpAndSettle();
    // Still on the check screen, and nothing handed back.
    expect(find.text(tr.xtream.groupCheck.title), findsOneWidget);
    expect(saved, isEmpty);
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

class _NoHiddenWords extends HiddenWordsController {
  @override
  List<String> build() => const [];
}

enum _Does { play, fail }

/// Plays the channels it is told to and sits silent on the rest, which is all
/// the checker needs to tell a working channel from a dead one.
class _FakeEngine implements PlaybackEngine {
  _FakeEngine(this.behaviour);

  final Map<String, _Does> behaviour;
  bool _open = false;

  final _position = StreamController<Duration>.broadcast();
  final _errors = StreamController<EngineError>.broadcast();
  final _completed = StreamController<void>.broadcast();

  @override
  Future<void> open(String url) async {
    _open = true;
    scheduleMicrotask(() {
      if (behaviour[url] == _Does.fail) {
        _errors.add(const EngineError('failed to open', fatal: true));
      } else {
        _position
          ..add(Duration.zero)
          ..add(const Duration(seconds: 1))
          ..add(const Duration(seconds: 2));
      }
    });
  }

  @override
  Future<void> stop() async {
    _open = false;
  }

  @override
  Stream<Duration> get positionStream => _position.stream;
  @override
  Stream<EngineError> get errorStream => _errors.stream;
  @override
  Stream<void> get completedStream => _completed.stream;

  @override
  String get name => 'fake';
  @override
  bool get hasCompatibleFallback => false;
  @override
  Stream<Duration> get durationStream => const Stream.empty();
  @override
  Future<void> dispose() async {}
  @override
  Widget buildView({required double subtitleScale}) => const SizedBox();
  @override
  Future<String?> checkOutputAfterStart() async => null;
  @override
  Future<PlaybackStats> stats() async => const PlaybackStats();
  @override
  Duration get position => Duration.zero;
  @override
  Duration get duration => Duration.zero;
  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  bool get playing => _open;
  @override
  Future<void> seek(Duration to) async {}
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> playOrPause() async {}
  @override
  Future<void> setVolume(double percent) async {}
  @override
  Stream<TrackList> get tracksStream => const Stream.empty();
  @override
  TrackList get tracks => const TrackList();
  @override
  Stream<TrackSelection> get selectionStream => const Stream.empty();
  @override
  TrackSelection get selection => const TrackSelection();
  @override
  Future<void> setAudioTrack(MediaTrack track) async {}
  @override
  Future<void> setSubtitleTrack(MediaTrack? track) async {}
}
