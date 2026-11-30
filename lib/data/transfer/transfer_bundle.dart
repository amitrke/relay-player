import 'dart:convert';

import '../filesystem/smb_source.dart';
import '../xtream/xtream_account_store.dart';
import '../../i18n/strings.g.dart';

/// The things that can be moved to another device, as the user sees them.
///
/// Plex is not here, on purpose (§17.3): a Plex token is bound to the client
/// identifier that requested it, so a copied one cannot be assumed to work, and
/// linking Plex on a TV is already a code on the screen and nothing to type.
enum TransferItem {
  preferences,
  xtream,
  smb,
  tmdb,
  ai,

  /// Tracker sign-ins (§19). They move, unlike Plex, because a tracker token
  /// belongs to the account, not to a device; and they have to, because
  /// AniList and MyAnimeList cannot be signed in to on a TV at all.
  trackers,

  /// The TV guide addresses added for What's on (§21.6). They move because
  /// typing a long address is hardest on the device What's on matters most on,
  /// a TV. An address can carry a login, so it is its own item the receiver
  /// can decline, like the accounts.
  guides;

  String get label => switch (this) {
    preferences => tr.transfer.item.preferences,
    xtream => tr.transfer.item.xtream,
    smb => tr.transfer.item.smb,
    tmdb => tr.transfer.item.tmdb,
    ai => tr.transfer.item.ai,
    trackers => tr.transfer.item.trackers,
    guides => tr.transfer.item.guides,
  };

  String get description => switch (this) {
    preferences => tr.transfer.item.preferencesSub,
    xtream => tr.transfer.item.xtreamSub,
    smb => tr.transfer.item.smbSub,
    tmdb => tr.transfer.item.tmdbSub,
    ai => tr.transfer.item.aiSub,
    trackers => tr.transfer.item.trackersSub,
    guides => tr.transfer.item.guidesSub,
  };
}

/// Thrown for a bundle that is not one of ours or is from a newer app.
class TransferFormatException implements Exception {
  const TransferFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// An Xtream account with the password that lives in secure storage.
class TransferredXtream {
  const TransferredXtream(this.account, this.password);

  final XtreamAccount account;
  final String? password;
}

/// An SMB share with the password that lives in secure storage.
class TransferredSmb {
  const TransferredSmb(this.share, this.password);

  final SmbShare share;
  final String? password;
}

/// An AI provider and its key. [more] are the providers after it, in the order
/// they are tried (§21.6); only the first is ever read as the main provider.
class TransferredAi {
  const TransferredAi(this.config, this.key, {this.more = const []});

  /// `AiProviderConfig.toJson()`, kept as the map it is so this file does not
  /// need to know what is in it.
  final Map<String, String> config;
  final String? key;
  final List<TransferredAi> more;

  /// Every provider in the list, in order.
  List<TransferredAi> get all => [
    TransferredAi(config, key),
    ...more,
  ];
}

/// Everything one device sends another, before it is sealed (§17).
///
/// **What it deliberately leaves out:**
/// - Consent. §8.2's acknowledgement for Advanced sources and §9.3's per
///   feature, per provider AI consent are moments the person on *that* device
///   has to have. Copying a "yes" would skip them, so accounts arrive switched
///   off if the receiver has not accepted §8.2, and AI arrives asking.
/// - The Advanced sources switch itself, for the same reason.
/// - Anything cached, and watch history and favourites (§16.3 rules out
///   syncing them, and this is a one-off copy, not sync).
/// - Plex (see [TransferItem]).
/// - Downloaded guide files: a cache the receiver fetches again.
class TransferBundle {
  TransferBundle({
    required this.createdAt,
    this.preferences = const {},
    this.xtream = const [],
    this.smb = const [],
    this.tmdbKey,
    this.ai,
    this.trackers = const {},
    this.guides = const [],
  });

  static const format = 'subnext-transfer';
  static const version = 1;

  final DateTime createdAt;

  /// Only keys in [TransferPreferences]; anything else is dropped on read.
  final Map<String, Object> preferences;
  final List<TransferredXtream> xtream;
  final List<TransferredSmb> smb;
  final String? tmdbKey;
  final TransferredAi? ai;

  /// Tracker kind name to its token record (`TrackerToken.toJson()`), kept as
  /// maps so this file does not depend on the trackers.
  final Map<String, Map<String, Object?>> trackers;

  /// TV guide addresses, in priority order. Only http and https survive
  /// [decode].
  final List<String> guides;

  /// Most guides a bundle may carry: the same cap the app itself enforces.
  static const maxGuides = 4;

  /// What this bundle contains.
  Set<TransferItem> get items => {
    if (preferences.isNotEmpty) TransferItem.preferences,
    if (xtream.isNotEmpty) TransferItem.xtream,
    if (smb.isNotEmpty) TransferItem.smb,
    if (tmdbKey != null) TransferItem.tmdb,
    if (ai != null) TransferItem.ai,
    if (trackers.isNotEmpty) TransferItem.trackers,
    if (guides.isNotEmpty) TransferItem.guides,
  };

  /// A line per item for the confirmation screen. Names and counts, never a
  /// host, username or key: this appears on a TV across a living room.
  String describe(TransferItem item) => switch (item) {
    TransferItem.preferences => tr.transfer.item.settings(
      n: preferences.length,
    ),
    TransferItem.xtream => tr.transfer.item.accounts(n: xtream.length),
    TransferItem.smb => tr.transfer.item.shares(n: smb.length),
    // Nothing to count: the label already says it ("TMDB key", "AI provider"),
    // and adding "Key" after it read as a stutter on the confirmation screen.
    TransferItem.tmdb || TransferItem.ai => '',
    TransferItem.trackers => tr.transfer.item.services(n: trackers.length),
    TransferItem.guides => tr.transfer.item.guideCount(n: guides.length),
  };

  /// [describe] set after the item's label, for a title or a list line:
  /// "IPTV accounts, 2 accounts" but just "TMDB key".
  String titled(TransferItem item, {String separator = ', '}) {
    final detail = describe(item);
    return detail.isEmpty ? item.label : '${item.label}$separator$detail';
  }

  /// This bundle cut down to [keep], for a receiver that declined some of it.
  TransferBundle only(Set<TransferItem> keep) => TransferBundle(
    createdAt: createdAt,
    preferences: keep.contains(TransferItem.preferences) ? preferences : {},
    xtream: keep.contains(TransferItem.xtream) ? xtream : const [],
    smb: keep.contains(TransferItem.smb) ? smb : const [],
    tmdbKey: keep.contains(TransferItem.tmdb) ? tmdbKey : null,
    ai: keep.contains(TransferItem.ai) ? ai : null,
    trackers: keep.contains(TransferItem.trackers) ? trackers : const {},
    guides: keep.contains(TransferItem.guides) ? guides : const [],
  );

  List<int> encode() => utf8.encode(
    jsonEncode({
      'format': format,
      'version': version,
      'createdAt': createdAt.toUtc().toIso8601String(),
      if (preferences.isNotEmpty) 'preferences': preferences,
      if (xtream.isNotEmpty)
        'xtream': [
          for (final x in xtream)
            {
              'account': x.account.toJson(),
              if (x.password != null) 'password': x.password,
            },
        ],
      if (smb.isNotEmpty)
        'smb': [
          for (final s in smb)
            {
              'share': s.share.toJson(),
              if (s.password != null) 'password': s.password,
            },
        ],
      if (tmdbKey != null) 'tmdbKey': tmdbKey,
      if (ai != null)
        'ai': {
          'config': ai!.config,
          if (ai!.key != null) 'key': ai!.key,
          // Additive: an older app reads 'config' and 'key' and ignores this,
          // so the format version stays 1.
          if (ai!.more.isNotEmpty)
            'more': [
              for (final m in ai!.more)
                {'config': m.config, if (m.key != null) 'key': m.key},
            ],
        },
      if (trackers.isNotEmpty) 'trackers': trackers,
      if (guides.isNotEmpty) 'guides': guides,
    }),
  );

  /// Reads a bundle, tolerating what it does not understand inside it and
  /// refusing what it cannot trust: the wrong format, or a version this app
  /// does not know how to read.
  static TransferBundle decode(List<int> bytes) {
    final Object? raw;
    try {
      raw = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw TransferFormatException(tr.transfer.item.notBundle);
    }
    if (raw is! Map || raw['format'] != format) {
      throw TransferFormatException(tr.transfer.item.notBundle);
    }
    final v = raw['version'];
    if (v is! int || v > version) {
      throw TransferFormatException(tr.transfer.item.newer);
    }

    return TransferBundle(
      createdAt: DateTime.tryParse('${raw['createdAt']}') ?? DateTime.now(),
      preferences: TransferPreferences.filter(raw['preferences']),
      xtream: [
        if (raw['xtream'] case final List list)
          for (final e in list)
            if (e is Map && XtreamAccount.fromJson(e['account']) != null)
              TransferredXtream(
                XtreamAccount.fromJson(e['account'])!,
                _text(e['password']),
              ),
      ],
      smb: [
        if (raw['smb'] case final List list)
          for (final e in list)
            if (e is Map && SmbShare.fromJson(e['share']) != null)
              TransferredSmb(
                SmbShare.fromJson(e['share'])!,
                _text(e['password']),
              ),
      ],
      tmdbKey: _text(raw['tmdbKey']),
      ai: _ai(raw['ai']),
      trackers: {
        if (raw['trackers'] case final Map map)
          for (final e in map.entries)
            if (e.key is String && e.value is Map && e.value['access'] is String)
              e.key as String: {
                for (final f in (e.value as Map).entries)
                  if (f.key is String) f.key as String: f.value,
              },
      },
      guides: _guides(raw['guides']),
    );
  }

  /// Only well-formed http(s) addresses, no repeats, at most [maxGuides]: a
  /// bundle is input, and an address is later fetched.
  static List<String> _guides(Object? raw) {
    if (raw is! List) return const [];
    final out = <String>[];
    for (final e in raw) {
      if (e is! String || e.length > 4096 || out.contains(e)) continue;
      final uri = Uri.tryParse(e);
      if (uri == null ||
          !(uri.isScheme('http') || uri.isScheme('https')) ||
          uri.host.isEmpty) {
        continue;
      }
      out.add(e);
      if (out.length == maxGuides) break;
    }
    return out;
  }

  static String? _text(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  static TransferredAi? _ai(Object? raw, {bool top = true}) {
    if (raw is! Map || raw['config'] is! Map) return null;
    final config = <String, String>{
      for (final e in (raw['config'] as Map).entries)
        if (e.key is String && e.value is String)
          e.key as String: e.value as String,
    };
    if (config.isEmpty) return null;
    // One level only: a provider inside 'more' has no 'more' of its own.
    final extra = top ? raw['more'] : null;
    final more = [
      if (extra is List)
        for (final e in extra.take(8)) ?_ai(e, top: false),
    ];
    return TransferredAi(config, _text(raw['key']), more: more);
  }
}

/// The settings-box keys a bundle may carry, and what each must be.
///
/// An allowlist rather than "whatever the sender had", so a bundle can never
/// write a key the receiver did not agree to move: not the Advanced sources
/// switch, not `onboardingSeen`, not any secret the box must never hold (§3).
/// The strings are the keys the controllers use; `transfer_test.dart` writes
/// through the real controllers and checks they come out the other end, so a
/// renamed key fails there instead of silently dropping out of transfers.
class TransferPreferences {
  const TransferPreferences._();

  // `playback.showStats` (#47) moves with the other playback choices: it is
  // a display preference, and holds nothing about any source.
  static const bools = {'subtitles.on', 'playback.showStats'};

  static const strings = {
    'playback.skipSeconds',
    'playback.audioLanguage',
    'subtitles.language',
    'subtitles.size',
    // A JSON list the hidden-words controller reads back itself.
    'iptv.hiddenWords',
  };

  static const stringMaps = {'plex.libraryMapping'};

  static Iterable<String> get keys => [...bools, ...strings, ...stringMaps];

  /// Longest single value accepted. The biggest real one is the library
  /// mapping, a few hundred bytes per Plex library.
  static const maxValueLength = 64 * 1024;

  /// [raw] cut down to allowlisted keys holding the right type.
  static Map<String, Object> filter(Object? raw) {
    if (raw is! Map) return {};
    final out = <String, Object>{};
    for (final e in raw.entries) {
      final key = e.key;
      final value = e.value;
      if (key is! String) continue;
      if (bools.contains(key) && value is bool) {
        out[key] = value;
      } else if (strings.contains(key) &&
          value is String &&
          value.length <= maxValueLength) {
        out[key] = value;
      } else if (stringMaps.contains(key) && value is Map) {
        final map = {
          for (final m in value.entries)
            if (m.key is String && m.value is String)
              m.key as String: m.value as String,
        };
        if (jsonEncode(map).length <= maxValueLength) out[key] = map;
      }
    }
    return out;
  }
}
