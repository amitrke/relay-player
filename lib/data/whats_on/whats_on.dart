import 'dart:convert';

import '../guide/xmltv_guide.dart';
import 'web_result.dart';

/// What's on (#50, architecture.md §21.6): "Canada NHL" or "USA Meet the
/// Press" in, events with a start time, a network and a source out.
///
/// **Two sources, and they are held to different rules.**
///
/// *A guide the person added* (§5) is the main one since 2026-11-29. Its
/// times are read by code ([WhatsOnEvent.fromGuide]), never by a model: an
/// XMLTV start carries its offset, so §21.3's rule that a model is for
/// finding and not for timing holds. A model is used afterwards, only to say
/// which of the person's own channels carry a guide channel
/// ([whatsOnChannelSystemPrompt]).
///
/// *Gemini with Google Search grounding* is the fallback when no guide has
/// been added. There a model reads what its search found, in a fixed shape,
/// and everything that would let a wrong answer through is checked here, in
/// code, and a result that fails a check is dropped, not shown with a caveat.
/// §21.3's rule is that a model's answer cannot be told apart from a correct
/// one, so the checks are about what *can* be checked:
///
/// - **A start time must carry its offset.** "7 PM" with no zone is the
///   wrong-by-an-hour bug waiting to happen, so it is not a result.
/// - **The source must be a page the search returned.** A model that invents
///   a page cannot point at one.
/// - **Past events go**, beyond a few hours (a game that started an hour ago
///   is still on), and so does anything more than a month out, which for a
///   weekly show or a game is a misreading.
///
/// What cannot be checked is said on screen instead: every result is labelled
/// with where it came from, and one marked as a national slot says to check
/// local listings (§21.2).
///
/// The Brave Search path that stood here until 2026-11-29 is gone: on a free
/// model it listed nothing for 10 of 12 queries (WHATS_ON_TEST_RESULTS.md).

/// One event the lookup found.
class WhatsOnEvent {
  const WhatsOnEvent({
    required this.title,
    required this.start,
    required this.network,
    required this.source,
    this.nationalTime = false,
    this.fromGuide = false,
  });

  /// An airing from the person's own guide. [network] is the guide's channel
  /// name with a country prefix taken off ("US - NBC WHIZ" shows as "NBC
  /// WHIZ"), and the original name is kept as [source]'s title so channels
  /// can be matched on it.
  factory WhatsOnEvent.fromGuide(GuideAiring a) => WhatsOnEvent(
    title: a.title,
    start: a.start,
    network: displayChannelName(a.channelName),
    source: WebResult(title: a.channelName, url: '', snippet: a.description),
    fromGuide: true,
  );

  /// Read from the person's guide, not found online.
  final bool fromGuide;

  /// What channels are matched on: the guide's own name for a guide airing,
  /// the network as a page wrote it otherwise.
  String get channelKey => fromGuide ? source.title : network;

  final String title;

  /// In UTC; shown converted to the device's zone.
  final DateTime start;

  /// The TV network or channel as the page names it: "Sportsnet", "NBC".
  final String network;
  final WebResult source;

  /// The page gave a national slot that affiliates may air at another local
  /// time (§21.2), so the screen says to check local listings.
  final bool nationalTime;
}

/// The rules a grounded answer is held to. A model that searches for itself
/// cites its own pages (gemini_grounded.dart).
const whatsOnRules = '''
Reply with a JSON array and nothing else. Each item:
{"event": string, "start": string, "network": string, "national": boolean, "finished": boolean, SOURCE}
- "start": ISO 8601 date and time WITH a UTC offset, e.g. 2026-11-29T19:00:00-05:00. Convert any zone abbreviation (ET, PT, IST, GMT) to its offset for that date, minding daylight saving. If no time or no zone is given, leave that event out.
- "network": the TV network or channel that airs it, as written. Leave the event out if none is named.
- "national": true when the time is a national slot that local stations may air at a different local time.
- "finished": true when the page shows it has already ended, for example a final score or a result. Prefer leaving finished events out.
Only use what the sources say. Never guess a time. When asked about a team or a show, give its next airings, not past ones. List at most 8 events, soonest first. If nothing qualifies, reply [].''';

/// The system prompt for a model that searches for itself (Gemini with
/// Google Search grounding, gemini_grounded.dart). The source is the page's
/// address, which [groundedSourceOf] checks against the pages Google's
/// search actually returned.
final whatsOnGroundedSystemPrompt =
    'Search the web and list upcoming TV airings of what the person is '
    'looking for. Prefer official league, network and broadcaster schedules.\n'
    '${whatsOnRules.replaceFirst('SOURCE', '"source": string')}\n'
    '- "source": the address of the page the time came from.';

/// The grounded user message: the time now and the query, nothing else.
String whatsOnGroundedUserMessage(String query, DateTime now) =>
    'Now: ${isoWithOffset(now)}\nLooking for: $query';

/// A guide channel name as shown: the country or feed prefix a guide puts
/// first ("US - ", "PEACOCKTV - ") taken off. The full name is still what
/// channels are matched on.
String displayChannelName(String name) =>
    name.replaceFirst(RegExp(r'^\s*[A-Za-z0-9]{2,12}\s+-\s+'), '').trim();

/// The system prompt for matching a guide's channels to the person's own.
///
/// Written from the 2026-11-29 eval (tool/whats_on_channels_eval.py): a free
/// model found every known match, but once answered a guide's "NFL Network"
/// with all fifteen candidates, "NFL 01" to "NFL 13" among them. The
/// single-best rule and the sibling rule are there for that, and
/// [parseChannelPicks] caps what is accepted anyway.
const whatsOnChannelSystemPrompt =
    'You match TV channels by name. For each numbered guide channel you get '
    'a numbered list of candidate channels from the person\'s own list. Say '
    'which candidates are the SAME channel as the guide channel: the same '
    'network and, for a local station, the same city or call sign. A '
    'candidate that is only the same network in a different city is NOT a '
    'match, and neither is a numbered sibling (ESPN2 for ESPN, NFL 01 for '
    'NFL Network). Give the single best candidate, unless several are plainly '
    'the same channel in different picture qualities. Most guide channels '
    'have zero or one match.\n'
    'Reply with only a JSON object mapping each guide channel number (as a '
    'string) to an array of candidate numbers, for example '
    '{"1": [3], "2": []}.';

/// Guide channels and, under each, the candidates drawn from the person's own
/// channels. Only names: nothing else about the channels is sent.
String whatsOnChannelUserMessage(
  List<(String guide, List<String> candidates)> items,
) {
  final b = StringBuffer();
  for (final (i, item) in items.indexed) {
    b.writeln('Guide channel ${i + 1}: ${item.$1}');
    for (final (j, c) in item.$2.indexed) {
      b.writeln('  ${j + 1}. $c');
    }
    b.writeln();
  }
  return b.toString();
}

/// Most channels accepted for one guide channel, however many the model
/// lists.
const whatsOnMaxPicks = 3;

/// The model's [answer] as, for each guide channel in turn, the zero-based
/// candidate indexes it picked. [candidateCounts] is how many candidates each
/// guide channel was offered.
///
/// Numbers outside the list the model was given are dropped, not trusted: a
/// model cannot add a channel by naming one, only choose among those offered.
/// More than [whatsOnMaxPicks] picks for one channel is the model matching a
/// whole family instead of one channel, so only the first few are kept. An
/// unreadable answer is null, so a caller can tell it from "nothing matched".
List<List<int>>? parseChannelPicks(String answer, List<int> candidateCounts) {
  final start = answer.indexOf('{');
  final end = answer.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  final Object? decoded;
  try {
    decoded = jsonDecode(answer.substring(start, end + 1));
  } on FormatException {
    return null;
  }
  if (decoded is! Map) return null;
  return [
    for (final (i, count) in candidateCounts.indexed)
      [
        if (decoded['${i + 1}'] case final List picks)
          for (final p in picks)
            if (p is int && p >= 1 && p <= count) p - 1,
      ].take(whatsOnMaxPicks).toList(),
  ];
}

/// The user message for a grounded lookup is [whatsOnGroundedUserMessage].

/// How far back an event may have started and still be listed.
///
/// Three hours, down from four (test finding 1, 2026-11-28): a game that
/// started 3 h 39 min earlier, and had a final score on its own source page,
/// was listed as "started 219 min ago". Three hours still covers most of a
/// hockey or football broadcast; past [whatsOnMayBeOver] the screen says it
/// may be over rather than implying it is on.
const whatsOnStartedWithin = Duration(hours: 3);

/// Started longer ago than this, an event is labelled "may be over".
const whatsOnMayBeOver = Duration(minutes: 90);

/// How far ahead a listing is believed.
const whatsOnHorizon = Duration(days: 31);

/// Why an item in the model's answer was left out. Counted, so an empty
/// result can say which check emptied it (test finding 3).
enum WhatsOnDrop {
  /// No event name or no network.
  missing,

  /// A start with no offset.
  noZone,

  /// A start that is not a real time: hour 24, 30 February, an offset past
  /// +14:00 (test finding 4).
  badTime,

  /// The source is not one the search returned.
  noSource,

  /// Over: started too long ago, or marked finished by the model.
  over,

  /// Further ahead than [whatsOnHorizon].
  tooFar,
}

/// What the checks made of one answer.
class WhatsOnCheck {
  const WhatsOnCheck({
    required this.events,
    required this.listed,
    required this.dropped,
    required this.readable,
  });

  final List<WhatsOnEvent> events;

  /// Items the model listed, before any check.
  final int listed;
  final Map<WhatsOnDrop, int> dropped;

  /// Whether the answer held a JSON array at all.
  final bool readable;
}

/// Every item of [answer] put through the checks (see the file doc), with
/// [sourceOf] finding the page an item's time came from, or null when it
/// cannot be tied to one. Anything that fails is dropped and counted.
/// Soonest first.
WhatsOnCheck checkWhatsOn(
  String answer,
  DateTime now,
  WebResult? Function(Map<Object?, Object?> item) sourceOf,
) {
  final list = _jsonArray(answer);
  if (list == null) {
    return const WhatsOnCheck(
      events: [],
      listed: 0,
      dropped: {},
      readable: false,
    );
  }
  final dropped = <WhatsOnDrop, int>{};
  void drop(WhatsOnDrop why) => dropped[why] = (dropped[why] ?? 0) + 1;
  final events = <WhatsOnEvent>[];
  final seen = <String>{};
  final nowUtc = now.toUtc();
  var listed = 0;
  for (final item in list) {
    if (item is! Map) continue;
    listed++;
    final title = '${item['event'] ?? ''}'.trim();
    final network = '${item['network'] ?? ''}'.trim();
    final startRaw = '${item['start'] ?? ''}'.trim();
    if (title.isEmpty || network.isEmpty) {
      drop(WhatsOnDrop.missing);
      continue;
    }
    if (!hasExplicitOffset(startRaw)) {
      drop(WhatsOnDrop.noZone);
      continue;
    }
    final start = parseStrictTime(startRaw);
    if (start == null) {
      drop(WhatsOnDrop.badTime);
      continue;
    }
    final source = sourceOf(item);
    if (source == null) {
      drop(WhatsOnDrop.noSource);
      continue;
    }
    if (item['finished'] == true ||
        start.isBefore(nowUtc.subtract(whatsOnStartedWithin))) {
      drop(WhatsOnDrop.over);
      continue;
    }
    if (start.isAfter(nowUtc.add(whatsOnHorizon))) {
      drop(WhatsOnDrop.tooFar);
      continue;
    }
    // The same airing found on two pages is one result.
    final key = '${title.toLowerCase()}|${start.toIso8601String()}';
    if (!seen.add(key)) continue;
    events.add(
      WhatsOnEvent(
        title: title,
        start: start,
        network: network,
        source: source,
        nationalTime: item['national'] == true,
      ),
    );
  }
  events.sort((a, b) => a.start.compareTo(b.start));
  return WhatsOnCheck(
    events: events,
    listed: listed,
    dropped: dropped,
    readable: true,
  );
}

final _iso = RegExp(
  r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})(?::(\d{2})(?:\.\d+)?)?'
  r'(?:Z|([+-])(\d{2}):?(\d{2}))$',
);

/// An ISO 8601 date-time ending in `Z` or `+-hh:mm` / `+-hhmm`. Dart's
/// parser takes a time with no zone as local, which is exactly the guess
/// this refuses to make.
bool hasExplicitOffset(String s) => _iso.hasMatch(s.trim());

/// [s] as UTC, or null unless every field is real. Dart's own parser
/// accepts hour 24 and an offset of +25:00 and quietly rolls them over
/// (test finding 4, 2026-11-28). Offsets in use run from -12:00 to +14:00,
/// in whole hours, halves and three quarters.
DateTime? parseStrictTime(String s) {
  final m = _iso.firstMatch(s.trim());
  if (m == null) return null;
  int g(int i) => int.parse(m.group(i)!);
  final year = g(1), month = g(2), day = g(3), hour = g(4), minute = g(5);
  final second = m.group(6) == null ? 0 : g(6);
  if (month < 1 || month > 12 || hour > 23 || minute > 59 || second > 59) {
    return null;
  }
  final asUtc = DateTime.utc(year, month, day, hour, minute, second);
  if (asUtc.day != day) return null; // 30 February and the like
  var offset = Duration.zero;
  if (m.group(7) != null) {
    final oh = g(8), om = g(9);
    if (!const {0, 30, 45}.contains(om)) return null;
    offset = Duration(hours: oh, minutes: om);
    if (m.group(7) == '-') offset = -offset;
    if (offset > const Duration(hours: 14) ||
        offset < const Duration(hours: -12)) {
      return null;
    }
  }
  return asUtc.subtract(offset);
}

/// The first JSON array in [answer]. Models wrap JSON in a code fence or a
/// sentence often enough that insisting on a bare array would drop good
/// answers.
List<Object?>? _jsonArray(String answer) {
  final start = answer.indexOf('[');
  final end = answer.lastIndexOf(']');
  if (start < 0 || end <= start) return null;
  try {
    final decoded = jsonDecode(answer.substring(start, end + 1));
    return decoded is List ? decoded : null;
  } on FormatException {
    return null;
  }
}

/// [t] in the device's zone as ISO 8601 with its offset, and no zone name.
String isoWithOffset(DateTime t) {
  final local = t.toLocal();
  final off = local.timeZoneOffset;
  final sign = off.isNegative ? '-' : '+';
  final h = off.inHours.abs().toString().padLeft(2, '0');
  final m = (off.inMinutes.abs() % 60).toString().padLeft(2, '0');
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}'
      'T${two(local.hour)}:${two(local.minute)}$sign$h:$m';
}
