import 'package:dart_plex/dart_plex.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/data/local/history_store.dart';
import 'package:relay_player/features/favorites_history/resume_entries.dart';
import 'package:relay_player/features/favorites_history/watch_state.dart';
import 'package:relay_player/data/plex/plex_service.dart';

/// Plex watch state combined with this device's history.
///
/// Pins the rules, not Plex: that a real server's On Deck and view counts look
/// like these fixtures is a check against a real account (MANUAL_TESTING.md).
HistoryItem _local(
  String id, {
  required int positionMin,
  required DateTime at,
  PlaybackKind kind = PlaybackKind.server,
  bool? episode,
}) =>
    HistoryItem(
      kind: kind,
      episode: episode,
      sourceId: 'server',
      itemId: id,
      title: 'local $id',
      position: Duration(minutes: positionMin),
      duration: const Duration(minutes: 100),
      lastWatchedAt: at,
    );

PlexMetadata _deck(
  String id, {
  PlexMetadataType type = PlexMetadataType.movie,
  int? offsetMin,
  DateTime? viewed,
  int episode = 3,
}) =>
    PlexMetadata.fromJson({
      'ratingKey': id,
      'key': '/library/metadata/$id',
      'type': type.name,
      'title': 'plex $id',
      'grandparentTitle': 'The Show',
      'parentIndex': 2,
      'index': episode,
      'duration': 100 * 60000,
      'thumb': '/library/metadata/$id/thumb/1',
      'grandparentThumb': '/library/metadata/show-$id/thumb/1',
      'grandparentRatingKey': 'show-$id',
      'viewOffset': ?(offsetMin == null ? null : offsetMin * 60000),
      'lastViewedAt': ?(viewed == null
          ? null
          : viewed.millisecondsSinceEpoch ~/ 1000),
    });

ResumeEntry _entry(PlexMetadata m, {String server = 'server'}) =>
    ResumeEntry.fromServer(server, PlexService.itemOf(m))!;

void main() {
  final earlier = DateTime.utc(2026, 9, 1);
  final later = DateTime.utc(2026, 9, 2);

  group('WatchState', () {
    test('Plex says watched and nothing local', () {
      final w = WatchState.resolve(plexViewCount: 1);
      expect(w.watched, isTrue);
      expect(w.inProgress, isFalse);
    });

    test('a Plex offset on a watched title is a rewatch, shown as progress',
        () {
      final w = WatchState.resolve(
        plexViewCount: 2,
        plexOffset: const Duration(minutes: 30),
        plexDuration: const Duration(minutes: 100),
      );
      expect(w.watched, isFalse);
      expect(w.progress, closeTo(0.3, 0.001));
    });

    test('finishing here beats an older Plex offset', () {
      final w = WatchState.resolve(
        local: _local('1', positionMin: 98, at: later),
        plexOffset: const Duration(minutes: 30),
        plexDuration: const Duration(minutes: 100),
        plexLastViewedAt: earlier,
      );
      expect(w.watched, isTrue);
    });

    test('a newer Plex state beats older local history', () {
      final w = WatchState.resolve(
        local: _local('1', positionMin: 20, at: earlier),
        plexViewCount: 1,
        plexLastViewedAt: later,
      );
      expect(w.watched, isTrue);
    });

    test('a glance here does not undo a watch elsewhere', () {
      final w = WatchState.resolve(
        local: HistoryItem(
          kind: PlaybackKind.server,
          sourceId: 'server',
          itemId: '1',
          title: 't',
          position: const Duration(seconds: 20),
          duration: const Duration(minutes: 100),
          lastWatchedAt: later,
        ),
        plexViewCount: 1,
        plexLastViewedAt: earlier,
      );
      expect(w.watched, isTrue);
    });
  });

  group('mergeResume', () {
    test('Plex adds what was watched elsewhere, and next-up episodes', () {
      final merged = mergeResume(history: const [], plexDeck: [
        _entry(_deck('a', offsetMin: 40, viewed: later)),
        _entry(_deck('b', type: PlexMetadataType.episode)),
      ]);
      expect(merged.map((e) => e.itemId), ['a', 'b']);
      expect(merged[0].detail, '60 min left');
      expect(merged[1].title, 'The Show');
      expect(merged[1].detail, 'S2 E3 · Up next');
      expect(merged[1].progress, isNull);
    });

    test('the newer of local and Plex wins for the same title', () {
      final merged = mergeResume(
        history: [_local('a', positionMin: 10, at: earlier)],
        plexDeck: [_entry(_deck('a', offsetMin: 50, viewed: later))],
      );
      expect(merged, hasLength(1));
      expect(merged.single.progress, closeTo(0.5, 0.001));
    });

    test('finishing here hides Plex\'s older half-watched entry', () {
      final merged = mergeResume(
        history: [_local('a', positionMin: 99, at: later)],
        plexDeck: [_entry(_deck('a', offsetMin: 50, viewed: earlier))],
      );
      expect(merged, isEmpty);
    });

    test('a dismissed Plex entry stays hidden until its state changes', () {
      final entry = _entry(_deck('a', offsetMin: 50, viewed: earlier));
      final dismissed = {entry.key: entry.signature};
      expect(
          mergeResume(history: const [], plexDeck: [entry], dismissed: dismissed),
          isEmpty);

      final watchedMore = _entry(_deck('a', offsetMin: 70, viewed: later));
      expect(
          mergeResume(
              history: const [], plexDeck: [watchedMore], dismissed: dismissed),
          hasLength(1));
    });

    test('newest first, undated next-up entries last in Plex order', () {
      final merged = mergeResume(
        history: [_local('local', positionMin: 10, at: earlier)],
        plexDeck: [
          _entry(_deck('next1', type: PlexMetadataType.episode)),
          _entry(_deck('recent', offsetMin: 10, viewed: later)),
          _entry(_deck('next2', type: PlexMetadataType.episode, episode: 4)),
        ],
      );
      expect(merged.map((e) => e.itemId), ['recent', 'local', 'next1', 'next2']);
    });

    // Two connected servers that both hold a show each put its next episode
    // in On Deck (seen on a tablet, 2026-10-30).
    test('the same episode from two servers appears once', () {
      final merged = mergeResume(
        history: const [],
        plexDeck: [
          _entry(_deck('a1', type: PlexMetadataType.episode), server: 'a'),
          _entry(_deck('b1', type: PlexMetadataType.episode), server: 'b'),
        ],
      );
      expect(merged.map((e) => '${e.sourceId}:${e.itemId}'), ['a:a1']);
    });

    test('one started beats one not yet begun, whichever came first', () {
      final merged = mergeResume(
        history: const [],
        plexDeck: [
          _entry(_deck('a1', type: PlexMetadataType.episode), server: 'a'),
          _entry(
            _deck('b1',
                type: PlexMetadataType.episode, offsetMin: 10, viewed: later),
            server: 'b',
          ),
        ],
      );
      expect(merged.map((e) => '${e.sourceId}:${e.itemId}'), ['b:b1']);
    });

    test('control: different episodes of the same show both stay', () {
      final merged = mergeResume(
        history: const [],
        plexDeck: [
          _entry(_deck('a1', type: PlexMetadataType.episode), server: 'a'),
          _entry(_deck('b2', type: PlexMetadataType.episode, episode: 4),
              server: 'b'),
        ],
      );
      expect(merged, hasLength(2));
    });
  });

  // Films resume above Movies and episodes above Series. Until 2026-09-28 the
  // row was one list above Movies, and a show in progress appeared there.
  group('episode or film', () {
    test('an episode wears its show\'s poster and opens the show page', () {
      final ep = _entry(_deck('b', type: PlexMetadataType.episode));
      expect(ep.posterPath, '/library/metadata/show-b/thumb/1',
          reason: 'the episode\'s own thumb is a still, not a poster');
      expect(ep.route, '/show/server/show-b?resume=b');
    });

    test('a film keeps its own poster and still plays from its tile', () {
      final film = _entry(_deck('a', offsetMin: 10, viewed: later));
      expect(film.posterPath, '/library/metadata/a/thumb/1');
      expect(film.route, '/play/server/a');
    });

    test('a record with no show recorded still plays directly', () {
      final ep = ResumeEntry.fromHistory(
          _local('e', positionMin: 10, at: later, episode: true));
      expect(ep.route, '/play/server/e');
    });

    test('the show a record names survives storage and opens its page', () {
      final stored = HistoryItem.fromJson(HistoryItem(
        kind: PlaybackKind.server,
        sourceId: 'server',
        itemId: 'e',
        title: 't',
        episode: true,
        showId: 's1',
        position: const Duration(minutes: 10),
        duration: const Duration(minutes: 100),
        lastWatchedAt: later,
      ).toJson())!;
      expect(ResumeEntry.fromHistory(stored).route,
          '/show/server/s1?resume=e');
    });

    test('Plex On Deck says which from the metadata type', () {
      expect(_entry(_deck('a', offsetMin: 10, viewed: later)).episode, isFalse);
      expect(
          _entry(_deck('b', type: PlexMetadataType.episode)).episode, isTrue);
    });

    test('a panel record says which from its kind alone', () {
      final film = _local('f',
          positionMin: 10, at: later, kind: PlaybackKind.xtreamVod);
      final ep = _local('e',
          positionMin: 10, at: later, kind: PlaybackKind.xtreamEpisode);
      expect(ResumeEntry.fromHistory(film).episode, isFalse);
      expect(ResumeEntry.fromHistory(ep).episode, isTrue);
    });

    test('a Plex record carries what the player recorded, through storage',
        () {
      final ep = _local('e', positionMin: 10, at: later, episode: true);
      final stored = HistoryItem.fromJson(ep.toJson())!;
      expect(stored.isEpisode, isTrue);
      expect(ResumeEntry.fromHistory(stored).episode, isTrue);
    });

    test('an old Plex record with no type counts as a film on its own', () {
      final old = _local('o', positionMin: 10, at: later);
      final json = old.toJson();
      // Records written before the field existed have no key at all, not a
      // null value; the test would pass for free if toJson wrote one.
      expect(json.containsKey('episode'), isFalse);
      expect(HistoryItem.fromJson(json)!.isEpisode, isFalse);
    });

    test('an old Plex record takes the type from On Deck and keeps its place',
        () {
      final merged = mergeResume(
        history: [_local('a', positionMin: 30, at: later)],
        plexDeck: [
          _entry(_deck('a',
              type: PlexMetadataType.episode, offsetMin: 10, viewed: earlier)),
        ],
      );
      expect(merged.single.episode, isTrue);
      expect(merged.single.progress, closeTo(0.3, 0.001),
          reason: 'local is newer, so its position still wins');
    });

    test('a recorded type is not overridden by On Deck', () {
      final merged = mergeResume(
        history: [_local('a', positionMin: 30, at: later, episode: false)],
        plexDeck: [
          _entry(_deck('a',
              type: PlexMetadataType.episode, offsetMin: 10, viewed: earlier)),
        ],
      );
      expect(merged.single.episode, isFalse);
    });
  });
}
