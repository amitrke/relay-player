import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:xml/xml_events.dart';

/// Searching an XMLTV guide the person added (architecture.md §5, §21.6).
///
/// **Streaming, and off the UI isolate.** A national guide is tens of
/// megabytes compressed and a million `<programme>` elements (measured
/// 2026-11-29: 58 MB gzip, 1.1 M programmes for one US file). §5 forbids a
/// full DOM, and holding the decompressed text is as bad, so the file is read
/// as a stream, one element at a time, inside [Isolate.run]. Only the few
/// matching airings come back. The cost is that every search scans the whole
/// file; on a Fire TV stick that is the number to watch (docs/MANUAL_TESTING.md).
///
/// **Times come from the guide, not from a model.** §21.3 says a model is for
/// finding, never for timing, and this is what lets What's on follow it: the
/// start of an airing is whatever the guide says, with its own offset.

/// One airing found in a guide.
class GuideAiring {
  const GuideAiring({
    required this.title,
    required this.description,
    required this.channelId,
    required this.channelName,
    required this.start,
    required this.stop,
  });

  final String title;
  final String description;
  final String channelId;

  /// The guide's first `<display-name>` for the channel; falls back to the id.
  final String channelName;

  /// Both in UTC.
  final DateTime start;
  final DateTime stop;
}

/// How far back an airing may have started and still be listed: the same
/// window as whats_on.dart, passed in so this file has no dependency on it.
const guideStartedWithin = Duration(hours: 3);
const guideHorizon = Duration(days: 31);

/// Most airings returned by one search.
const guideMaxAirings = 40;

/// Words in a query that say nothing about what to look for.
const _stop = {
  'next', 'game', 'games', 'on', 'the', 'this', 'tonight', 'match', 'when', //
  'is', 'a', 'of', 'in', 'tv', 'show', 'final', 'today', 'tomorrow', 'live',
  'channel', 'airs', 'air', 'watch', 'schedule', 'time',
};

/// The words of [query] worth matching, lower case. When everything in the
/// query is a stop word, all its words are kept, so "the show" still finds
/// something rather than nothing.
List<String> guideQueryWords(String query) {
  final all = RegExp(r'[a-z0-9]+')
      .allMatches(query.toLowerCase())
      .map((m) => m.group(0)!)
      .toList();
  final kept = [
    for (final w in all)
      if (!_stop.contains(w)) w,
  ];
  return kept.isEmpty ? all : kept;
}

/// Radio and audio-only channels ("SXM", "SiriusXM", "...Radio"): the first
/// run of NFL queries was topped by them (2026-11-29) and a TV lookup should
/// not be.
final _radio = RegExp(r'\b(sxm|siriusxm|radio)\b', caseSensitive: false);

/// A title that is a placeholder, not a programme ("No Game Today").
///
/// Widened 2026-12-08 from a panel's own guide, where a sample of 15 channels
/// gave "No EVENT Today", "Signing Off" and German "Sendepause" (off air) as
/// the programme on now. Anchored at the start, so a real title that merely
/// contains one of these words is kept.
final _placeholder = RegExp(
  r'^(no game|no event|off air|sign(ing)? off|sendepause|paid program|'
  r'to be announced|tba$)',
  caseSensitive: false,
);

/// Whether [title] is filler rather than a programme: shown nowhere, and not
/// a search result. One rule for What's on, Live TV and the player.
bool isPlaceholderTitle(String title) => _placeholder.hasMatch(title.trim());

bool _hasWord(String haystack, String word) =>
    RegExp('\\b${RegExp.escape(word)}\\b').hasMatch(haystack);

/// XMLTV's `20261129200000 +0000`, as UTC; null unless it is a real time.
/// A time with no offset is read as UTC, which is what the format specifies.
DateTime? parseXmltvTime(String? raw) {
  if (raw == null) return null;
  final m = RegExp(
    r'^\s*(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})?\s*(?:([+-])(\d{2})(\d{2}))?\s*$',
  ).firstMatch(raw);
  if (m == null) return null;
  int g(int i) => int.parse(m.group(i)!);
  final year = g(1), month = g(2), day = g(3), hour = g(4), minute = g(5);
  final second = m.group(6) == null ? 0 : g(6);
  if (month < 1 || month > 12 || hour > 23 || minute > 59 || second > 59) {
    return null;
  }
  final asUtc = DateTime.utc(year, month, day, hour, minute, second);
  if (asUtc.day != day) return null;
  var offset = Duration.zero;
  if (m.group(7) != null) {
    offset = Duration(hours: g(8), minutes: g(9));
    if (offset > const Duration(hours: 14)) return null;
    if (m.group(7) == '-') offset = -offset;
  }
  return asUtc.subtract(offset);
}

/// The airings in [xml] (decoded text, already decompressed) that match
/// [words] and are on now or coming up, best first.
///
/// Whole words only ("meet" is not "meeting"); a title match ranks above a
/// description match; one title at one start time is listed once, under the
/// first channel that carries it, since a show on forty local stations at once
/// is one airing to read. Channels are read before programmes in XMLTV, so a
/// programme's channel name is known when it is reached.
Future<List<GuideAiring>> scanGuide(
  Stream<String> xml,
  List<String> words,
  DateTime now, {
  int limit = guideMaxAirings,
}) async {
  if (words.isEmpty) return const [];
  final nowUtc = now.toUtc();
  final from = nowUtc.subtract(guideStartedWithin);
  final to = nowUtc.add(guideHorizon);

  final names = <String, String>{};
  final rows = <(bool, GuideAiring)>[];

  String? channelId; // inside <channel>
  String? progChannel, progStart, progStop; // inside <programme>
  String? title, desc;
  String? field; // the child element whose text is being read
  final text = StringBuffer();

  await for (final batch in xml.toXmlEvents().normalizeEvents()) {
    for (final e in batch) {
      switch (e) {
        case XmlStartElementEvent():
          final name = e.name;
          if (name == 'channel') {
            channelId = e.attributes
                .where((a) => a.name == 'id')
                .map((a) => a.value)
                .firstOrNull;
          } else if (name == 'programme') {
            String? attr(String n) => e.attributes
                .where((a) => a.name == n)
                .map((a) => a.value)
                .firstOrNull;
            progChannel = attr('channel');
            progStart = attr('start');
            progStop = attr('stop');
            title = null;
            desc = null;
          } else if ((channelId != null && name == 'display-name') ||
              (progChannel != null && (name == 'title' || name == 'desc'))) {
            field = name;
            text.clear();
          }
        case XmlTextEvent() || XmlCDATAEvent():
          if (field != null) {
            text.write(
              e is XmlTextEvent ? e.value : (e as XmlCDATAEvent).value,
            );
          }
        case XmlEndElementEvent():
          final name = e.name;
          if (name == field) {
            final value = text.toString().trim();
            if (name == 'display-name') {
              names.putIfAbsent(channelId!, () => value);
            } else if (name == 'title') {
              title ??= value;
            } else if (name == 'desc') {
              desc ??= value;
            }
            field = null;
          } else if (name == 'channel') {
            channelId = null;
          } else if (name == 'programme') {
            final start = parseXmltvTime(progStart);
            final stop = parseXmltvTime(progStop) ?? start;
            if (start != null &&
                stop != null &&
                !start.isBefore(from) &&
                !start.isAfter(to) &&
                stop.isAfter(nowUtc)) {
              final id = progChannel ?? '';
              final channelName = names[id] ?? id;
              final t = title ?? '';
              final d = desc ?? '';
              if (!_radio.hasMatch(channelName) && !_placeholder.hasMatch(t)) {
                final hay = '$channelName $t $d'.toLowerCase();
                if (words.every((w) => _hasWord(hay, w))) {
                  final inTitle = words.every(
                    (w) => _hasWord(t.toLowerCase(), w),
                  );
                  rows.add((
                    inTitle,
                    GuideAiring(
                      title: t,
                      description: d,
                      channelId: id,
                      channelName: channelName,
                      start: start,
                      stop: stop,
                    ),
                  ));
                }
              }
            }
            progChannel = null;
          }
        default:
          break;
      }
    }
  }

  rows.sort((a, b) {
    if (a.$1 != b.$1) return a.$1 ? -1 : 1;
    return a.$2.start.compareTo(b.$2.start);
  });
  final seen = <String>{};
  final out = <GuideAiring>[];
  for (final (_, row) in rows) {
    if (seen.add('${row.title}|${row.start.toIso8601String()}')) out.add(row);
    if (out.length == limit) break;
  }
  return out;
}

/// [scanGuide] over the file at [path], decompressing a gzip file on the fly,
/// in its own isolate so the UI never waits on it.
Future<List<GuideAiring>> searchGuideFile(
  String path,
  List<String> words,
  DateTime now, {
  int limit = guideMaxAirings,
}) => Isolate.run(() async {
  final file = File(path);
  final head = await file.openRead(0, 2).expand((b) => b).toList();
  final gz = head.length == 2 && head[0] == 0x1f && head[1] == 0x8b;
  Stream<List<int>> bytes = file.openRead();
  if (gz) bytes = bytes.transform(gzip.decoder);
  return scanGuide(
    bytes.transform(const Utf8Decoder(allowMalformed: true)),
    words,
    now,
    limit: limit,
  );
});

/// Whether the first bytes of a download look like a guide: gzip, or XML.
bool looksLikeGuide(List<int> head) {
  if (head.length >= 2 && head[0] == 0x1f && head[1] == 0x8b) return true;
  final text = utf8.decode(head, allowMalformed: true).trimLeft();
  return text.startsWith('<?xml') || text.startsWith('<tv');
}
