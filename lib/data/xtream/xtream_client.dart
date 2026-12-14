import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import '../../i18n/strings.g.dart';
import 'address_family.dart';

/// What the panel says about the line itself.
class XtreamAccountInfo {
  const XtreamAccountInfo({
    required this.status,
    required this.isTrial,
    required this.maxConnections,
    required this.activeConnections,
    required this.expiresAt,
    required this.outputFormats,
    this.serverOffset,
  });

  final String status;
  final bool isTrial;

  /// §4: concurrent streams allowed, total. Phase 0 measured a real line at 1,
  /// which is the common case and constrains the player lifecycle.
  final int maxConnections;

  /// Worth surfacing: a crash can leave a connection held server-side until it
  /// times out, and the next launch then fails with no visible cause.
  final int activeConnections;

  final DateTime? expiresAt;
  final List<String> outputFormats;

  /// How far the panel's clock text runs ahead of UTC, from `server_info`
  /// (`time_now` read as if it were UTC, minus `timestamp_now`), rounded to
  /// the quarter hour. Catch-up addresses are written in the panel's own
  /// time (see [XtreamClient.catchUpUrl]); null when the panel does not say.
  final Duration? serverOffset;

  bool get isActive => status.toLowerCase() == 'active';

  /// The live format to ask for: HLS when the line allows it, MPEG-TS
  /// otherwise, including when the panel lists no formats at all.
  ///
  /// HLS since 2026-10-31 (architecture.md §10, "Live over HLS"). One `.ts`
  /// request is the whole channel on one connection, and on the TV emulator
  /// that connection ended every 80 to 90 s; reopening it at once stalled,
  /// because a one-connection line still counted the dropped one. HLS fetches
  /// the channel as a playlist of short segments, each its own request, so a
  /// cut connection costs one segment request rather than the stream.
  String get liveFormat => outputFormats.contains('m3u8') ? 'm3u8' : 'ts';
}

class XtreamCategory {
  const XtreamCategory({required this.id, required this.name});

  final String id;
  final String name;
}

class XtreamChannel {
  const XtreamChannel({
    required this.streamId,
    required this.name,
    required this.categoryId,
    this.logoUrl,
    this.epgChannelId,
    this.archiveDays = 0,
  });

  final String streamId;
  final String name;
  final String categoryId;
  final String? logoUrl;

  /// Days of catch-up the panel keeps for this channel (`tv_archive` and
  /// `tv_archive_duration`); 0 for none. 406 of 21,904 channels on the one
  /// panel measured, at 2 or 3 days (PHASE0_FINDINGS.md, Q8).
  final int archiveDays;

  /// Phase 0 found 91% of channels on a real panel had none, so the guide can
  /// never be linked for most of them. Nullable on purpose.
  final String? epgChannelId;
}

class XtreamVodItem {
  const XtreamVodItem({
    required this.streamId,
    required this.name,
    required this.containerExtension,
    this.posterUrl,
    this.year,
    this.addedAt,
  });

  final String streamId;
  final String name;

  /// Panels disagree — mkv is as common as mp4 — and the extension is part of
  /// the URL, so guessing one would break half a catalogue.
  final String containerExtension;

  final String? posterUrl;
  final int? year;
  final DateTime? addedAt;
}

class XtreamSeriesItem {
  const XtreamSeriesItem({
    required this.seriesId,
    required this.name,
    this.posterUrl,
    this.year,
    this.plot,
    this.addedAt,
  });

  final String seriesId;
  final String name;
  final String? posterUrl;
  final int? year;
  final String? plot;

  /// From `last_modified`: panels give series no added date. See
  /// [CatalogItem.addedAt].
  final DateTime? addedAt;
}

class XtreamSeason {
  const XtreamSeason({required this.number, required this.episodes});

  final int number;
  final List<XtreamEpisode> episodes;
}

class XtreamEpisode {
  const XtreamEpisode({
    required this.id,
    required this.title,
    required this.containerExtension,
    this.episodeNumber,
  });

  final String id;
  final String title;
  final String containerExtension;
  final int? episodeNumber;
}

/// One airing from the panel's own guide (`get_short_epg`), times in UTC.
class XtreamProgramme {
  const XtreamProgramme({
    required this.title,
    required this.start,
    required this.stop,
    this.description,
    this.hasArchive = false,
  });

  final String title;
  final DateTime start;
  final DateTime stop;
  final String? description;

  /// The panel says this airing can be played back (`has_archive`). Only
  /// `get_simple_data_table` sends it; `get_short_epg` does not.
  final bool hasArchive;

  Duration get length => stop.difference(start);
}

/// Reads a `get_short_epg` answer: `{"epg_listings": [...]}`.
///
/// Measured 2026-12-08 on a trial line whose panel carries a guide
/// (PHASE0_FINDINGS.md, "A panel with its own guide"):
///
/// - **Times come from `start_timestamp` / `stop_timestamp`**, Unix seconds.
///   The `start` and `end` text beside them is in the *server's* time zone
///   with no offset written; that panel happened to run on UTC, so the two
///   agreed there and would not on a panel in another zone. An entry with no
///   usable timestamps is dropped rather than guessed.
/// - **`title` and `description` are base64.** Some panels are said to send
///   plain text, so a value that does not decode to UTF-8 is used as it is.
/// - A channel with no guide answers `{"epg_listings": []}`, and a stream id
///   the panel does not know answered 403, which `_get` lets through as a
///   non-map body. Both read as an empty list: no guide is a normal state
///   (§5), never an error.
///
/// Placeholder titles ("No Game Today") are kept here and left to the caller
/// to drop ([isPlaceholderTitle]): what counts as filler is a display rule,
/// not a parsing one. Sorted by start.
List<XtreamProgramme> parseShortEpg(Object? data) {
  if (data is! Map) return const [];
  final listings = data['epg_listings'];
  if (listings is! List) return const [];
  final out = <XtreamProgramme>[];
  for (final e in listings) {
    if (e is! Map) continue;
    final start = XtreamClient._epochSeconds(e['start_timestamp']);
    final stop = XtreamClient._epochSeconds(
      e['stop_timestamp'] ?? e['end_timestamp'],
    );
    if (start == null || stop == null || !stop.isAfter(start)) continue;
    final title = _maybeBase64(e['title']).trim();
    if (title.isEmpty) continue;
    final description = _maybeBase64(e['description']).trim();
    out.add(XtreamProgramme(
      title: title,
      start: start,
      stop: stop,
      description: description.isEmpty ? null : description,
      hasArchive: '${e['has_archive']}' == '1',
    ));
  }
  out.sort((a, b) => a.start.compareTo(b.start));
  return out;
}

/// [XtreamAccountInfo.serverOffset] from `time_now` (text in the panel's own
/// zone, no offset written) and `timestamp_now` (Unix seconds). Rounded to 15
/// minutes, since the two are read a moment apart and no zone is finer.
/// Measured on one panel only, whose zone was UTC (offset zero): a panel in
/// another zone is the case this exists for and has not been seen.
Duration? serverClockOffset(Object? timeNow, Object? timestampNow) {
  final text = timeNow?.toString().trim() ?? '';
  final epoch = int.tryParse(timestampNow?.toString().trim() ?? '');
  final local = DateTime.tryParse('${text.replaceFirst(' ', 'T')}Z');
  if (local == null || epoch == null || epoch <= 0) return null;
  final diff = local.difference(
    DateTime.fromMillisecondsSinceEpoch(epoch * 1000, isUtc: true),
  );
  final quarters = (diff.inSeconds / 900).round();
  if (quarters.abs() > 14 * 4) return null; // no zone is further than 14 h
  return Duration(minutes: quarters * 15);
}

final _base64Shape = RegExp(r'^[A-Za-z0-9+/]+={0,2}$');
final _control = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]');

String _maybeBase64(Object? value) {
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty) return '';
  // A short plain word like "News" is valid base64 too and decodes to junk,
  // so a decode is accepted only if it is well-formed UTF-8 with no control
  // characters in it. Not proof, but junk rarely passes both.
  if (text.length % 4 != 0 || !_base64Shape.hasMatch(text)) return text;
  try {
    final decoded = utf8.decode(base64.decode(text));
    return _control.hasMatch(decoded) ? text : decoded;
  } on FormatException {
    return text;
  }
}

class XtreamException implements Exception {
  const XtreamException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Client for an Xtream Codes panel (§4).
///
/// Only reachable through the Advanced Sources gate (§8). Two Phase 0 findings
/// shape it:
///
/// - **Never call the unfiltered stream endpoints.** `get_vod_streams` measured
///   26.2 MB / 69,397 items on a real panel. §4.1's design is to fetch
///   categories, let the user pick, then fetch per category — so the bulk is
///   never transferred at all. This class deliberately exposes no "fetch
///   everything" method.
/// - **Panels are flaky.** §4 asks for timeouts and retry-once-on-5xx.
class XtreamClient {
  XtreamClient({
    required this.host,
    required this.username,
    required this.password,
    Dio? dio,
    Dio Function(InternetAddressType)? dioOver,
  }) : _dio = dio ?? Dio(_options()),
       // An injected client is the whole network in a test, so it gets no
       // real one to fall back to unless the test supplies that too.
       _dioOver =
           dioOver ??
           (dio == null
               ? (family) => dioOverFamily(family, _options())
               : null);

  static BaseOptions _options() => BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
    // Panels answer 200-with-junk more often than a clean status, so
    // parsing decides success rather than the status code alone.
    validateStatus: (code) => code != null && code < 500,
  );

  /// Scheme and authority, no trailing slash — e.g. `http://panel.example:8080`.
  final String host;
  final String username;
  final String password;

  final Dio _dio;
  final Dio Function(InternetAddressType)? _dioOver;

  /// The address family each panel answered over, where the default one did
  /// not. Static because clients are made per use, and this is a fact about
  /// the host: without it every new client would be refused once first.
  static final _familyFor = <String, InternetAddressType>{};

  String get _api => '$host/player_api.php';

  Map<String, String> get _auth => {
        'username': username,
        'password': password,
      };

  /// Every answer from `player_api.php` is a JSON object or list. Anything
  /// else is a refusal or a page from something in front of the panel, and may
  /// come from the address family alone (see [dioOverFamily]), so each is
  /// tried before the answer is believed. A panel that answers properly never
  /// reaches the second half.
  Future<Response<dynamic>> _get(Map<String, String> query) async {
    final over = _dioOver;
    final known = _familyFor[host];
    final response = await _send(
      known != null && over != null ? over(known) : _dio,
      query,
    );
    if (over == null || _isPanelAnswer(response)) return response;

    for (final family in const [
      InternetAddressType.IPv6,
      InternetAddressType.IPv4,
    ]) {
      try {
        final other = await _send(over(family), query);
        if (_isPanelAnswer(other)) {
          _familyFor[host] = family;
          return other;
        }
      } on XtreamException {
        // A name with no address of this family, or no route over it. The
        // first answer says more than this failure does.
      }
    }
    return response;
  }

  static bool _isPanelAnswer(Response<dynamic> response) =>
      response.data is Map || response.data is List;

  /// One retry on a 5xx or timeout, then give up (§4).
  Future<Response<dynamic>> _send(Dio dio, Map<String, String> query) async {
    DioException? first;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await dio.get<dynamic>(_api, queryParameters: query);
        if (response.statusCode != null && response.statusCode! >= 500) {
          if (attempt == 0) continue;
          throw XtreamException(
            tr.xtream.errors.status(code: response.statusCode!),
          );
        }
        return response;
      } on DioException catch (e) {
        first ??= e;
        if (attempt == 1) {
          throw XtreamException(_describe(first));
        }
      }
    }
    throw XtreamException(_describe(first!));
  }

  static String _describe(DioException e) => switch (e.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.receiveTimeout =>
          tr.xtream.errors.timeout,
        DioExceptionType.connectionError => tr.xtream.errors.unreachable,
        _ => tr.xtream.errors.other(type: e.type.name),
      };

  /// Authenticates and returns the line's own description of itself.
  Future<XtreamAccountInfo> authenticate() async {
    final response = await _get(_auth);
    final data = response.data;
    if (data is! Map) {
      throw XtreamException(tr.xtream.errors.notXtream);
    }

    final user = data['user_info'];
    if (user is! Map) {
      throw XtreamException(tr.xtream.errors.rejected);
    }
    if (_asInt(user['auth']) == 0) {
      throw XtreamException(tr.xtream.errors.wrongLogin);
    }

    final expiry = _asInt(user['exp_date']);
    final server = data['server_info'];
    return XtreamAccountInfo(
      serverOffset: server is Map
          ? serverClockOffset(server['time_now'], server['timestamp_now'])
          : null,
      status: '${user['status'] ?? ''}',
      isTrial: _asInt(user['is_trial']) == 1,
      maxConnections: _asInt(user['max_connections']) ?? 1,
      activeConnections: _asInt(user['active_cons']) ?? 0,
      expiresAt: expiry == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(expiry * 1000),
      outputFormats: [
        for (final f in (user['allowed_output_formats'] as List? ?? const []))
          '$f',
      ],
    );
  }

  Future<List<XtreamCategory>> liveCategories() async {
    final response = await _get({..._auth, 'action': 'get_live_categories'});
    final data = response.data;
    if (data is! List) return const [];
    return [
      for (final entry in data)
        if (entry is Map)
          XtreamCategory(
            id: '${entry['category_id']}',
            name: '${entry['category_name'] ?? tr.xtream.errors.unnamed}',
          ),
    ];
  }

  /// Channels in one category.
  ///
  /// [categoryId] is required rather than optional — §4.1's whole design is that
  /// the unfiltered call is never made, and an optional parameter is an
  /// invitation to forget.
  Future<List<XtreamChannel>> liveStreams(String categoryId) async {
    final response = await _get({
      ..._auth,
      'action': 'get_live_streams',
      'category_id': categoryId,
    });
    final data = response.data;
    if (data is! List) return const [];
    return [
      for (final entry in data)
        if (entry is Map)
          XtreamChannel(
            streamId: '${entry['stream_id']}',
            name: '${entry['name'] ?? tr.xtream.errors.unnamed}',
            categoryId: '${entry['category_id'] ?? categoryId}',
            logoUrl: _asNonEmpty(entry['stream_icon']),
            epgChannelId: _asNonEmpty(entry['epg_channel_id']),
            archiveDays: _archiveDays(entry),
          ),
    ];
  }

  /// Every live channel the line has, in one call.
  ///
  /// **The one exception to the rule above, made 2026-11-28 (#48).** Searching
  /// channels by name across every category cannot be done from the
  /// categories alone, and one call per category is hundreds of requests to
  /// a panel that may allow one connection (§4). So this is made, and only
  /// made, when the person switches the category picker's search to
  /// Channels: never in setup, never for Live TV, never in the background.
  /// Phase 0 measured it at 5.3 MB for 15,951 channels; the picker says so
  /// while it loads, and drops the list when it closes (§4.1).
  Future<List<XtreamChannel>> allLiveStreams() async {
    final response = await _get({..._auth, 'action': 'get_live_streams'});
    final data = response.data;
    if (data is! List) return const [];
    return [
      for (final entry in data)
        if (entry is Map)
          XtreamChannel(
            streamId: '${entry['stream_id']}',
            name: '${entry['name'] ?? tr.xtream.errors.unnamed}',
            categoryId: '${entry['category_id'] ?? ''}',
            logoUrl: _asNonEmpty(entry['stream_icon']),
            epgChannelId: _asNonEmpty(entry['epg_channel_id']),
            archiveDays: _archiveDays(entry),
          ),
    ];
  }

  Future<List<XtreamCategory>> vodCategories() =>
      _categories('get_vod_categories');

  Future<List<XtreamCategory>> seriesCategories() =>
      _categories('get_series_categories');

  Future<List<XtreamCategory>> _categories(String action) async {
    final response = await _get({..._auth, 'action': action});
    final data = response.data;
    if (data is! List) return const [];
    return [
      for (final entry in data)
        if (entry is Map)
          XtreamCategory(
            id: '${entry['category_id']}',
            name: '${entry['category_name'] ?? tr.xtream.errors.unnamed}',
          ),
    ];
  }

  /// VOD in one category. Required id, for the same reason as [liveStreams] —
  /// the unfiltered call measured 26.2 MB across 69,397 items in Phase 0.
  Future<List<XtreamVodItem>> vodStreams(String categoryId) async {
    final response = await _get({
      ..._auth,
      'action': 'get_vod_streams',
      'category_id': categoryId,
    });
    final data = response.data;
    if (data is! List) return const [];
    return [
      for (final entry in data)
        if (entry is Map)
          XtreamVodItem(
            streamId: '${entry['stream_id']}',
            name: '${entry['name'] ?? tr.xtream.errors.unnamed}',
            posterUrl: _asNonEmpty(entry['stream_icon']),
            year: _year(entry['year'] ?? entry['releaseDate']),
            addedAt: _epochSeconds(entry['added']),
            // §4 builds VOD URLs with this extension, and panels vary — mkv is
            // as common as mp4, so guessing one would break half a catalogue.
            containerExtension:
                _asNonEmpty(entry['container_extension']) ?? 'mp4',
          ),
    ];
  }

  Future<List<XtreamSeriesItem>> series(String categoryId) async {
    final response = await _get({
      ..._auth,
      'action': 'get_series',
      'category_id': categoryId,
    });
    final data = response.data;
    if (data is! List) return const [];
    return [
      for (final entry in data)
        if (entry is Map)
          XtreamSeriesItem(
            seriesId: '${entry['series_id']}',
            name: '${entry['name'] ?? tr.xtream.errors.unnamed}',
            posterUrl: _asNonEmpty(entry['cover']),
            year: _year(entry['year'] ?? entry['releaseDate']),
            plot: _asNonEmpty(entry['plot']),
            addedAt: _epochSeconds(entry['last_modified']),
          ),
    ];
  }

  /// Seasons and episodes for one series.
  ///
  /// `get_series_info` returns episodes keyed by season number in an object,
  /// not a list, and panels disagree about whether those keys are strings or
  /// ints — so this reads the map defensively rather than assuming a shape.
  Future<List<XtreamSeason>> seriesInfo(String seriesId) async {
    final response = await _get({
      ..._auth,
      'action': 'get_series_info',
      'series_id': seriesId,
    });
    final data = response.data;
    if (data is! Map) return const [];
    final episodes = data['episodes'];
    if (episodes is! Map) return const [];

    final seasons = <XtreamSeason>[];
    for (final entry in episodes.entries) {
      final number = int.tryParse('${entry.key}');
      final list = entry.value;
      if (list is! List) continue;
      seasons.add(XtreamSeason(
        number: number ?? 0,
        episodes: [
          for (final e in list)
            if (e is Map)
              XtreamEpisode(
                id: '${e['id']}',
                title: '${e['title'] ?? tr.xtream.errors.episode}',
                episodeNumber: _asInt(e['episode_num']),
                containerExtension:
                    _asNonEmpty(e['container_extension']) ?? 'mp4',
              ),
        ],
      ));
    }
    seasons.sort((a, b) => a.number.compareTo(b.number));
    return seasons;
  }

  /// What is on one live channel now and next, from the panel's own guide.
  ///
  /// Most panels have none (§5: Phase 0's line answered empty for every
  /// channel), so an empty list is the expected answer, not a failure. One
  /// call per channel, by stream id, so there is no matching to get wrong:
  /// unlike a guide the person adds (§21.6), this cannot put a show under the
  /// wrong channel. [limit] counts from the programme on now.
  Future<List<XtreamProgramme>> shortEpg(String streamId, {int limit = 3}) async {
    final response = await _get({
      ..._auth,
      'action': 'get_short_epg',
      'stream_id': streamId,
      'limit': '$limit',
    });
    return parseShortEpg(response.data);
  }

  /// One channel's whole guide as the panel holds it, past and future, with
  /// which airings can be played back. Larger than [shortEpg]: measured at
  /// 406 listings, 188 KB in 0.44 s for one channel (13 days), so it is asked
  /// for one channel the person opened, never for a list.
  Future<List<XtreamProgramme>> fullEpg(String streamId) async {
    final response = await _get({
      ..._auth,
      'action': 'get_simple_data_table',
      'stream_id': streamId,
    });
    return parseShortEpg(response.data);
  }

  /// §4: stream URLs are built client-side, never returned by the API.
  ///
  /// Phase 0 found these 302-redirect to a different host with a tokenised
  /// path, so whatever plays this must follow redirects — libmpv does by
  /// default. The redirect target is often cleartext HTTP even when the panel
  /// is not, which is the §11 iOS ATS problem.
  String liveStreamUrl(String streamId, {String ext = 'ts'}) =>
      '$host/live/$username/$password/$streamId.$ext';

  String vodStreamUrl(String streamId, String ext) =>
      '$host/movie/$username/$password/$streamId.$ext';

  String seriesStreamUrl(String episodeId, String ext) =>
      '$host/series/$username/$password/$episodeId.$ext';

  /// A past airing, from the panel's catch-up (`/timeshift/`).
  ///
  /// Measured 2026-12-08 on one panel: this path as `.ts` and as `.m3u8`, and
  /// `streaming/timeshift.php`, all played once the line's one connection was
  /// free, and all three answered 403 while another stream held it, as a live
  /// channel did too. The start is written `YYYY-MM-DD:HH-MM` in the panel's
  /// own time, which is the usual Xtream convention; that panel ran on UTC, so
  /// it could not show whether [serverOffset] is applied right. Without one,
  /// UTC is assumed.
  String catchUpUrl(
    String streamId, {
    required DateTime start,
    required Duration length,
    Duration? serverOffset,
    String ext = 'ts',
  }) {
    final at = start.toUtc().add(serverOffset ?? Duration.zero);
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp = '${at.year}-${two(at.month)}-${two(at.day)}:'
        '${two(at.hour)}-${two(at.minute)}';
    final minutes = length.inMinutes < 1 ? 1 : length.inMinutes;
    return '$host/timeshift/$username/$password/$minutes/$stamp/$streamId.$ext';
  }

  static int? _asInt(Object? value) => switch (value) {
        final int v => v,
        final String v => int.tryParse(v),
        _ => null,
      };

  /// Panels put a bare year in one field and a full date in another, so take
  /// the first four digits of whatever arrived.
  static int? _year(Object? value) {
    final text = value?.toString() ?? '';
    final match = RegExp(r'(19|20)\d{2}').firstMatch(text);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  /// Unix seconds, which panels send as a string or a number depending on the
  /// panel. Zero and junk are treated as absent rather than as 1970.
  static DateTime? _epochSeconds(Object? value) {
    final seconds = int.tryParse(value?.toString().trim() ?? '');
    if (seconds == null || seconds <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
  }

  static int _archiveDays(Map<dynamic, dynamic> entry) {
    if (_asInt(entry['tv_archive']) != 1) return 0;
    final days = _asInt(entry['tv_archive_duration']) ?? 0;
    // Archive with no stated length: the panel keeps something, so say a day
    // rather than nothing; the listing's own has_archive decides per airing.
    return days > 0 ? days : 1;
  }

  static String? _asNonEmpty(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }
}
