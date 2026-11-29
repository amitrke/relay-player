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
/// "4K"), brackets, and stray symbols. Those are stripped from both sides,
/// then a channel matches when its words *start with* the network's words:
/// "Sportsnet One" matches "CA: Sportsnet One HD" and "Sportsnet One East",
/// and does not match "Sportsnet 360". Exact matches are listed first.
///
/// A network the page gives as several ("ESPN/ESPN+", "TNT, truTV") is split
/// and each part tried. Several matches are all offered, never one picked
/// silently (#50's test list).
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

/// A channel or network name reduced to its meaningful words.
List<String> nameWords(String name) {
  var s = name.toLowerCase();
  // Bracketed asides: "(Canada)", "[FHD]", "{backup}".
  s = s.replaceAll(RegExp(r'[\(\[\{][^\)\]\}]*[\)\]\}]'), ' ');
  // A leading country or language tag: up to four letters or digits, then a
  // separator. "CA:", "US |", "UK - ", "IN » ".
  s = s.replaceFirst(RegExp(r'^\s*[a-z0-9]{1,4}\s*[:|»>\-–]+\s*'), '');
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

/// The channels in [channels] that carry [network], exact matches first, at
/// most [limit]. [nameOf] reads a channel's name.
List<T> matchChannels<T>(
  String network,
  List<T> channels,
  String Function(T) nameOf, {
  int limit = 6,
}) {
  final wanted = [
    for (final n in splitNetworks(network))
      if (nameWords(n) case final w when w.isNotEmpty) w,
  ];
  if (wanted.isEmpty) return const [];
  final exact = <T>[];
  final starts = <T>[];
  for (final c in channels) {
    final words = nameWords(nameOf(c));
    if (words.isEmpty) continue;
    var hit = 0; // 0 none, 1 starts with, 2 exact
    for (final w in wanted) {
      if (_sameWords(words, w)) {
        hit = 2;
        break;
      }
      if (_startsWith(words, w)) hit = 1;
    }
    if (hit == 2) {
      exact.add(c);
    } else if (hit == 1) {
      starts.add(c);
    }
  }
  return [...exact, ...starts].take(limit).toList();
}

bool _sameWords(List<String> a, List<String> b) =>
    a.length == b.length && _startsWith(a, b);

bool _startsWith(List<String> words, List<String> prefix) {
  if (prefix.length > words.length) return false;
  for (var i = 0; i < prefix.length; i++) {
    if (words[i] != prefix[i]) return false;
  }
  return true;
}
