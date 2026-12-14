import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:relay_player/core/theme/relay_theme.dart';
import 'package:relay_player/core/theme/relay_tokens.dart';
import 'package:relay_player/data/downloads/download_record.dart';
import 'package:relay_player/data/xtream/xtream_account_store.dart';
import 'package:relay_player/data/xtream/xtream_client.dart';
import 'package:relay_player/data/filesystem/device_video_source.dart';
import 'package:relay_player/data/local/history_store.dart';
import 'package:relay_player/data/plex/plex_service.dart';
import 'package:relay_player/domain/models/media_server.dart';
import 'package:relay_player/features/accounts/media_servers.dart';
import 'package:relay_player/features/advanced_sources/xtream_controller.dart';
import 'package:relay_player/features/downloads/downloads_controller.dart';
import 'package:relay_player/features/favorites_history/resume_entries.dart';
import 'package:relay_player/features/favorites_history/history_controller.dart';
import 'package:relay_player/features/local_network/local_network_tab.dart';
import 'package:relay_player/features/player/engine/playback_engine.dart';
import 'package:relay_player/features/player/playback_prefs.dart';
import 'package:relay_player/features/player/player_screen.dart';
import 'package:relay_player/features/trackers/trackers_controller.dart';

/// The player screen driven through the engine seam (architecture.md §10.2)
/// by a fake engine, which was impossible while the screen built media_kit's
/// `Player` itself. What this pins is the screen's side of the contract: stop
/// before open, "playing" only once the position moves, a stated failure when
/// it never does, and non-fatal engine errors left alone.
class _FakeEngine implements PlaybackEngine {
  _FakeEngine(this.output);

  final EngineOutput output;
  final calls = <String>[];
  final _position = StreamController<Duration>.broadcast();
  final _errors = StreamController<EngineError>.broadcast();
  final _completed = StreamController<void>.broadcast();

  /// Plays the file to its end, as media_kit's `completed` does: the clock
  /// stops at the duration and playback is no longer running.
  void complete() {
    playing = false;
    emitPosition(duration);
    _completed.add(null);
  }

  /// What media_kit was measured doing when a live stream's connection
  /// closed or stalled past its `network-timeout` (architecture.md §10, "Live
  /// end of file", 2026-10-31): mpv pauses on the last frame, so playing goes
  /// false and completed rises, the clock stays where it was, and no error
  /// arrives.
  void endOfFile() {
    playing = false;
    _completed.add(null);
  }

  void emitPosition(Duration d) {
    position = d;
    _position.add(d);
  }

  void emitError(EngineError e) => _errors.add(e);

  @override
  String get name => 'fake';
  @override
  bool get hasCompatibleFallback => false;
  @override
  Stream<EngineError> get errorStream => _errors.stream;
  @override
  // Nothing: by the time the player listens, the duration is already known
  // (see [duration]), which is the case that once left a resume waiting for
  // ever on a stream that does not replay.
  Stream<Duration> get durationStream => const Stream.empty();
  @override
  Stream<void> get completedStream => _completed.stream;
  @override
  Future<void> open(String url) async => calls.add('open $url');
  @override
  Future<void> stop() async => calls.add('stop');
  @override
  Future<void> dispose() async => calls.add('dispose');
  @override
  Widget buildView({required double subtitleScale}) =>
      const SizedBox.expand();
  @override
  Future<String?> checkOutputAfterStart() async => null;
  @override
  Future<PlaybackStats> stats() async =>
      const PlaybackStats(output: 'fake', videoCodec: 'h264', width: 1920);

  @override
  Stream<Duration> get positionStream => _position.stream;
  @override
  Duration position = Duration.zero;
  @override
  Duration duration = Duration.zero;
  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  bool playing = true;
  @override
  Future<void> seek(Duration to) async => calls.add('seek $to');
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

class _Source extends DeviceVideoSource {
  const _Source();
  @override
  Future<String?> filePathOf(String assetId) async => '/videos/$assetId.mkv';
  @override
  Future<DeviceVideo?> videoById(String assetId) async =>
      DeviceVideo(id: assetId, title: 'Holiday', duration: Duration.zero);
}

class _Prefs extends PlaybackPrefsController {
  @override
  PlaybackPrefs build() => const PlaybackPrefs();
}

class _NoHistory extends HistoryController {
  @override
  List<HistoryItem> build() => const [];
  @override
  Future<void> record(HistoryItem item) async {}
}

/// A server with one show of two seasons and one film. Plex is the kind, but
/// nothing here is Plex-specific: the screen asks only the [MediaServer]
/// interface, which is the point (§6.2).
class _Server extends PlexService {
  _Server() : super(clientId: 'test', serverId: 'server');

  final reports = <String>[];
  final lookups = <String>[];

  /// Where the server says the viewer got to, as Plex's `viewOffset` does.
  Duration? resumeFrom;

  static MediaItem _ep(String id, int season, int number) => MediaItem(
        id: id,
        type: MediaItemType.episode,
        title: 'Episode $id',
        index: number,
        parentIndex: season,
        showId: 'show',
        showTitle: 'The Show',
        duration: const Duration(minutes: 1),
      );

  static final episodes = [
    _ep('e11', 1, 1),
    _ep('e12', 1, 2),
    _ep('e21', 2, 1),
  ];

  static const film = MediaItem(
    id: 'film',
    type: MediaItemType.movie,
    title: 'A Film',
    // Set so that only the screen's own film rule keeps the card away.
    showId: 'show',
  );

  @override
  Future<MediaPlayable> directPlay(String id) async {
    final item =
        id == 'film' ? film : episodes.firstWhere((e) => e.id == id);
    return MediaPlayable(
      url: 'http://server/$id',
      title: item.title,
      duration: const Duration(minutes: 1),
      isEpisode: item.type == MediaItemType.episode,
      item: item,
      resumeFrom: resumeFrom,
    );
  }

  @override
  Future<List<MediaItem>> episodesOf(String showId) async {
    lookups.add(showId);
    return episodes;
  }

  @override
  Future<void> reportProgress({
    required String id,
    required String state,
    required Duration position,
    required Duration duration,
  }) async =>
      reports.add('$id $state');
}

class _NoDownloads extends DownloadsController {
  @override
  List<DownloadRecord> build() => const [];
}

class _NoTrackers extends TrackersController {
  @override
  TrackersState build() => const TrackersState();
  @override
  Future<void> finished(String serverId, String itemId, {DateTime? at}) async {}
}

class _Accounts extends XtreamAccountsController {
  _Accounts(this._accounts);
  final List<XtreamAccount> _accounts;
  @override
  List<XtreamAccount> build() => _accounts;
}

void main() {
  late List<_FakeEngine> engines;

  Future<void> pump(WidgetTester tester) async {
    engines = [];
    final router = GoRouter(
      initialLocation: '/play/a1',
      routes: [
        GoRoute(
          path: '/play/:id',
          builder: (_, s) =>
              PlayerScreen.device(assetId: s.pathParameters['id']!),
        ),
      ],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        deviceVideoSourceProvider.overrideWithValue(const _Source()),
        playbackPrefsProvider.overrideWith(_Prefs.new),
        historyProvider.overrideWith(_NoHistory.new),
        playbackEngineFactoryProvider.overrideWithValue((output) {
          final e = _FakeEngine(output);
          engines.add(e);
          return e;
        }),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        builder: (context, child) => RelayTheme(
          tokens: RelayPalettes.midnight,
          palette: RelayPalette.midnight,
          child: child!,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('stops before it opens, and opens what the source resolved',
      (tester) async {
    await pump(tester);
    expect(engines, hasLength(1));
    expect(engines.single.output, EngineOutput.fast);
    expect(engines.single.calls, ['stop', 'open /videos/a1.mkv']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('only a moving position counts as playing', (tester) async {
    await pump(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    engines.single.emitPosition(Duration.zero);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget,
        reason: 'a zero position is not playback');

    engines.single.emitPosition(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('a file that never moves fails with a stated reason',
      (tester) async {
    await pump(tester);
    await tester.pump(const Duration(seconds: 16));
    expect(find.textContaining('did not start playing'), findsOneWidget);
    expect(engines.single.calls.last, 'stop',
        reason: 'the connection is released, not held');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a non-fatal engine error leaves playback alone, a fatal one '
      'does not', (tester) async {
    await pump(tester);
    engines.single.emitPosition(const Duration(seconds: 1));
    await tester.pump();

    engines.single.emitError(
        const EngineError('continuing without audio', fatal: false));
    await tester.pump();
    await tester.pump();
    expect(find.text('continuing without audio'), findsNothing);

    engines.single.emitError(const EngineError('demuxer died', fatal: true));
    // One pump delivers the event and schedules the rebuild; the next draws.
    await tester.pump();
    await tester.pump();
    expect(find.text('demuxer died'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 20));
  });

  // A panel's stream URL holds the line's password (§4), and libmpv puts the
  // address it failed on into its error (seen on a TV, 2026-10-31).
  testWidgets('an error screen never shows the stream address', (tester) async {
    await pump(tester);
    engines.single.emitError(const EngineError(
        'Failed to open http://<panel-host>/live/user1/pass1/1.ts.',
        fatal: true));
    await tester.pump();
    await tester.pump();
    expect(find.text('Failed to open (address hidden)'), findsOneWidget);
    expect(find.textContaining('pass1'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 20));
  });

  /// Up next (architecture.md §12.5). Each of these was run against the
  /// screen with the feature taken out (the end ignored, the film guard
  /// removed, Play now given focus, Back left to leave) and failed, so
  /// passing means something.
  group('when an episode ends', () {
    late _Server server;

    Future<void> pumpServer(
      WidgetTester tester,
      String id, {
      Duration? resumeFrom,
      String query = '',
    }) async {
      engines = [];
      server = _Server()..resumeFrom = resumeFrom;
      // The player is pushed over another page, as it always is in the app.
      // That matters: go_router gives a replacement a fresh page (and so a
      // fresh player) only when the page it replaces was itself pushed.
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, _) => const Text('home')),
          GoRoute(
            path: '/play/:serverId/:ratingKey',
            builder: (_, s) => PlayerScreen.plex(
              serverId: s.pathParameters['serverId']!,
              ratingKey: s.pathParameters['ratingKey']!,
              fromStart: s.uri.queryParameters['start'] == '0',
              trailer: s.uri.queryParameters['trailer'] == '1',
            ),
          ),
        ],
      );
      await tester.pumpWidget(ProviderScope(
        overrides: [
          connectedServersProvider
              .overrideWithValue([ConnectedServer(service: server)]),
          downloadsProvider.overrideWith(_NoDownloads.new),
          trackersProvider.overrideWith(_NoTrackers.new),
          onDeckProvider.overrideWith((_) async => const []),
          playbackPrefsProvider.overrideWith(_Prefs.new),
          historyProvider.overrideWith(_NoHistory.new),
          playbackEngineFactoryProvider.overrideWithValue((output) {
            final e = _FakeEngine(output)
              ..duration = const Duration(minutes: 1);
            engines.add(e);
            return e;
          }),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => RelayTheme(
            tokens: RelayPalettes.midnight,
            palette: RelayPalette.midnight,
            child: child!,
          ),
        ),
      ));
      unawaited(router.push('/play/server/$id$query'));
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      // Past the page transition. Not pumpAndSettle: the spinner never settles.
      await tester.pump(const Duration(milliseconds: 500));
    }

    /// Starts playback and plays it to the end.
    Future<void> playToEnd(WidgetTester tester) async {
      engines.last.emitPosition(const Duration(seconds: 1));
      await tester.pump();
      engines.last.complete();
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
    }

    Future<void> finish(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 20));
    }

    // The film page's two buttons (§12 screen 5): Resume uses the saved
    // position, Play from start ignores it. The first is the control: it
    // shows the seek happens at all, so its absence below means something.
    testWidgets('a saved position is resumed from', (tester) async {
      await pumpServer(tester, 'film',
          resumeFrom: const Duration(minutes: 5));
      await tester.pump();
      expect(engines.single.calls, contains('seek 0:05:00.000000'));
      await finish(tester);
    });

    testWidgets('Play from start ignores it', (tester) async {
      await pumpServer(tester, 'film',
          resumeFrom: const Duration(minutes: 5), query: '?start=0');
      await tester.pump();
      expect(engines.single.calls.where((c) => c.startsWith('seek')), isEmpty);
      await finish(tester);
    });

    // A title page's Trailer (2026-11-01). The control is the episode test
    // below, which shows the same play-to-end reports and looks up the next
    // episode; a trailer must do neither, and must not resume.
    testWidgets('a trailer starts at 0, reports nothing, offers nothing',
        (tester) async {
      await pumpServer(tester, 'e11',
          resumeFrom: const Duration(minutes: 5), query: '?trailer=1');
      await tester.pump();
      expect(engines.single.calls, contains('open http://server/e11'));
      expect(engines.single.calls.where((c) => c.startsWith('seek')), isEmpty);
      await playToEnd(tester);
      expect(server.reports, isEmpty);
      expect(server.lookups, isEmpty);
      await finish(tester);
      expect(server.reports, isEmpty);
    });

    testWidgets('reports the episode, offers the next season, and plays it '
        'when the countdown runs out', (tester) async {
      await pumpServer(tester, 'e12');
      await playToEnd(tester);

      expect(find.text('Up next'), findsOneWidget);
      expect(find.text('S2 E1 · Episode e21'), findsOneWidget);
      expect(server.reports, ['e12 stopped'],
          reason: 'the finished episode is reported before anything else');

      await tester.pump(const Duration(seconds: 5));
      expect(engines, hasLength(1), reason: 'still counting down');

      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(engines, hasLength(2));
      expect(engines.first.calls.last, 'dispose');
      expect(engines.first.calls, contains('stop'));
      expect(engines.last.calls, ['stop', 'open http://server/e21']);
      expect(server.reports, ['e12 stopped'],
          reason: 'leaving the ended player does not report it again');
      await finish(tester);
    });

    testWidgets('Cancel has focus, and pressing it keeps the player here',
        (tester) async {
      await pumpServer(tester, 'e12');
      await playToEnd(tester);
      await tester.pump();

      expect(FocusManager.instance.primaryFocus?.debugLabel, 'up-next-cancel',
          reason: 'one press on a remote must not commit to the next one');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.text('Up next'), findsNothing);

      await tester.pump(const Duration(seconds: 15));
      expect(engines, hasLength(1));
      await finish(tester);
    });

    testWidgets('Back cancels the card instead of leaving', (tester) async {
      await pumpServer(tester, 'e12');
      await playToEnd(tester);
      await tester.pump();
      expect(find.text('Up next'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Up next'), findsNothing);
      expect(find.byType(PlayerScreen), findsOneWidget);

      await tester.pump(const Duration(seconds: 15));
      expect(engines, hasLength(1));
      await finish(tester);
    });

    testWidgets('no card after the last episode', (tester) async {
      await pumpServer(tester, 'e21');
      await playToEnd(tester);
      expect(server.reports, ['e21 stopped']);
      expect(find.text('Up next'), findsNothing);
      await finish(tester);
    });

    testWidgets('no card after a film', (tester) async {
      await pumpServer(tester, 'film');
      await playToEnd(tester);
      expect(server.reports, ['film stopped']);
      expect(server.lookups, isEmpty,
          reason: 'a film is not part of anything to look up');
      expect(find.text('Up next'), findsNothing);
      await tester.pump(const Duration(seconds: 15));
      expect(engines, hasLength(1));
      await finish(tester);
    });
  });

  /// A live channel after it has started (architecture.md §10, "Live
  /// reconnect" and "Live end of file"). The end-of-file cases were run
  /// against the screen without `_onLiveEnded` and failed: the engine was
  /// never stopped or reopened, and the 30 s pump shows the freeze watch did
  /// not catch it either. The viewer's pause is the control that shows the
  /// pass is not just a timer reconnecting anything that stands still.
  group('a live channel', () {
    const account = XtreamAccount(
      id: 'a',
      name: 'Line',
      host: 'http://panel-host.example.invalid',
      username: 'u',
      liveCategoryIds: ['1'],
    );
    const url = 'http://panel-host.example.invalid/live/u/p/7.ts';

    Future<void> pumpLive(WidgetTester tester, {String format = 'ts'}) async {
      engines = [];
      final router = GoRouter(
        initialLocation: '/live/7',
        routes: [
          GoRoute(
            path: '/live/:id',
            builder: (_, s) => PlayerScreen.live(
              accountId: 'a',
              streamId: s.pathParameters['id']!,
            ),
          ),
        ],
      );
      await tester.pumpWidget(ProviderScope(
        overrides: [
          xtreamAccountsProvider.overrideWith(() => _Accounts([account])),
          xtreamClientProvider.overrideWith((ref, _) async => XtreamClient(
                host: account.host,
                username: 'u',
                password: 'p',
              )),
          xtreamLiveFormatProvider.overrideWith((ref, _) async => format),
          xtreamChannelsProvider.overrideWith((ref, _) async => const [
                XtreamChannel(streamId: '7', name: 'Channel', categoryId: '1'),
              ]),
          playbackPrefsProvider.overrideWith(_Prefs.new),
          historyProvider.overrideWith(_NoHistory.new),
          playbackEngineFactoryProvider.overrideWithValue((output) {
            final e = _FakeEngine(output);
            engines.add(e);
            return e;
          }),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => RelayTheme(
            tokens: RelayPalettes.midnight,
            palette: RelayPalette.midnight,
            child: child!,
          ),
        ),
      ));
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
    }

    /// The clock moving, which is what counts as playing (§10).
    Future<void> play(WidgetTester tester, Duration at) async {
      engines.single
        ..playing = true
        ..emitPosition(at);
      await tester.pump();
    }

    int opens() =>
        engines.single.calls.where((c) => c == 'open $url').length;

    Future<void> finish(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 20));
    }

    testWidgets('opens the channel', (tester) async {
      await pumpLive(tester);
      expect(engines.single.calls, ['stop', 'open $url']);
      await finish(tester);
    });

    // §10, "Live over HLS": the line's own allowed formats decide.
    testWidgets('opens the channel over HLS when the line allows it',
        (tester) async {
      await pumpLive(tester, format: 'm3u8');
      expect(engines.single.calls, [
        'stop',
        'open http://panel-host.example.invalid/live/u/p/7.m3u8',
      ]);
      await finish(tester);
    });

    testWidgets('a stream that reaches end of file is stopped and reopened',
        (tester) async {
      await pumpLive(tester);
      await play(tester, const Duration(seconds: 1));
      await play(tester, const Duration(minutes: 3));

      engines.single.endOfFile();
      // One pump delivers the event and schedules the rebuild; the next draws.
      await tester.pump();
      await tester.pump();
      expect(engines.single.calls.last, 'stop',
          reason: 'released before the wait, so the panel sees it go (§4)');
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(opens(), 2);
      expect(engines.single.calls.sublist(2), ['stop', 'stop', 'open $url'],
          reason: 'stop before open, never open beside');

      await play(tester, const Duration(seconds: 1));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('did not come back'), findsNothing);

      // Nothing else fires: this was one drop, not a loop.
      await tester.pump(const Duration(seconds: 30));
      expect(opens(), 2);
      await finish(tester);
    });

    testWidgets('a viewer pause is left alone', (tester) async {
      await pumpLive(tester);
      await play(tester, const Duration(seconds: 1));
      engines.single.playing = false;
      await tester.pump(const Duration(seconds: 30));
      expect(opens(), 1);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await finish(tester);
    });

    // The 10 s freeze watch itself is not pinned here: it measures stillness
    // with `DateTime.now()`, which a widget test's fake clock does not move.

    // Q9: a panel may send one request to a dead server and the next to a
    // working one. Each way a first open can fail gets exactly one more try.
    for (final (how, fail) in <(String, Future<void> Function(WidgetTester))>[
      (
        'ends',
        (tester) async {
          engines.single.endOfFile();
          await tester.pump();
        },
      ),
      (
        'errors',
        (tester) async {
          engines.single.emitError(
              const EngineError('Failed to open', fatal: true));
          await tester.pump();
        },
      ),
      // Silence, which is most of what libmpv gives: the startup guard.
      ('says nothing', (tester) => tester.pump(const Duration(seconds: 15))),
    ]) {
      testWidgets('a first open that $how is tried once more', (tester) async {
        await pumpLive(tester);
        await fail(tester);
        expect(engines.single.calls.last, 'stop');
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        await tester.pump(const Duration(seconds: 2));
        await tester.pump();
        expect(opens(), 2);

        await play(tester, const Duration(seconds: 1));
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await finish(tester);
      });
    }

    testWidgets('a channel that never opens fails after that one retry',
        (tester) async {
      await pumpLive(tester);
      await tester.pump(const Duration(seconds: 15));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump(const Duration(seconds: 15));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(engines.single.calls.last, 'stop');
      await tester.pump(const Duration(seconds: 30));
      expect(opens(), 2);
      await finish(tester);
    });

    testWidgets('a stream that keeps ending gives up after three tries',
        (tester) async {
      await pumpLive(tester);
      await play(tester, const Duration(seconds: 1));
      for (var attempt = 1; attempt <= 3; attempt++) {
        engines.single.endOfFile();
        await tester.pump();
        await tester.pump(Duration(seconds: 2 * attempt));
        await tester.pump();
        expect(opens(), attempt + 1);
        await play(tester, const Duration(seconds: 1));
      }
      engines.single.endOfFile();
      await tester.pump();
      await tester.pump();
      expect(find.text('This channel stopped and did not come back.'),
          findsOneWidget);
      expect(engines.single.calls.last, 'stop',
          reason: 'the connection is released on giving up');
      await tester.pump(const Duration(seconds: 20));
      expect(opens(), 4);
      await finish(tester);
    });
  });
}
