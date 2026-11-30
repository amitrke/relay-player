import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/data/xtream/xtream_client.dart';
import 'package:relay_player/features/advanced_sources/channel_checker.dart';
import 'package:relay_player/features/player/engine/playback_engine.dart';

/// The channel checker (#48, channel_checker.dart) against a fake engine.
///
/// What this pins is the §4 side, which is the part that would fail in a way
/// that looks like a flaky provider: never two streams open at once, stop
/// before every open, the slot released at the end and on cancel. And the
/// §10 rule for what "works" means: the position moving, not an accepted
/// open. Channel names are made up (CLAUDE.md §1).
void main() {
  XtreamChannel ch(String id) =>
      XtreamChannel(streamId: id, name: 'Channel $id', categoryId: '10');

  ChannelChecker checker(_FakeEngine engine) => ChannelChecker(
    engine: engine,
    urlFor: (c) async => 'stream:${c.streamId}',
    timeout: const Duration(milliseconds: 80),
    gap: const Duration(milliseconds: 1),
  );

  test('a channel works only once its picture has run; a dead one times out '
      'and a fatal error fails it', () async {
    final engine = _FakeEngine({
      'stream:1': _Does.play,
      'stream:2': _Does.nothing,
      'stream:3': _Does.fail,
      'stream:4': _Does.oneFrame,
      'stream:5': _Does.end,
    });
    final results = <String, ChannelCheck>{};
    await checker(engine).run([
      ch('1'),
      ch('2'),
      ch('3'),
      ch('4'),
      ch('5'),
    ], onResult: (c, r) => results[c.streamId] = r);

    expect(results['1']!.works, isTrue);
    expect(results['2']!.failure, ChannelFailure.timeout);
    expect(results['3']!.failure, ChannelFailure.error);
    // A first frame and then nothing is not a working channel (§10): the
    // control for '1', which differs only in the clock running on.
    expect(results['4']!.failure, ChannelFailure.timeout);
    expect(results['5']!.failure, ChannelFailure.ended);
  });

  test(
    'stops before every open, never holds two, and stops at the end',
    () async {
      final engine = _FakeEngine({
        'stream:1': _Does.play,
        'stream:2': _Does.nothing,
        'stream:3': _Does.play,
      });
      await checker(engine)
          .run([ch('1'), ch('2'), ch('3')], onResult: (_, _) {});
      expect(engine.overlapped, isFalse);
      expect(engine.calls, [
        'stop',
        'open stream:1',
        'stop',
        'open stream:2',
        'stop',
        'open stream:3',
        'stop',
      ]);
    },
  );

  test('a non-fatal engine error is not a failure', () async {
    final engine = _FakeEngine({'stream:1': _Does.warnThenPlay});
    final results = <String, ChannelCheck>{};
    await checker(engine)
        .run([ch('1')], onResult: (c, r) => results[c.streamId] = r);
    expect(results['1']!.works, isTrue);
  });

  test('cancel ends the run, gives the channel in hand no verdict, and '
      'releases the stream', () async {
    final engine = _FakeEngine({
      'stream:1': _Does.nothing,
      'stream:2': _Does.play,
    });
    final run = ChannelChecker(
      engine: engine,
      urlFor: (c) async => 'stream:${c.streamId}',
      timeout: const Duration(seconds: 30),
      gap: const Duration(milliseconds: 1),
    );
    final results = <String, ChannelCheck>{};
    final done = run.run(
      [ch('1'), ch('2')],
      onStart: (_, _) => scheduleMicrotask(run.cancel),
      onResult: (c, r) => results[c.streamId] = r,
    );
    await done.timeout(const Duration(seconds: 2));
    expect(results, isEmpty);
    expect(engine.calls.where((c) => c.startsWith('open')), ['open stream:1']);
    expect(engine.calls.last, 'stop');
  });

  group('keep only the working channels, across categories', () {
    const yes = ChannelCheck.working(Duration(seconds: 1));
    const no = ChannelCheck.failed(ChannelFailure.timeout);

    XtreamChannel inCat(String id, String cat) =>
        XtreamChannel(streamId: id, name: 'Channel $id', categoryId: cat);

    test('narrows, drops and keeps whole according to what each category '
        'showed', () {
      final checks = {'a': yes, 'b': no, 'c': no, 'd': no, 'e': yes};
      final plan = planKeepWorking({
        '1': [inCat('a', '1'), inCat('b', '1')],
        '2': [inCat('c', '2'), inCat('d', '2')],
        '3': [inCat('e', '3')],
      }, (c) => checks[c.streamId]);
      expect(plan.picks, {
        '1': ['a'],
      });
      expect(plan.dropped, {'2'});
      expect(plan.whole, {'3'});
      expect(plan.kept, 2);
      expect(plan.removed, 3);
      expect(plan.untouched, 0);
    });

    test('a category not checked all the way is left alone, not guessed at',
        () {
      // 'g' has no verdict: the unknown is not a failure.
      final checks = {'f': no, 'h': yes};
      final plan = planKeepWorking({
        '1': [inCat('f', '1'), inCat('g', '1')],
        '2': [inCat('h', '2')],
      }, (c) => checks[c.streamId]);
      expect(plan.picks, isEmpty);
      expect(plan.dropped, isEmpty);
      expect(plan.whole, {'2'});
      expect(plan.untouched, 1);
      // Control: with the missing verdict in, the same category is acted on.
      final full = planKeepWorking({
        '1': [inCat('f', '1'), inCat('g', '1')],
      }, (c) => {'f': no, 'g': no}[c.streamId]);
      expect(full.dropped, {'1'});
    });

    test('an empty category and an empty set change nothing', () {
      expect(planKeepWorking({}, (_) => null).changesAnything, isFalse);
      final plan = planKeepWorking({'1': const []}, (_) => null);
      expect(plan.changesAnything, isFalse);
      expect(plan.untouched, 0);
    });
  });

  test('sorts working first, untried next, failed last, keeping the panel '
      'order within each', () {
    final checks = {
      'a': const ChannelCheck.failed(ChannelFailure.timeout),
      'b': const ChannelCheck.working(Duration(seconds: 1)),
      'd': const ChannelCheck.working(Duration(seconds: 3)),
    };
    final sorted = sortByHealth([
      ch('a'),
      ch('b'),
      ch('c'),
      ch('d'),
    ], (c) => checks[c.streamId]);
    expect([for (final c in sorted) c.streamId], ['b', 'd', 'c', 'a']);
  });
}

enum _Does { play, nothing, fail, oneFrame, end, warnThenPlay }

class _FakeEngine implements PlaybackEngine {
  _FakeEngine(this.behaviour);

  final Map<String, _Does> behaviour;
  final calls = <String>[];
  bool _open = false;
  bool overlapped = false;

  final _position = StreamController<Duration>.broadcast();
  final _errors = StreamController<EngineError>.broadcast();
  final _completed = StreamController<void>.broadcast();

  @override
  Future<void> open(String url) async {
    calls.add('open $url');
    if (_open) overlapped = true;
    _open = true;
    // After the open returns, as a real engine reports asynchronously.
    Timer(const Duration(milliseconds: 5), () {
      switch (behaviour[url]) {
        case _Does.play:
          _position
            ..add(Duration.zero)
            ..add(const Duration(seconds: 1))
            ..add(const Duration(seconds: 2));
        case _Does.oneFrame:
          _position.add(const Duration(milliseconds: 40));
        case _Does.fail:
          _errors.add(const EngineError('failed to open', fatal: true));
        case _Does.end:
          _position.add(const Duration(milliseconds: 500));
          _completed.add(null);
        case _Does.warnThenPlay:
          _errors.add(const EngineError('no audio decoder', fatal: false));
          _position.add(const Duration(seconds: 2));
        case _Does.nothing:
        case null:
          break;
      }
    });
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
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
