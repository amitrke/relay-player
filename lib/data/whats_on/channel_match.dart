/// Matching a network name from What's on (#50) to the person's own Live TV
/// channels, on the device.
///
/// **No model, and nothing sent.** The channel list never leaves the device
/// (#50, §1): sending a provider's channel names to a search engine or an AI
/// would both leak what the person subscribes to and turn a listings lookup
/// into "find me a stream of this". So this is plain string work, which also
/// makes it testable and the same every time.
///
/// Channel names on IPTV lines carry decoration a network name does not: a
/// country prefix ("CA:", "US |", "UK - "), a quality tag ("HD", "FHD",
/// "4K"), brackets, accents, hyphens and stray symbols. Those are taken off
/// both sides, then the names are compared with their spaces closed up, so
/// "ESPN 2", "ESPN2" and "ESPN-2" are one name. A channel matches exactly
/// when what is left is the same, and partly when the channel's name starts
/// with the network's at a word boundary: "Sportsnet One" matches "CA:
/// Sportsnet One HD" exactly, "TSN" matches "TSN 3" partly, and "NBC" does
/// not match "NBCSN" at all.
///
/// **Exact matches win (2026-11-28).** Until then partial matches were
/// listed after exact ones, so "ABC" offered "ABC News 24" and "ABC Family"
/// beside "ABC", and a tap could start a different network (test finding 8).
/// Now partial matches are offered only when nothing matches exactly.
///
/// A network the page gives as several ("ESPN/ESPN+", "TNT, truTV") is split
/// and each part tried. Several matches are all offered, never one picked
/// silently (#50's test list).
///
/// Fixed 2026-11-28 from the first test pass (WHATS_ON_TEST_RESULTS.md):
/// a hyphenated name lost its first word to the country-prefix rule ("TSN-3"
/// became "3"), accents were not folded ("Télé-Québec" never met
/// "Tele-Quebec"), and spacing mattered ("ESPN 2" missed "ESPN2").
library;

/// Words dropped from both sides: picture quality and feed labels that say
/// nothing about which network it is.
const _noise = {
  'hd',
  'fhd',
  'uhd',
  'sd',
  '4k',
  '8k',
  'hevc',
  'h265',
  'h264',
  'hq',
  'lq',
  'raw',
  'backup',
  'live',
  'tv',
  'channel',
  '1080p',
  '720p',
  '50fps',
  '60fps',
};

/// Accented letters common in channel names, to their plain forms.
const _fold = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', //
  'ç': 'c',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
  'ñ': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ø': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
  'ý': 'y', 'ÿ': 'y',
  'ß': 'ss', 'æ': 'ae', 'œ': 'oe',
};

/// A leading country or language tag: two or three letters, then a colon,
/// a bar or an arrow, or a dash with a space on each side. "CA:", "US |",
/// "UK - ", "IN » ". Not a bare hyphen, which is part of names like
/// "TSN-3" (test finding 5).
final _prefix = RegExp(r'^\s*[a-z]{2,3}\s*(?:[:|»>]+|\s[-–]\s)\s*');

/// A channel or network name reduced to its meaningful words.
List<String> nameWords(String name) {
  var s = name.toLowerCase();
  s = s.split('').map((c) => _fold[c] ?? c).join();
  // Bracketed asides: "(Canada)", "[FHD]", "{backup}".
  s = s.replaceAll(RegExp(r'[\(\[\{][^\)\]\}]*[\)\]\}]'), ' ');
  s = s.replaceFirst(_prefix, '');
  s = s.replaceAll('&', ' and ').replaceAll('+', ' plus ');
  s = s.replaceAll(RegExp(r'[^a-z0-9]+'), ' ');
  return [
    for (final w in s.split(' '))
      if (w.isNotEmpty && !_noise.contains(w)) w,
  ];
}

/// The separate networks in a name like "ESPN/ESPN+" or "TNT, truTV".
List<String> splitNetworks(String network) => [
  for (final part in network.split(RegExp(r'\s*(?:/|,|;|\bor\b)\s*')))
    if (part.trim().isNotEmpty) part.trim(),
];

/// The channels in [channels] that carry [network], at most [limit]: the
/// exact matches if there are any, else the partial ones. [nameOf] reads a
/// channel's name.
List<T> matchChannels<T>(
  String network,
  List<T> channels,
  String Function(T) nameOf, {
  int limit = 6,
}) {
  final wanted = [
    for (final n in splitNetworks(network))
      if (nameWords(n).join() case final w when w.isNotEmpty) w,
  ];
  if (wanted.isEmpty) return const [];
  final exact = <T>[];
  final partial = <T>[];
  for (final c in channels) {
    final words = nameWords(nameOf(c));
    if (words.isEmpty) continue;
    final joined = words.join();
    if (wanted.contains(joined)) {
      exact.add(c);
    } else if (wanted.any((w) => _startsAtWord(words, joined, w))) {
      partial.add(c);
    }
  }
  return (exact.isNotEmpty ? exact : partial).take(limit).toList();
}

/// Whether [joined] (the channel's [words] run together) starts with
/// [prefix] and the prefix ends where one of the words does, so "tsn"
/// matches "tsn 3" and "nbc" does not match "nbcsn".
bool _startsAtWord(List<String> words, String joined, String prefix) {
  if (!joined.startsWith(prefix)) return false;
  var length = 0;
  for (final w in words) {
    length += w.length;
    if (length == prefix.length) return true;
    if (length > prefix.length) return false;
  }
  return false;
}

/// The channels in [channels] worth offering a model as possible matches for
/// [guideName], best first, at most [limit].
///
/// A guide names a channel one way ("US - NBC WHIZ Zanesville OH") and an IPTV
/// list another ("WHIZ-DT"), so the exact rules of [matchChannels] miss most
/// of them: in the 2026-11-29 eval the on-device matcher found none of the
/// local stations and 9 of 11 national channels, while a free model given a
/// shortlist found every one. This only narrows the list so the request stays
/// small (a provider's list can run to tens of thousands of channels); the
/// model decides. A channel is a candidate when it shares a word with the
/// guide's name, or one name contains the other once spaces are closed up, and
/// candidates are ordered by word overlap blended with letter-pair similarity.
List<T> shortlistChannels<T>(
  String guideName,
  List<T> channels,
  String Function(T) nameOf, {
  int limit = 15,
}) {
  final guide = nameWords(guideName);
  if (guide.isEmpty) return const [];
  final guideSet = guide.toSet();
  final guideJoined = guide.join();
  final scored = <(double, T)>[];
  for (final c in channels) {
    final words = nameWords(nameOf(c));
    if (words.isEmpty) continue;
    final joined = words.join();
    final shares =
        words.any(guideSet.contains) ||
        guideJoined.contains(joined) ||
        joined.contains(guideJoined);
    if (!shares) continue;
    final set = words.toSet();
    final inter = set.intersection(guideSet).length;
    final jaccard = inter / (set.length + guideSet.length - inter);
    scored.add((0.6 * jaccard + 0.4 * _dice(guideJoined, joined), c));
  }
  scored.sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final s in scored.take(limit)) s.$2];
}

/// Sørensen-Dice similarity of two strings' letter pairs, 0 to 1.
double _dice(String a, String b) {
  if (a.length < 2 || b.length < 2) return a == b ? 1 : 0;
  final pairs = <String, int>{};
  for (var i = 0; i < a.length - 1; i++) {
    final p = a.substring(i, i + 2);
    pairs[p] = (pairs[p] ?? 0) + 1;
  }
  var hits = 0;
  for (var i = 0; i < b.length - 1; i++) {
    final p = b.substring(i, i + 2);
    final n = pairs[p] ?? 0;
    if (n > 0) {
      pairs[p] = n - 1;
      hits++;
    }
  }
  return 2 * hits / (a.length + b.length - 2);
}
