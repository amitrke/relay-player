import 'package:dio/dio.dart';
import '../../i18n/strings.g.dart';

/// What the panel says about the line itself.
class XtreamAccountInfo {
  const XtreamAccountInfo({
    required this.status,
    required this.isTrial,
    required this.maxConnections,
    required this.activeConnections,
    required this.expiresAt,
    required this.outputFormats,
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
  });

  final String streamId;
  final String name;
  final String categoryId;
  final String? logoUrl;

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
  }) : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              // Panels answer 200-with-junk more often than a clean status, so
              // parsing decides success rather than the status code alone.
              validateStatus: (code) => code != null && code < 500,
            ));

  /// Scheme and authority, no trailing slash — e.g. `http://panel.example:8080`.
  final String host;
  final String username;
  final String password;

  final Dio _dio;

  String get _api => '$host/player_api.php';

  Map<String, String> get _auth => {
        'username': username,
        'password': password,
      };

  /// One retry on a 5xx or timeout, then give up (§4).
  Future<Response<dynamic>> _get(Map<String, String> query) async {
    DioException? first;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await _dio.get<dynamic>(_api, queryParameters: query);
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
    return XtreamAccountInfo(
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

  static String? _asNonEmpty(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }
}
