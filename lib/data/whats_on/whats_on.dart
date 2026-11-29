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

/// The system prompt. Asks for JSON and nothing else, with the result number
/// as the source, which is what makes the source checkable.
const whatsOnSystemPrompt = '''
You read web search results and list upcoming TV airings they describe.
Reply with a JSON array and nothing else. Each item:
{"event": string, "start": string, "network": string, "source": number, "national": boolean}
- "start": ISO 8601 date and time WITH a UTC offset, e.g. 2026-11-29T19:00:00-05:00. Convert any zone abbreviation (ET, PT, IST, GMT) to its offset for that date. If a result gives no time or no zone, leave that event out.
- "network": the TV network or channel that airs it, as written in the result. Leave the event out if none is named.
- "source": the number of the result the time came from.
- "national": true when the time is a national slot that local stations may air at a different local time.
Only use what the results say. Never guess a time. List at most 8 events, soonest first. If nothing qualifies, reply [].''';

/// The user message: the time now, so "tonight" and "Sunday" can be placed,
/// the query, and the numbered results.
String whatsOnUserMessage(String query, List<WebResult> results, DateTime now) {
  final b = StringBuffer()
    ..writeln('Now: ${_isoWithOffset(now)}')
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
const whatsOnStartedWithin = Duration(hours: 4);

/// How far ahead a listing is believed.
const whatsOnHorizon = Duration(days: 31);

/// The model's [answer], checked against [results] and [now]. Anything that
/// fails a check (see the file doc) is dropped. Soonest first.
List<WhatsOnEvent> parseWhatsOn(
  String answer,
  List<WebResult> results,
  DateTime now,
) {
  final list = _jsonArray(answer);
  if (list == null) return const [];
  final events = <WhatsOnEvent>[];
  final seen = <String>{};
  for (final item in list) {
    if (item is! Map) continue;
    final title = '${item['event'] ?? ''}'.trim();
    final network = '${item['network'] ?? ''}'.trim();
    final startRaw = '${item['start'] ?? ''}'.trim();
    final source = switch (item['source']) {
      final int n => n,
      final num n => n.toInt(),
      final String s => int.tryParse(s),
      _ => null,
    };
    if (title.isEmpty || network.isEmpty) continue;
    if (source == null || source < 1 || source > results.length) continue;
    if (!hasExplicitOffset(startRaw)) continue;
    final start = DateTime.tryParse(startRaw)?.toUtc();
    if (start == null) continue;
    if (start.isBefore(now.toUtc().subtract(whatsOnStartedWithin))) continue;
    if (start.isAfter(now.toUtc().add(whatsOnHorizon))) continue;
    // The same airing found on two pages is one result.
    final key = '${title.toLowerCase()}|${start.toIso8601String()}';
    if (!seen.add(key)) continue;
    events.add(
      WhatsOnEvent(
        title: title,
        start: start,
        network: network,
        source: results[source - 1],
        nationalTime: item['national'] == true,
      ),
    );
  }
  events.sort((a, b) => a.start.compareTo(b.start));
  return events;
}

/// An ISO 8601 date-time ending in `Z` or `±hh:mm` / `±hhmm`. Dart's parser
/// takes a time with no zone as local, which is exactly the guess this
/// refuses to make.
bool hasExplicitOffset(String s) =>
    RegExp(r'T\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:?\d{2})$').hasMatch(s);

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

String _isoWithOffset(DateTime t) {
  final local = t.toLocal();
  final off = local.timeZoneOffset;
  final sign = off.isNegative ? '-' : '+';
  final h = off.inHours.abs().toString().padLeft(2, '0');
  final m = (off.inMinutes.abs() % 60).toString().padLeft(2, '0');
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}'
      'T${two(local.hour)}:${two(local.minute)}$sign$h:$m'
      ' (${local.timeZoneName})';
}
