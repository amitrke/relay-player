import 'dart:convert';

import '../search/brave_search.dart';

/// What's on (#50, architecture.md §21.6): "Canada NHL" or "USA Meet the
/// Press" in, events with a start time, a network and a source out.
///
/// The model only *reads*: it is handed the search results and asked to pull
/// out what they say, in a fixed shape. Everything that would let a wrong
/// answer through is then checked here, in code, and a result that fails a
/// check is dropped, not shown with a caveat. §21.3's rule is that a model's
/// answer cannot be told apart from a correct one, so the checks are about
/// what *can* be checked:
///
/// - **A start time must carry its offset.** "7 PM" with no zone is the
///   wrong-by-an-hour bug waiting to happen, so it is not a result.
/// - **The source must be one of the results the model was given**, by its
///   number. A model that invents a page cannot point at one.
/// - **Past events go**, beyond a few hours (a game that started an hour ago
///   is still on), and so does anything more than a month out, which for a
///   weekly show or a game is a misreading.
///
/// What cannot be checked is said on screen instead: every result is labelled
/// as found online, with its source, and one the model marks as a national
/// slot says to check local listings (§21.2).

/// One event the lookup found.
class WhatsOnEvent {
  const WhatsOnEvent({
    required this.title,
    required this.start,
    required this.network,
    required this.source,
    this.nationalTime = false,
  });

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

/// The rules every answer is held to, whichever search fed the model. The
/// Brave path asks for a result number as the source
/// ([whatsOnSystemPrompt]); a model that searches for itself cites its own
/// pages (gemini_grounded.dart).
const whatsOnRules = '''
Reply with a JSON array and nothing else. Each item:
{"event": string, "start": string, "network": string, "national": boolean, "finished": boolean, SOURCE}
- "start": ISO 8601 date and time WITH a UTC offset, e.g. 2026-11-29T19:00:00-05:00. Convert any zone abbreviation (ET, PT, IST, GMT) to its offset for that date, minding daylight saving. If no time or no zone is given, leave that event out.
- "network": the TV network or channel that airs it, as written. Leave the event out if none is named.
- "national": true when the time is a national slot that local stations may air at a different local time.
- "finished": true when the page shows it has already ended, for example a final score or a result. Prefer leaving finished events out.
Only use what the sources say. Never guess a time. When asked about a team or a show, give its next airings, not past ones. List at most 8 events, soonest first. If nothing qualifies, reply [].''';

/// The system prompt for the Brave path: the results are numbered, and the
/// source is the number, which is what makes it checkable.
final whatsOnSystemPrompt =
    'You read web search results and list upcoming TV airings they describe.\n'
    '${whatsOnRules.replaceFirst('SOURCE', '"source": number')}\n'
    '- "source": the number of the result the time came from.';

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

/// The user message: the time now, so "tonight" and "Sunday" can be placed,
/// the query, and the numbered results.
///
/// The time is sent as a bare offset, not with the zone's name: the offset
/// is all the model needs, and the name says more about where the person is
/// than the consent text promises (test finding 9, 2026-11-28).
String whatsOnUserMessage(String query, List<WebResult> results, DateTime now) {
  final b = StringBuffer()
    ..writeln('Now: ${isoWithOffset(now)}')
    ..writeln('Looking for: $query')
    ..writeln()
    ..writeln('Results:');
  for (final (i, r) in results.indexed) {
    b
      ..writeln('${i + 1}. ${r.title}')
      ..writeln('   ${r.snippet}')
      ..writeln('   ${r.url}${r.age == null ? '' : ' (${r.age})'}');
  }
  return b.toString();
}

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

/// The model's [answer] for the Brave path, checked against [results] and
/// [now]. See [checkWhatsOn].
List<WhatsOnEvent> parseWhatsOn(
  String answer,
  List<WebResult> results,
  DateTime now,
) => checkWhatsOnNumbered(answer, results, now).events;

/// [checkWhatsOn] with the source read as a result number.
WhatsOnCheck checkWhatsOnNumbered(
  String answer,
  List<WebResult> results,
  DateTime now,
) => checkWhatsOn(answer, now, (item) {
  final n = switch (item['source']) {
    final int n => n,
    final num n => n.toInt(),
    final String s => int.tryParse(s),
    _ => null,
  };
  return n == null || n < 1 || n > results.length ? null : results[n - 1];
});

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
