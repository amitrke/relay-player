import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/data/guide/xmltv_guide.dart';
import 'package:relay_player/data/xtream/xtream_client.dart';
import 'package:relay_player/features/player/player_screen.dart';

/// The panel's own guide (`get_short_epg`) as the live player reads it
/// (architecture.md §5, "A panel with its own guide", 2026-12-08).
///
/// The shapes are the ones measured on one real panel, made up again here with
/// invented titles (CLAUDE.md §1). This proves parsing and the display rule;
/// it does not prove how other panels answer.
void main() {
  String b64(String s) => base64.encode(utf8.encode(s));
  int secs(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;

  Map<String, Object?> entry(String title, DateTime start, DateTime stop) => {
        'id': '1',
        'epg_id': '1',
        'title': b64(title),
        'lang': 'en',
        // Server-zone text with no offset; deliberately wrong here, to prove
        // the timestamps are what is read.
        'start': '1999-01-01 00:00:00',
        'end': '1999-01-01 01:00:00',
        'description': b64('A description.'),
        'channel_id': 'example.channel',
        'start_timestamp': '${secs(start)}',
        'stop_timestamp': '${secs(stop)}',
      };

  final t0 = DateTime.utc(2026, 12, 8, 20);

  group('parseShortEpg', () {
    test('decodes base64 titles and reads times from the timestamps', () {
      final list = parseShortEpg({
        'epg_listings': [
          entry('Later Show', t0.add(const Duration(hours: 1)),
              t0.add(const Duration(hours: 2))),
          entry('Café Talk ★', t0, t0.add(const Duration(hours: 1))),
        ],
      });
      expect(list.map((p) => p.title), ['Café Talk ★', 'Later Show']);
      expect(list.first.start, t0);
      expect(list.first.start.isUtc, isTrue);
      expect(list.first.description, 'A description.');
    });

    test('plain-text titles are kept as they are', () {
      final e = entry('x', t0, t0.add(const Duration(hours: 1)))
        ..['title'] = 'News';
      expect(parseShortEpg({'epg_listings': [e]}).single.title, 'News');
    });

    test('no guide, a 403 body and junk all read as empty', () {
      expect(parseShortEpg({'epg_listings': []}), isEmpty);
      expect(parseShortEpg('<html>Forbidden</html>'), isEmpty);
      expect(parseShortEpg(null), isEmpty);
      expect(parseShortEpg({'epg_listings': 'nope'}), isEmpty);
    });

    test('an entry without usable timestamps is dropped, not guessed', () {
      final e = entry('x', t0, t0.add(const Duration(hours: 1)))
        ..remove('start_timestamp');
      final backwards = entry('y', t0, t0.subtract(const Duration(hours: 1)));
      expect(parseShortEpg({'epg_listings': [e, backwards]}), isEmpty);
    });
  });

  group('guideNowNextOf', () {
    XtreamProgramme p(String title, int fromH, int toH) => XtreamProgramme(
          title: title,
          start: t0.add(Duration(hours: fromH)),
          stop: t0.add(Duration(hours: toH)),
        );

    test('picks the one on now and the one after it', () {
      final g = guideNowNextOf(
        [p('Old', -2, -1), p('Now', -1, 1), p('Next', 1, 2), p('After', 2, 3)],
        t0,
      )!;
      expect(g.now!.title, 'Now');
      expect(g.next!.title, 'Next');
    });

    test('a placeholder on now is not shown as the programme', () {
      final g = guideNowNextOf(
        [p('No EVENT Today', -1, 1), p('Kick-off', 1, 3)],
        t0,
      )!;
      expect(g.now, isNull);
      expect(g.next!.title, 'Kick-off');
    });

    test('only placeholders, or nothing current, gives null', () {
      expect(guideNowNextOf([p('Signing Off', -1, 1)], t0), isNull);
      expect(guideNowNextOf([p('Old', -2, -1)], t0), isNull);
      expect(guideNowNextOf(const [], t0), isNull);
    });
  });

  test('placeholder rule: filler at the start only', () {
    for (final t in [
      'No Game Today',
      'No EVENT Today',
      'Signing Off',
      'Sign off',
      'Sendepause',
      'Off Air',
      'TBA',
    ]) {
      expect(isPlaceholderTitle(t), isTrue, reason: t);
    }
    for (final t in ['The Game Show', 'Breakfast News', 'After the Sign Off']) {
      expect(isPlaceholderTitle(t), isFalse, reason: t);
    }
  });
}
