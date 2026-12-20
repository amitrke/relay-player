import 'dart:convert';

import '../local/library_cache.dart';
import 'xtream_account_store.dart';
import 'xtream_client.dart';

/// Live TV's channel list as it was last fetched, kept between launches.
///
/// Opening Live TV asks the panel once per kept category, and a line with a
/// couple of hundred of them took tens of seconds to show anything (measured
/// 2026-12-18: 0.4 to 1 s a category on the one panel tried, mostly waiting).
/// The list rarely changes, so the tab now opens on the last one and refreshes
/// behind it (xtreamChannelsProvider says how). The first load after setup is
/// as slow as it was.
///
/// Kept in the library cache's box, so Settings > Privacy clears it with the
/// rest and removing a line deletes it by prefix ([liveChannelsKey]). Nothing
/// secret is in it: a channel's logo is the absolute URL the panel gave, which
/// carries no credential, as for a poster (section 3).
String liveChannelsKey(String accountId) => 'xtream|$accountId|live';

/// What the list was fetched for. A list made for other categories or picks is
/// not a stand-in for this one, so a changed choice reads as a miss.
String liveChannelsSignature(XtreamAccount account) {
  final ids = [...account.liveCategoryIds]..sort();
  final picks = account.liveChannelPicks.entries.toList()
    ..sort((a, b) => a.key.compareTo(b.key));
  return jsonEncode([
    ids,
    [
      for (final e in picks)
        if (e.value.isNotEmpty) [e.key, ([...e.value]..sort())],
    ],
  ]);
}

/// `at` first, so [LibraryCache.prune] can date the entry without decoding it.
String encodeLiveChannels(
  List<XtreamChannel> channels, {
  required String signature,
  required DateTime at,
}) => jsonEncode({
  'at': at.toIso8601String(),
  'sig': signature,
  'c': [
    for (final c in channels)
      [
        c.streamId,
        c.name,
        c.categoryId,
        c.logoUrl,
        c.epgChannelId,
        if (c.archiveDays != 0) c.archiveDays,
      ],
  ],
});

/// Null for anything damaged or written for other choices: a miss, so the tab
/// fetches as if there were no cache.
({List<XtreamChannel> channels, DateTime at})? decodeLiveChannels(
  String raw, {
  required String signature,
}) {
  try {
    final m = jsonDecode(raw);
    if (m is! Map || m['sig'] != signature) return null;
    final at = DateTime.tryParse('${m['at']}');
    final rows = m['c'];
    if (at == null || rows is! List) return null;
    return (
      at: at,
      channels: [
        for (final r in rows)
          XtreamChannel(
            streamId: r[0] as String,
            name: r[1] as String,
            categoryId: r[2] as String,
            logoUrl: r[3] as String?,
            epgChannelId: r[4] as String?,
            archiveDays: r.length > 5 ? r[5] as int : 0,
          ),
      ],
    );
  } catch (_) {
    return null;
  }
}

/// Reads and writes the list through [cache]; neither ever throws, because a
/// cache that cannot be used is only a slower start.
Future<({List<XtreamChannel> channels, DateTime at})?> readLiveChannels(
  LibraryCache cache,
  XtreamAccount account,
) async {
  try {
    final raw = await cache.readBlob(liveChannelsKey(account.id));
    if (raw == null) return null;
    return decodeLiveChannels(raw, signature: liveChannelsSignature(account));
  } catch (_) {
    return null;
  }
}

Future<void> writeLiveChannels(
  LibraryCache cache,
  XtreamAccount account,
  List<XtreamChannel> channels,
  DateTime at,
) async {
  try {
    await cache.writeBlob(
      liveChannelsKey(account.id),
      encodeLiveChannels(
        channels,
        signature: liveChannelsSignature(account),
        at: at,
      ),
    );
  } catch (_) {}
}
