import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:xml/xml_events.dart';

import 'xmltv_guide.dart';

/// What is on a channel now, from a guide the person added (architecture.md
/// §21.6, "What is playing", 2026-11-29).
///
/// **One pass per guide, a small result.** The guide is read once, as a stream
/// inside [Isolate.run] like [searchGuideFile] (§5: no DOM), and the pass keeps
/// only the programme on now and the one after it for each guide channel: a few
/// thousand short entries, however big the file. A row in Live TV then looks
/// its channel up in that result, which costs nothing, so only the rows on
/// screen ever do any work.
///
/// **Only what is certain is shown.** A channel is tied to a guide channel in
/// two ways, both exact:
/// - the line's own `epg_channel_id` equals a guide channel id (any letter
///   case), or
/// - the channel's name, with the country prefix, quality tags and brackets
///   taken off ([normalizeChannelName]), equals one guide channel's name.
/// If a name fits more than one guide channel, nothing is shown: a wrong show
/// under a channel is worse than none. Measured 2026-11-29 on one real line
/// against two public guides, that ties about half of Canada's channels and a
/// fifth of the USA's; no looser rule was tried, so the rest show nothing.

/// A programme with its times, UTC.
class GuideNow {
  const GuideNow({required this.title, required this.start, required this.stop});

  final String title;
  final DateTime start;
  final DateTime stop;
}

/// The programme on now and the next one, for one guide channel.
class GuideNowNext {
  const GuideNowNext({this.now, this.next});

  final GuideNow? now;
  final GuideNow? next;
}

/// The result of reading one guide: its channels and what is on them.
class GuideIndex {
  GuideIndex({required this.names, required this.byId, required this.builtAt})
    : _lowerIds = {for (final id in byId.keys.followedBy(names.keys)) id.toLowerCase(): id},
      _byName = _nameIndex(names);

  /// Guide channel id to its display names.
  final Map<String, List<String>> names;

  /// Guide channel id to what is on it, for channels that have a programme.
  final Map<String, GuideNowNext> byId;

  /// When the pass ran; "now" was taken at this moment.
  final DateTime builtAt;

  final Map<String, String> _lowerIds;

  /// Normalised name to the guide channels that carry it.
  final Map<String, Set<String>> _byName;

  static Map<String, Set<String>> _nameIndex(Map<String, List<String>> names) {
    final out = <String, Set<String>>{};
    for (final e in names.entries) {
      for (final n in [...e.value, e.key]) {
        final key = normalizeChannelName(n);
        if (key.isNotEmpty) out.putIfAbsent(key, () => {}).add(e.key);
      }
    }
    return out;
  }

  /// The guide channel that is certainly this one, or null. See the file doc.
  String? match({String? epgId, required String name}) {
    final id = epgId?.trim();
    if (id != null && id.isNotEmpty) {
      final hit = _lowerIds[id.toLowerCase()];
      if (hit != null) return hit;
    }
    final key = normalizeChannelName(name);
    if (key.isEmpty) return null;
    final ids = _byName[key];
    return ids != null && ids.length == 1 ? ids.first : null;
  }

  /// What is on [match]'s channel at [at]: the programme running then, or the
  /// next one if it has already started (the pass may be a little old), or
  /// null. A channel with no programme to show returns null.
  GuideNow? nowOn({String? epgId, required String name, required DateTime at}) {
    final id = match(epgId: epgId, name: name);
    if (id == null) return null;
    final entry = byId[id];
    if (entry == null) return null;
    final t = at.toUtc();
    for (final p in [entry.now, entry.next]) {
      if (p != null && !p.start.isAfter(t) && p.stop.isAfter(t)) return p;
    }
    return null;
  }
}

/// Several guides, asked in the order they were added; the first to know a
/// channel for certain answers.
class GuideIndexSet {
  const GuideIndexSet(this.indexes);

  final List<GuideIndex> indexes;

  GuideNow? nowOn({String? epgId, required String name, required DateTime at}) {
    for (final index in indexes) {
      final p = index.nowOn(epgId: epgId, name: name, at: at);
      if (p != null) return p;
    }
    return null;
  }
}

/// Region prefixes a provider puts before a channel name ("CA: CBC"). Only
/// these are taken off, so a name that merely starts with a short word is left
/// whole.
///
/// A dash counts only with spaces around it ("US - CBC"), so a name that merely
/// begins with the letters ("CAN-DO Network") is left whole.
final _regionPrefix = RegExp(
  r'^\s*(?:ca|can|canada|us|usa|uk|gb|au|aus|en)\s*(?:[:|]|\s-\s)\s*',
  caseSensitive: false,
);

final _quality = RegExp(
  r'\b(?:fhd|uhd|hd|sd|4k|hevc|vip|raw|50fps|60fps)\b',
  caseSensitive: false,
);

/// A channel name reduced to what identifies it: letters and digits only, lower
/// case, with the region prefix, quality tags and anything in brackets gone.
String normalizeChannelName(String name) {
  var s = name.replaceFirst(_regionPrefix, '');
  s = s.replaceAll(RegExp(r'[\(\[\{][^\)\]\}]*[\)\]\}]'), ' ');
  s = s.replaceAll(_quality, ' ');
  return s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
}

/// Reads [xml] (decoded, decompressed text) into a [GuideIndex] for [now].
///
/// For each channel keeps the programme running at [now] and the first one that
/// starts after it. Descriptions are not read at all.
Future<GuideIndex> scanGuideNow(Stream<String> xml, DateTime now) async {
  final nowUtc = now.toUtc();
  final names = <String, List<String>>{};
  final current = <String, GuideNow>{};
  final upcoming = <String, GuideNow>{};

  String? channelId;
  String? progChannel, progStart, progStop;
  String? title;
  String? field;
  final text = StringBuffer();

  await for (final batch in xml.toXmlEvents().normalizeEvents()) {
    for (final e in batch) {
      switch (e) {
        case XmlStartElementEvent():
          final name = e.name;
          String? attr(String n) => e.attributes
              .where((a) => a.name == n)
              .map((a) => a.value)
              .firstOrNull;
          if (name == 'channel') {
            channelId = attr('id');
            if (channelId != null) names.putIfAbsent(channelId, () => []);
          } else if (name == 'programme') {
            progChannel = attr('channel');
            progStart = attr('start');
            progStop = attr('stop');
            title = null;
          } else if ((channelId != null && name == 'display-name') ||
              (progChannel != null && name == 'title')) {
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
              if (value.isNotEmpty) names[channelId!]!.add(value);
            } else if (name == 'title') {
              title ??= value;
            }
            field = null;
          } else if (name == 'channel') {
            channelId = null;
          } else if (name == 'programme') {
            final id = progChannel;
            final start = parseXmltvTime(progStart);
            final stop = parseXmltvTime(progStop);
            final t = title ?? '';
            if (id != null &&
                start != null &&
                stop != null &&
                t.isNotEmpty &&
                stop.isAfter(start)) {
              final p = GuideNow(title: t, start: start, stop: stop);
              if (!start.isAfter(nowUtc) && stop.isAfter(nowUtc)) {
                current[id] = p;
              } else if (start.isAfter(nowUtc)) {
                final soonest = upcoming[id];
                if (soonest == null || start.isBefore(soonest.start)) {
                  upcoming[id] = p;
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

  return GuideIndex(
    names: names,
    byId: {
      for (final id in {...current.keys, ...upcoming.keys})
        id: GuideNowNext(now: current[id], next: upcoming[id]),
    },
    builtAt: nowUtc,
  );
}

/// [scanGuideNow] over the file at [path], decompressing gzip on the fly, in
/// its own isolate so the UI never waits on it.
Future<GuideIndex> guideIndexFromFile(String path, DateTime now) =>
    Isolate.run(() async {
      final file = File(path);
      final head = await file.openRead(0, 2).expand((b) => b).toList();
      final gz = head.length == 2 && head[0] == 0x1f && head[1] == 0x8b;
      Stream<List<int>> bytes = file.openRead();
      if (gz) bytes = bytes.transform(gzip.decoder);
      return scanGuideNow(
        bytes.transform(const Utf8Decoder(allowMalformed: true)),
        now,
      );
    });
