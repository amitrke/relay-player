import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/redact.dart';
import '../../core/theme/relay_widgets.dart';
import '../../domain/models/media_server.dart';
import '../../data/local/history_store.dart';
import '../../data/guide/guide_now.dart';
import '../../data/guide/xmltv_guide.dart' show isPlaceholderTitle;
import '../../data/xtream/xtream_account_store.dart';
import '../../data/xtream/xtream_client.dart' show XtreamProgramme;
import '../advanced_sources/xtream_controller.dart';
import '../../data/filesystem/loopback_bridge.dart';
import '../../data/filesystem/saf_folder_source.dart';
import '../local_network/local_network_tab.dart';
import '../local_network/smb_controller.dart';
import '../../data/downloads/offline_watch_queue.dart';
import '../downloads/downloads_controller.dart';
import '../downloads/offline_sync.dart';
import '../favorites_history/history_controller.dart';
import '../favorites_history/resume_entries.dart';
import 'engine/playback_engine.dart';
import 'playback_stats.dart';
import 'playback_focus.dart';
import 'playback_prefs.dart';
import 'player_controls.dart';
import 'up_next.dart';
import '../../i18n/strings.g.dart';
import '../accounts/media_servers.dart';
import '../trackers/trackers_controller.dart';

/// The programme on now and the next one, at [at], from a panel's guide.
///
/// Placeholders ("No Game Today", [isPlaceholderTitle]) are never shown: one
/// on now leaves now empty rather than claiming the channel is showing it.
/// Null when there is nothing worth a line.
GuideNowNext? guideNowNextOf(List<XtreamProgramme> list, DateTime at) {
  GuideNow? now;
  GuideNow? next;
  for (final p in list) {
    if (!p.stop.isAfter(at) || isPlaceholderTitle(p.title)) continue;
    final g = GuideNow(title: p.title, start: p.start, stop: p.stop);
    if (!p.start.isAfter(at)) {
      now ??= g;
    } else {
      next ??= g;
    }
  }
  return now == null && next == null ? null : GuideNowNext(now: now, next: next);
}

/// Which §4 stream path a panel item uses — live, movie, or series.
enum XtreamStreamKind { live, vod, episode }

/// What the player was asked to play, once resolved.
class _Playable {
  const _Playable({
    required this.url,
    required this.title,
    required this.live,
    this.posterRef,
    this.historyKind,
    this.historyId,
    this.resumeFrom,
    this.episode,
    this.savedCopy = false,
    this.item,
    this.guide,
  });

  final String url;
  final String title;
  final bool live;

  /// Artwork as history will store it: an absolute URL for a panel, and the
  /// unsigned path for Plex (§3 — the signed form carries `X-Plex-Token`).
  /// Nothing else reads this; it exists to reach [HistoryItem.poster].
  final String? posterRef;

  /// Null for live, which has no position worth remembering.
  final PlaybackKind? historyKind;
  final String? historyId;

  /// Where the *source* thinks the user got to. Plex knows this server-side,
  /// so its answer beats ours — the user may have watched on another client.
  final Duration? resumeFrom;

  /// Plex only; see [HistoryItem.episode].
  final bool? episode;

  /// Playing a file saved on this device (§18.4). Its progress is queued for
  /// Plex when Plex cannot be told (§18.6).
  final bool savedCopy;

  /// The server's own record of the title, for working out what comes after
  /// it (§12.5). Null for anything not from a media server, and for a saved
  /// copy played while the server could not be asked.
  final MediaItem? item;

  /// Live from a panel only: asks the panel's own guide what is on this
  /// channel (see [_PlayerScreenState._refreshGuide]). A closure so the
  /// client, which holds the line's password, stays out of the state.
  final Future<List<XtreamProgramme>> Function()? guide;
}

/// Playback surface (§6, §10).
///
/// Phase 0 burned two probe bugs on false positives here, and both lessons are
/// built in: `player.open()` returning proves nothing (the error arrives later
/// on a separate stream), and `videoParams` arriving only means libmpv parsed a
/// header — it fires even when decoding then stalls on a black screen.
///
/// So this screen never shows "playing" off either signal. It waits for the
/// position to actually advance, and if nothing moves before [_stallTimeout] it
/// says so plainly rather than spinning forever.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen.plex({
    super.key,
    required String this.serverId,
    required String this.ratingKey,
    this.fromStart = false,
    this.trailer = false,
  })  : accountId = null,
        streamId = null,
        kind = XtreamStreamKind.live,
        assetId = null,
        safUri = null,
        safName = null,
        safSize = 0,
        smbShareId = null,
        smbPath = null,
        liveName = null,
        catchUp = null;

  /// A live channel is addressed by account and stream id, never by URL.
  ///
  /// §4 builds live URLs as `{host}/live/{username}/{password}/{id}.ts`, so the
  /// URL contains the line's password in plain text. Putting it in a route would
  /// write a credential into navigation state and anything that logs it.
  const PlayerScreen.live({
    super.key,
    required String this.accountId,
    required String this.streamId,
    this.liveName,
  })  : serverId = null,
        ratingKey = null,
        fromStart = false,
        trailer = false,
        kind = XtreamStreamKind.live,
        assetId = null,
        safUri = null,
        safName = null,
        safSize = 0,
        smbShareId = null,
        smbPath = null,
        catchUp = null;

  /// A past airing from the panel's catch-up (architecture.md §5, 2026-12-08),
  /// addressed like a live channel by account and stream id, plus when it
  /// started and how long it ran. Not live: it has an end, and libmpv may be
  /// able to seek in it, so it gets the seek bar if a duration arrives. No
  /// history: the panel keeps an airing for only a few days, so a resume
  /// point would soon point at nothing.
  const PlayerScreen.catchUp({
    super.key,
    required String this.accountId,
    required String this.streamId,
    required ({DateTime start, Duration length}) this.catchUp,
    String? title,
  })  : liveName = title,
        serverId = null,
        ratingKey = null,
        fromStart = false,
        trailer = false,
        kind = XtreamStreamKind.live,
        assetId = null,
        safUri = null,
        safName = null,
        safSize = 0,
        smbShareId = null,
        smbPath = null;

  /// Panel VOD. [streamId] carries the container extension (`1234.mkv`) because
  /// §4 puts it in the URL and the panel does not hand it back later.
  const PlayerScreen.vod({
    super.key,
    required String this.accountId,
    required String this.streamId,
  })  : serverId = null,
        ratingKey = null,
        fromStart = false,
        trailer = false,
        kind = XtreamStreamKind.vod,
        assetId = null,
        safUri = null,
        safName = null,
        safSize = 0,
        smbShareId = null,
        smbPath = null,
        liveName = null,
        catchUp = null;

  /// A panel series episode. §4 streams these from `/series/...`, a different
  /// path from films, so the two cannot share one route.
  const PlayerScreen.episode({
    super.key,
    required String this.accountId,
    required String this.streamId,
  })  : serverId = null,
        ratingKey = null,
        fromStart = false,
        trailer = false,
        kind = XtreamStreamKind.episode,
        assetId = null,
        safUri = null,
        safName = null,
        safSize = 0,
        smbShareId = null,
        smbPath = null,
        liveName = null,
        catchUp = null;

  /// A video on this device, addressed by its MediaStore id.
  ///
  /// The id is resolved to a path at play time rather than stored: MediaStore
  /// hands back an id, not a path, and the file may not be materialised locally
  /// until it is asked for.
  const PlayerScreen.device({super.key, required String this.assetId})
      : serverId = null,
        ratingKey = null,
        fromStart = false,
        trailer = false,
        accountId = null,
        streamId = null,
        safUri = null,
        safName = null,
        safSize = 0,
        smbShareId = null,
        smbPath = null,
        kind = XtreamStreamKind.live,
        liveName = null,
        catchUp = null;

  /// A file inside a folder the user granted through SAF.
  /// A file on a network share. Like live TV, addressed by id and path rather
  /// than by anything containing the credential.
  const PlayerScreen.smb({
    super.key,
    required String this.smbShareId,
    required String this.smbPath,
  })  : serverId = null,
        ratingKey = null,
        fromStart = false,
        trailer = false,
        accountId = null,
        streamId = null,
        assetId = null,
        safUri = null,
        safName = null,
        safSize = 0,
        kind = XtreamStreamKind.live,
        liveName = null,
        catchUp = null;

  const PlayerScreen.saf({
    super.key,
    required String this.safUri,
    String? name,
    int size = 0,
  })  : safName = name,
        safSize = size,
        smbShareId = null,
        smbPath = null,
        serverId = null,
        ratingKey = null,
        fromStart = false,
        trailer = false,
        accountId = null,
        streamId = null,
        assetId = null,
        kind = XtreamStreamKind.live,
        liveName = null,
        catchUp = null;

  final String? serverId;
  final String? ratingKey;

  /// Ignore any saved position and play from 0:00: the film page's *Play from
  /// start* (§12 screen 5). Only a Plex-style server title offers it.
  final bool fromStart;

  /// A trailer from the title's page: [ratingKey] is the trailer's own id.
  /// It plays from the start and leaves no trace: no history, no resume
  /// point, nothing reported to the server or the trackers, no up next. A
  /// trailer in Continue watching, or "watched" on the server, would be
  /// noise the person never asked for.
  final bool trailer;
  final String? accountId;
  final String? streamId;
  final String? assetId;

  /// A `content://` URI from a SAF-granted folder.
  final String? safUri;
  final String? safName;

  /// Known up front from the directory listing, and required: the bridge has to
  /// answer `Content-Length` and ranges before anything is read.
  final int safSize;

  /// A file on a configured SMB share, addressed by share id and path.
  final String? smbShareId;
  final String? smbPath;

  final XtreamStreamKind kind;

  /// A live channel's name, for one opened from outside the chosen
  /// categories: the channel picker's play button (#48), where the channel
  /// may not be kept yet and so is not in the list the title is read from.
  final String? liveName;

  /// Set for [PlayerScreen.catchUp] only: the airing to play back.
  final ({DateTime start, Duration length})? catchUp;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  /// §10 picked 10s to tell a working channel from a dead one — a real stream
  /// reached first frame in ~1.8s, so this has ample headroom. It matters more
  /// for live than for Plex: with `max_connections: 1` a channel that never
  /// yields a frame must *release* the connection or it burns the only slot.
  static const _stallTimeout = Duration(seconds: 15);

  /// How long a live picture may sit still before it is treated as frozen. The
  /// position clock is the signal for the same reason it is at startup: a frozen
  /// frame still has a playing mpv behind it, so no error ever arrives.
  static const _freezeTimeout = Duration(seconds: 10);

  /// Consecutive reconnects before giving up and showing the error. Each waits
  /// longer than the last (2s, 4s, 6s), so a panel that is briefly overloaded
  /// gets room without a dead channel spinning forever.
  static const _maxReconnects = 3;

  /// Playing this long after a reconnect counts it as having worked, so a
  /// channel that drops once an hour never exhausts its budget.
  static const _stableAfter = Duration(seconds: 30);

  /// Player routes that had to fall back to compatible output this session, so
  /// opening the same title again goes straight there instead of failing over
  /// a second time. Memory only: a TV update can bring the decoder it lacked.
  static final _compatibleRoutes = <String>{};

  /// Created once the route is known (see [didChangeDependencies]), because a
  /// route that already fell back this session starts on the compatible path.
  /// Everything below the seam is the engine's (§10.2).
  late final PlaybackEngine _engine;
  bool _engineReady = false;

  /// Every player is a route (app_router.dart), and the location is what is
  /// pushed again to reopen it.
  String get _route => GoRouterState.of(context).uri.toString();
  bool _fellBack = false;

  final _subs = <StreamSubscription<dynamic>>[];
  Timer? _stallTimer;
  Timer? _freezeWatch;
  Timer? _reconnectTimer;
  DateTime _lastAdvance = DateTime.now();
  DateTime _playingSince = DateTime.now();
  Duration _lastPosition = Duration.zero;
  int _reconnects = 0;

  /// The one retry a live channel's first open gets has been spent.
  bool _openRetried = false;

  String? _title;
  String? _error;
  bool _started = false;
  bool _live = false;

  /// What is on now and next, from the panel's own guide; null when it has
  /// none for this channel, which is the usual case (§5).
  GuideNowNext? _guide;
  Timer? _guideTimer;

  /// A live stream stopped because the app was hidden or lost audio focus
  /// (§10). Shown as its own state with *Rejoin*, not as an error: nothing
  /// failed, the connection was handed back on purpose.
  bool _released = false;

  /// Whether the Playback and Subtitles preferences have been applied to the
  /// file now open. Once only: after that the track is the viewer's to change
  /// in the picker, and re-applying on a later track event would undo them.
  bool _tracksApplied = false;

  late final PlaybackFocusPolicy _focus = PlaybackFocusPolicy(
    transport: _engine,
    isLive: () => _live,
    releaseLive: _releaseLive,
  );
  AudioFocusBinding? _audioFocus;
  AppLifecycleListener? _lifecycle;

  _Playable? _playable;
  Timer? _progressTimer;

  // Captured while the widget is alive. `dispose` still needs to write the
  // final position, and reading a Riverpod ref during disposal throws — so the
  // last write would be the one that crashes rather than the one that saves.
  HistoryController? _history;
  MediaServer? _plexService;
  OfflineWatchQueue? _offlineQueue;

  /// For watch trackers (§19). Captured, like [_history], for `dispose`.
  TrackersController? _trackers;
  bool _trackedFinish = false;

  /// For refreshing Plex's On Deck once playback ends. Captured for the same
  /// reason as [_history]: `ref` is unusable in `dispose`.
  ProviderContainer? _container;

  /// The episode after this one, asked for as soon as the title resolves so
  /// the card is ready the moment the file ends (§12.5). Null when this is
  /// not a server episode: a film, a panel item, a local or SMB file.
  Future<MediaItem?>? _nextEpisode;

  /// The file played through to its end and its final position has been
  /// reported. Keeps `dispose` from reporting `stopped` a second time, which
  /// on Jellyfin and Emby would open a new playback session just to close it.
  bool _ended = false;

  /// What the Up next card is offering, while it is up.
  MediaItem? _upNext;

  /// Torn down with the player. Left running it would keep a port open and hold
  /// the SAF read handle for a file nobody is watching.
  LoopbackBridge? _bridge;

  /// Plex asks for roughly this cadence, and it doubles as how often local
  /// history is written — often enough that a crash loses seconds, rare enough
  /// that it is not a write per frame.
  static const _progressInterval = Duration(seconds: 10);

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_engineReady) return;
    _engineReady = true;
    // Not in initState: the route is an inherited lookup, unavailable there.
    _engine = ref.read(playbackEngineFactoryProvider)(
      _compatibleRoutes.contains(_route)
          ? EngineOutput.compatible
          : EngineOutput.fast,
    );
    // The engine says which errors are fatal: media_kit forwards mpv *log
    // lines*, and some of them mean mpv carried on without something.
    _subs.add(_engine.errorStream.listen(_onEngineError));
    _subs.add(_engine.positionStream.listen(_onPosition));
    _subs.add(_engine.tracksStream.listen(_onTracks));
    _subs.add(_engine.completedStream.listen((_) => unawaited(_onCompleted())));
    // Focus is asked for whenever playback starts, not once: after a permanent
    // loss, pressing play is the viewer taking it back from the other app.
    _subs.add(_engine.playingStream.listen((playing) {
      if (playing) unawaited(_audioFocus?.request());
    }));
    // `hidden`, not `inactive`: pulling down the notification shade is
    // inactive, and must not stop a film (§10).
    _lifecycle = AppLifecycleListener(
      onHide: () => _focus.handle(FocusEvent.hidden),
    );
    unawaited(_attachAudioFocus());
    unawaited(_load());
  }

  Future<void> _attachAudioFocus() async {
    final binding = await AudioFocusBinding.attach(_focus.handle);
    if (!mounted) {
      unawaited(binding?.dispose());
      return;
    }
    _audioFocus = binding;
    if (_engine.playing) unawaited(binding?.request());
  }

  void _onTracks(TrackList tracks) {
    if (_tracksApplied || !mounted) return;
    // Engines can report an empty list before the file is parsed; wait for a
    // real audio track so there is something to choose between.
    if (tracks.audio.isEmpty) return;
    _tracksApplied = true;
    final choice = chooseTracks(tracks, ref.read(playbackPrefsProvider));
    if (choice.audio case final audio?) unawaited(_engine.setAudioTrack(audio));
    unawaited(_engine.setSubtitleTrack(choice.subtitle));
  }

  /// Now and next for a live channel, from the panel's own guide
  /// (architecture.md §5, "A panel with its own guide", 2026-12-08).
  ///
  /// **Few calls, on purpose.** One when the channel opens, then one when the
  /// programme on now ends, and none while the stream is released. A line
  /// allows few connections (§4), and whether a guide call counts against
  /// them on a panel that enforces its limit is not known: on the one panel
  /// measured, calls made during playback did not disturb the stream, but
  /// that panel let a second stream open too, so the test proves nothing
  /// either way (PHASE0_FINDINGS.md). An empty answer ends the asking for this
  /// channel, since a panel with no guide will not grow one mid-programme.
  ///
  /// **Silent.** Any failure leaves the title bar as it always was: the guide
  /// is extra, and playback must never show an error for it.
  Future<void> _refreshGuide() async {
    _guideTimer?.cancel();
    final fetch = _playable?.guide;
    if (fetch == null || _released) return;
    List<XtreamProgramme> list;
    try {
      list = await fetch().timeout(const Duration(seconds: 10));
    } catch (_) {
      return;
    }
    if (!mounted || _released) return;
    final at = DateTime.now().toUtc();
    setState(() => _guide = guideNowNextOf(list, at));

    // Ask again when the schedule next changes: the earliest start or end
    // still ahead, counting placeholders, since one ending is a change too.
    // A little after it, so the panel has moved on; never sooner than a
    // minute, so a clock that disagrees with the panel cannot spin this.
    final ahead = [
      for (final p in list) ...[p.start, p.stop],
    ].where((t) => t.isAfter(at)).toList()..sort();
    if (ahead.isEmpty) return;
    var wait = ahead.first.difference(at) + const Duration(seconds: 20);
    if (wait < const Duration(minutes: 1)) wait = const Duration(minutes: 1);
    _guideTimer = Timer(wait, () => unawaited(_refreshGuide()));
  }

  void _releaseLive() {
    if (_released || !mounted) return;
    _guideTimer?.cancel();
    _stallTimer?.cancel();
    _progressTimer?.cancel();
    _freezeWatch?.cancel();
    _reconnectTimer?.cancel();
    unawaited(_engine.stop());
    setState(() {
      _released = true;
      _started = false;
    });
  }

  void _rejoin() {
    _reconnects = 0;
    _openRetried = false;
    setState(() {
      _released = false;
      _error = null;
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    unawaited(_audioFocus?.dispose());
    _stallTimer?.cancel();
    _freezeWatch?.cancel();
    _reconnectTimer?.cancel();
    _progressTimer?.cancel();
    _guideTimer?.cancel();
    // Record where they actually got to before tearing down. Without this the
    // last up-to-ten-seconds is lost on every exit, which is exactly the moment
    // the position matters most. Not again once the end has been reported.
    if (!_ended) _recordProgress(state: 'stopped');
    // Plex has just been told where this stopped, so its On Deck has moved:
    // the next episode may now be up. Deferred a microtask because
    // invalidating while the tree is being torn down is exactly the kind of
    // provider change Riverpod refuses mid-lifecycle.
    final container = _container;
    if (container != null) {
      scheduleMicrotask(() => container.invalidate(onDeckProvider));
    }
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    unawaited(_engine.dispose());
    unawaited(_bridge?.stop());
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<_Playable> _resolve() async {
    final smbShareId = widget.smbShareId;
    if (smbShareId != null) {
      final share = ref
          .read(smbSharesProvider)
          .where((s) => s.id == smbShareId)
          .firstOrNull;
      if (share == null) {
        throw StateError(tr.player.shareGone);
      }
      final session = await ref.read(smbSessionProvider(share).future);
      final entries = await session.list(_parentOf(widget.smbPath!));
      final entry =
          entries.where((e) => e.path == widget.smbPath).firstOrNull;
      if (entry == null) {
        throw StateError(tr.player.shareFileGone);
      }

      final bridge = LoopbackBridge();
      _bridge = bridge;
      return _Playable(
        url: await bridge.serve(await session.bridgeSourceFor(entry)),
        title: entry.name,
        live: false,
      );
    }

    final safUri = widget.safUri;
    if (safUri != null) {
      // libmpv cannot open a `content://` URI — it answers "Failed to recognize
      // file format". §7.2's loopback bridge puts an HTTP server in front so the
      // player gets something it can actually read.
      final source = await ref.read(safFolderSourceProvider).bridgeSourceFor(
            SafVideo(
              uri: safUri,
              name: widget.safName ?? tr.player.untitledVideo,
              sizeBytes: widget.safSize,
            ),
          );
      final bridge = LoopbackBridge();
      _bridge = bridge;
      return _Playable(
        url: await bridge.serve(source),
        title: widget.safName ?? tr.player.untitledVideo,
        live: false,
      );
    }

    final assetId = widget.assetId;
    if (assetId != null) {
      final source = ref.read(deviceVideoSourceProvider);
      final path = await source.filePathOf(assetId);
      if (path == null) {
        throw StateError(tr.player.deviceFileGone);
      }
      final video = await source.videoById(assetId);
      return _Playable(
        url: path,
        title: video?.title ?? tr.player.untitledVideo,
        live: false,
      );
    }

    final accountId = widget.accountId;
    if (accountId != null) {
      final accounts = ref.read(xtreamAccountsProvider);
      final account = accounts.where((a) => a.id == accountId).firstOrNull;
      if (account == null) {
        throw StateError(tr.player.lineGone);
      }
      final client = await ref.read(xtreamClientProvider(account).future);

      if (widget.kind != XtreamStreamKind.live) {
        final raw = widget.streamId!;
        final dot = raw.lastIndexOf('.');
        final id = dot == -1 ? raw : raw.substring(0, dot);
        final ext = dot == -1 ? 'mp4' : raw.substring(dot + 1);

        if (widget.kind == XtreamStreamKind.episode) {
          return _Playable(
            url: client.seriesStreamUrl(id, ext),
            title: tr.player.untitledEpisode,
            live: false,
            historyKind: PlaybackKind.xtreamEpisode,
            historyId: raw,
          );
        }

        final items = await ref
            .read(xtreamCatalogProvider((account, XtreamCatalogue.vod)).future);
        final match = items.where((i) => i.id == raw).firstOrNull;
        return _Playable(
          url: client.vodStreamUrl(id, ext),
          title: match?.title ?? tr.player.untitledFilm,
          live: false,
          posterRef: match?.posterUrl,
          historyKind: PlaybackKind.xtreamVod,
          historyId: raw,
        );
      }

      final channels = await ref.read(xtreamChannelsProvider(account).future);
      final channel =
          channels.where((c) => c.streamId == widget.streamId).firstOrNull;
      final format = await ref.read(xtreamLiveFormatProvider(account).future);

      final catchUp = widget.catchUp;
      if (catchUp != null) {
        // The panel writes catch-up start times in its own clock (see
        // XtreamClient.catchUpUrl); the offset comes from the same session's
        // answer that gave the format, so this costs no extra call.
        final info = await ref.read(xtreamLineInfoProvider(account).future);
        return _Playable(
          url: client.catchUpUrl(
            widget.streamId!,
            start: catchUp.start,
            length: catchUp.length,
            serverOffset: info?.serverOffset,
            ext: format,
          ),
          title: widget.liveName ?? channel?.name ?? tr.player.untitledLive,
          live: false,
        );
      }
      return _Playable(
        url: client.liveStreamUrl(widget.streamId!, ext: format),
        title: channel?.name ?? widget.liveName ?? tr.player.untitledLive,
        live: true,
        guide: () => client.shortEpg(widget.streamId!),
      );
    }

    if (widget.trailer) {
      // Never a saved copy (trailers are not downloaded), and no history
      // kind, which is what turns off resume and every report below.
      final playable = await mediaServerFor(ref, widget.serverId!)
          .directPlay(widget.ratingKey!);
      return _Playable(url: playable.url, title: playable.title, live: false);
    }

    // A saved copy is played in preference to the server's, online or not
    // (§18.4): it needs no bandwidth, starts at once, and is the only thing
    // that works with no network. Everything about the title except the file
    // comes from the record, because the server may not be reachable to ask.
    final saved = await ref
        .read(downloadsProvider.notifier)
        .fileFor(widget.serverId!, widget.ratingKey!);
    if (saved != null) {
      final record = ref
          .read(downloadsProvider.notifier)
          .find(widget.serverId!, widget.ratingKey!)!;
      Duration? resumeFrom;
      MediaItem? item;
      try {
        // Where Plex last saw this title, if it can be asked quickly. Another
        // device may have watched on since. Offline this just fails, and the
        // position kept on this device is used instead.
        final fromServer = await mediaServerFor(
          ref,
          widget.serverId!,
        ).directPlay(widget.ratingKey!).timeout(const Duration(seconds: 3));
        resumeFrom = fromServer.resumeFrom;
        item = fromServer.item;
      } catch (_) {}
      return _Playable(
        url: saved.path,
        title: record.title,
        live: false,
        posterRef: record.posterPath,
        historyKind: PlaybackKind.server,
        historyId: widget.ratingKey,
        resumeFrom: resumeFrom,
        episode: record.isEpisode,
        savedCopy: true,
        item: item,
      );
    }

    final playable = await mediaServerFor(ref, widget.serverId!)
        .directPlay(widget.ratingKey!);
    return _Playable(
      url: playable.url,
      title: playable.title,
      live: false,
      posterRef: playable.posterPath,
      historyKind: PlaybackKind.server,
      historyId: widget.ratingKey,
      resumeFrom: playable.resumeFrom,
      episode: playable.isEpisode,
      item: playable.item,
    );
  }

  Future<void> _load() async {
    _tracksApplied = false;
    try {
      final playable = await _resolve();
      if (!mounted) return;
      _history = ref.read(historyProvider.notifier);
      if (playable.savedCopy) {
        _offlineQueue = ref.read(offlineWatchProvider.notifier);
      }
      _trackers = ref.read(trackersProvider.notifier);
      _trackedFinish = false;
      if (widget.serverId != null) {
        // A saved copy outlives the server it came from (§18.4): with the
        // server removed there is nobody to report progress to, and that must
        // not stop the film playing.
        try {
          _plexService = mediaServerFor(ref, widget.serverId!);
        } on StateError {
          _plexService = null;
        }
        _container = ProviderScope.containerOf(context, listen: false);
      }
      _ended = false;
      final service = _plexService;
      final item = playable.item;
      _nextEpisode = service != null && item != null && playable.episode == true
          ? findNextEpisode(service, item)
          : null;
      setState(() {
        _playable = playable;
        _title = playable.title;
        _live = playable.live;
      });
      // Beside the stream, never before it: the picture must not wait on a
      // guide, and most panels have none.
      if (playable.guide != null) unawaited(_refreshGuide());

      // Arm the stall guard before opening: a source that never yields a frame
      // must reach a stated failure, not an indefinite spinner.
      _stallTimer = Timer(_stallTimeout, _onStalled);

      // Stop before opening, always. §4 is explicit that with
      // `max_connections: 1` the natural open-then-stop ordering is the wrong
      // one, and fails in a way that looks like a flaky provider rather than a
      // client bug.
      await _engine.stop();
      await _engine.open(playable.url);

      final resume = _resumePoint(playable);
      if (resume != null) {
        // Seek after opening: libmpv needs the stream long enough to know it is
        // seekable, and a seek issued before that is silently dropped.
        //
        // The duration may already be known: media_kit's duration stream is
        // a broadcast stream and does not replay, so if it fired while `open`
        // was still returning, waiting on it waited for ever. Then there was
        // no seek, no progress timer, and leaving reported a position near
        // 0:00, which wiped the server's saved place. Seen three times out of
        // three on the TV emulator, 2026-10-30 (MANUAL_TESTING.md §4).
        if (_engine.duration <= Duration.zero) {
          await _engine.durationStream.firstWhere((d) => d > Duration.zero);
        }
        await _engine.seek(resume);
      }
      _progressTimer?.cancel();
      _progressTimer =
          Timer.periodic(_progressInterval, (_) => _recordProgress());
    } catch (e) {
      _fail('$e');
    }
  }

  static String _parentOf(String path) {
    final slash = path.lastIndexOf('/');
    return slash <= 0 ? path : path.substring(0, slash);
  }

  /// Where to pick up, preferring the source's own answer over ours.
  Duration? _resumePoint(_Playable playable) {
    if (playable.live || playable.historyKind == null) return null;
    if (widget.fromStart) return null;
    final fromSource = playable.resumeFrom;
    if (fromSource != null && fromSource > const Duration(seconds: 60)) {
      return fromSource;
    }
    final local = ref
        .read(historyProvider.notifier)
        .find(playable.historyKind!, _sourceIdOf(playable), playable.historyId!);
    return (local != null && local.isResumable) ? local.position : null;
  }

  String _sourceIdOf(_Playable playable) =>
      widget.accountId ?? widget.serverId ?? '';

  /// Writes progress locally, and tells Plex when the item is theirs.
  void _recordProgress({String state = 'playing'}) {
    final playable = _playable;
    final kind = playable?.historyKind;
    if (playable == null || kind == null || !_started) return;

    final position = _engine.position;
    final duration = _engine.duration;
    if (duration <= Duration.zero) return;

    unawaited(_history?.record(
          HistoryItem(
            kind: kind,
            sourceId: _sourceIdOf(playable),
            itemId: playable.historyId!,
            title: playable.title,
            // An episode is remembered by its show's poster and page, as
            // Plex's own Continue watching does, not by a still from it.
            poster: (playable.episode == true
                    ? playable.item?.showPosterPath
                    : null) ??
                playable.posterRef,
            episode: playable.episode,
            showId: playable.episode == true ? playable.item?.showId : null,
            position: position,
            duration: duration,
            lastWatchedAt: DateTime.now(),
          ),
        ));

    // Best effort: a server that has gone away must not break playback that is
    // otherwise fine. For a saved copy, a report that cannot be made is kept
    // and delivered when the server is back (§18.6); for a stream there is
    // nothing to keep, because a stream with no server is not playing.
    if (kind == PlaybackKind.server) {
      // Past the same 90% that counts as a finished watch offline (§18.6):
      // the trackers hear once per play, and not before.
      if (!_trackedFinish &&
          position.inMilliseconds >= duration.inMilliseconds * watchedThreshold) {
        _trackedFinish = true;
        unawaited(_trackers?.finished(widget.serverId!, playable.historyId!));
      }
      void keep(Object? _) {
        if (!playable.savedCopy) return;
        unawaited(_offlineQueue?.add(pendingFrom(
          serverId: widget.serverId!,
          ratingKey: playable.historyId!,
          position: position,
          duration: duration,
          at: DateTime.now(),
        )));
      }

      final service = _plexService;
      if (service == null) {
        keep(null);
      } else {
        unawaited(
          service
              .reportProgress(
                id: playable.historyId!,
                state: state,
                position: position,
                duration: duration,
              )
              // Delivered after all: anything queued for this title earlier in
              // a flaky session is older than this, and would only be dropped
              // on replay anyway.
              .then((_) => _offlineQueue?.discard(
                    widget.serverId!,
                    playable.historyId!,
                  ))
              .catchError(keep),
        );
      }
    }
  }

  /// The only trustworthy "it is playing" signal.
  void _onPosition(Duration position) {
    if (position != _lastPosition) {
      _lastPosition = position;
      _lastAdvance = DateTime.now();
    }
    // Watching again after the end (the card cancelled, then a seek back and
    // play): this is a play like any other again, and its progress counts.
    if (_ended &&
        _engine.playing &&
        position < _engine.duration - const Duration(seconds: 5)) {
      _ended = false;
      if (_upNext != null && mounted) setState(() => _upNext = null);
      _progressTimer?.cancel();
      _progressTimer =
          Timer.periodic(_progressInterval, (_) => _recordProgress());
    }
    if (_started || position <= Duration.zero) return;
    _stallTimer?.cancel();
    _playingSince = DateTime.now();
    if (_live) {
      _freezeWatch?.cancel();
      _freezeWatch = Timer.periodic(const Duration(seconds: 2), (_) => _watch());
    }
    if (mounted) setState(() => _started = true);
    if (_engine.hasCompatibleFallback) unawaited(_checkVideoOutput());
  }

  /// The file played to its end (§12.5).
  ///
  /// The finished episode is reported first, exactly as leaving the player
  /// reports it: the server marks it watched from this (by its own rule), and
  /// the trackers hear about it through the same path (§19). Only then is the
  /// next episode offered, so opening it can never race ahead of the report
  /// that says this one is done.
  Future<void> _onCompleted() async {
    if (_live) {
      _onLiveEnded();
      return;
    }
    if (_ended || !_started || _error != null) return;
    _ended = true;
    _progressTimer?.cancel();
    _recordProgress(state: 'stopped');
    final next = await _nextEpisode;
    if (!mounted || next == null || !_ended) return;
    setState(() => _upNext = next);
  }

  /// A live channel has no end, so a live stream that "ends" was dropped, and
  /// gets the same stop-wait-reopen as a freeze (§10, "Live reconnect").
  ///
  /// Found 2026-10-31 (§10, "Live end of file"): this was the freeze users
  /// saw. media_kit runs mpv with `keep-open=yes`, so when the panel closes
  /// the connection, or sends nothing for longer than media_kit's
  /// `network-timeout=5`, mpv does not go idle: it reaches end of file and
  /// *pauses* on the last frame. The engine then reports completed and not
  /// playing, and nothing on the error stream. Before this, the screen
  /// ignored a live completion (that path is the Up next card's), and
  /// [_watch] took the stopped clock of a non-playing engine for a viewer's
  /// pause, so the picture sat still under a play button for good.
  ///
  /// Like a fatal error, this reconnects for a stream that has played or a
  /// reconnect still trying. A first open that ends before its first frame
  /// gets its one retry ([_retryFirstOpen]); after that it is left to the
  /// startup guard, which fails it as a dead channel.
  void _onLiveEnded() {
    if (_released || _error != null) return;
    if (!(_started || _reconnects > 0)) {
      _retryFirstOpen();
      return;
    }
    _reconnect(tr.player.channelFroze, why: 'end of file');
  }

  /// Opens [next] in place of this player, as a fresh route, the way
  /// [_reopenCompatible] does: stopped first, so §4's one-connection rule
  /// holds even for a source that has it, and replaced rather than pushed, so
  /// Back from the next episode goes where Back from this one would have.
  Future<void> _playNext(MediaItem next) async {
    final router = GoRouter.of(context);
    setState(() => _upNext = null);
    await _engine.stop();
    if (!mounted) return;
    router.pushReplacement(
      '/play/${Uri.encodeComponent(widget.serverId!)}/'
      '${Uri.encodeComponent(next.id)}',
    );
  }

  void _cancelUpNext() {
    if (_upNext != null && mounted) setState(() => _upNext = null);
  }

  /// Once playing on a fast output path, gives the engine a moment and asks
  /// whether this file can actually be shown there (video_output.dart: the
  /// direct path plays sound over black when the hardware decoder declines).
  Future<void> _checkVideoOutput() async {
    // The decoder is settled by the first position tick; the pause is margin
    // for mpv's own fallback, which happens on the first frames it cannot take.
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted || _fellBack) return;
    final reason = await _engine.checkOutputAfterStart();
    if (reason != null) await _reopenCompatible(reason);
  }

  /// Opens this title again on a fresh player with compatible output.
  ///
  /// A new route rather than reconfiguring this player: media_kit re-applies
  /// its configured `vo` whenever the Android surface is recreated (coming
  /// back from the background), which would silently put the direct output
  /// back under a software decoder. This player is stopped first, because the
  /// new one opens while this route is still animating out and §4's
  /// `max_connections: 1` allows only one of them a connection.
  Future<void> _reopenCompatible(String why) async {
    if (_fellBack || !mounted) return;
    _fellBack = true;
    debugPrint(
      'Player: reopening on compatible output: ${redactAddresses(why)}',
    );
    final route = _route;
    final router = GoRouter.of(context);
    _compatibleRoutes.add(route);
    _stallTimer?.cancel();
    _recordProgress(state: 'stopped');
    await _engine.stop();
    if (!mounted) return;
    router.pushReplacement(route);
  }

  /// Catches a live channel that froze *after* it started, which neither the
  /// startup guard nor mpv's error stream sees. A viewer-paused stream is left
  /// alone: its clock is meant to stand still.
  ///
  /// "Not playing" is not only a viewer's pause: mpv pauses itself at end of
  /// file. That case arrives as a completion and is [_onLiveEnded]'s, not
  /// this check's; what is left here is a clock that stopped while mpv still
  /// says it is playing.
  void _watch() {
    if (!_live || !_started || _released || _error != null) return;
    final now = DateTime.now();
    if (_reconnects > 0 && now.difference(_playingSince) >= _stableAfter) {
      _reconnects = 0;
    }
    if (!_engine.playing) return;
    if (now.difference(_lastAdvance) >= _freezeTimeout) {
      _reconnect(tr.player.channelFroze);
    }
  }

  /// Stop, wait, reopen: never a second connection beside the first. §4's
  /// `max_connections: 1` means the old one has to be released before the new
  /// one is asked for, and the wait gives the panel time to notice it is gone.
  ///
  /// Returns false when the budget is spent, after showing [giveUp]. [why] is
  /// for the log only.
  bool _reconnect(String giveUp, {String why = 'stalled'}) {
    if (_reconnectTimer?.isActive ?? false) return true;
    if (_reconnects >= _maxReconnects) {
      _freezeWatch?.cancel();
      unawaited(_engine.stop());
      _fail(giveUp);
      return false;
    }
    _reconnects++;
    debugPrint('Player: live stream $why, reconnect $_reconnects of '
        '$_maxReconnects');
    _reopenAfter(Duration(seconds: 2 * _reconnects));
    return true;
  }

  /// One more go for a live channel that failed before its first frame.
  /// Returns false when there is none to be had, and the failure stands.
  ///
  /// A panel can hand each request to a different stream server, some of them
  /// dead: 8 of 40 requests on one line measured 2026-12-13, where asking
  /// again usually reached a working one (PHASE0_FINDINGS.md, Q9). Once, not
  /// [_maxReconnects] times, so a channel that is really dead still says so.
  bool _retryFirstOpen() {
    if (!_live || _released || _error != null) return false;
    if (_started || _reconnects > 0) return false;
    // One failure can arrive twice, as an error and as an end of file.
    if (_reconnectTimer?.isActive ?? false) return true;
    if (_openRetried) return false;
    _openRetried = true;
    debugPrint('Player: live stream did not open, trying once more');
    _reopenAfter(const Duration(seconds: 2));
    return true;
  }

  void _reopenAfter(Duration wait) {
    _freezeWatch?.cancel();
    _stallTimer?.cancel();
    _progressTimer?.cancel();
    unawaited(_engine.stop());
    _lastPosition = Duration.zero;
    if (mounted) setState(() => _started = false);
    _reconnectTimer = Timer(wait, () {
      if (mounted && !_released && _error == null) unawaited(_load());
    });
  }

  void _onStalled() {
    if (_started) return;
    // A reconnect that itself yields nothing tries again rather than giving up
    // on the first miss. A first-ever open gets one more go and no more: a
    // dead listing should say so promptly, not after three more attempts.
    if (_retryFirstOpen()) return;
    if (_live && _reconnects > 0) {
      _reconnect(tr.player.channelNotResponding);
      return;
    }
    // Release the connection rather than leaving it held. On a one-connection
    // line a dead channel would otherwise cost the user their only slot until
    // the panel times it out server-side.
    unawaited(_engine.stop());
    _fail(
      _live ? tr.player.channelNotResponding : tr.player.didNotStart,
    );
  }

  void _onEngineError(EngineError error) {
    final message = error.message;
    if (error.fatal) {
      // A live stream that dies mid-watch is the common drop, so it gets the
      // same reconnect as a freeze rather than an immediate error screen.
      if (_live && !_released && (_started || _reconnects > 0)) {
        _reconnect(message);
        return;
      }
      if (_retryFirstOpen()) return;
      // On the direct path, failing before the first frame gets one retry on
      // the compatible one: a decoder or output that would not start there is
      // exactly what the direct path adds. A source that is really broken fails
      // the same way again and shows its error then.
      if (_engine.hasCompatibleFallback && !_started) {
        unawaited(_reopenCompatible(message));
        return;
      }
      _fail(message);
    } else {
      debugPrint('Player: continuing past non-fatal ${_engine.name} error: '
          '${redactAddresses(message)}');
    }
  }

  void _fail(Object message) {
    _stallTimer?.cancel();
    // libmpv names the address it failed to open, and a panel's address holds
    // the line's password (§4): never on screen (core/redact.dart).
    if (mounted && _error == null) {
      setState(() => _error = redactAddresses('$message'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final prefs = ref.watch(playbackPrefsProvider);

    final upNext = _upNext;
    // While the card is up, Back cancels it rather than leaving (§20's rule:
    // one stray press must not commit to anything, and leaving the player is
    // a commitment too). The card handles Back that arrives as a key; this is
    // for the system's own Back.
    return PopScope(
      canPop: upNext == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancelUpNext();
      },
      child: Scaffold(
        backgroundColor: t.stage,
        body: Stack(
          fit: StackFit.expand,
          children: [
            PlayerChrome(
              transport: _engine,
              title: _title,
              live: _live,
              guide: _guide,
              enabled: _started && _error == null,
              onBack: () => Navigator.of(context).maybePop(),
              skip: prefs.skip,
              statsOn: prefs.showStats,
              onToggleStats: () => unawaited(
                ref
                    .read(playbackPrefsProvider.notifier)
                    .edit((p) => p.copyWith(showStats: !p.showStats)),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: _engine.buildView(
                      subtitleScale: prefs.subtitleSize.scale,
                    ),
                  ),
                  if (_released)
                    _PlaybackError(
                      title: _title,
                      message: tr.player.released,
                      icon: Icons.pause_circle_outline,
                      action: (tr.player.rejoin, _rejoin),
                    )
                  else if (_error != null)
                    _PlaybackError(message: _error!, title: _title)
                  else if (!_started)
                    Center(child: CircularProgressIndicator(color: t.accent)),
                  // Playback info (#47). Inside the chrome's child, so it sits
                  // under the controls when they are up and stays when they
                  // hide; below the title bar's height so the two never
                  // overlap. Not over an error: there is nothing to measure.
                  if (prefs.showStats && _error == null && !_released)
                    Positioned(
                      left: 16,
                      top: 76,
                      child: SafeArea(
                        child: PlaybackStatsOverlay(engine: _engine),
                      ),
                    ),
                ],
              ),
            ),
            // Over the chrome rather than inside it: at the end the player is
            // paused, so the controls are up, and the card must not sit under
            // them.
            if (upNext != null)
              Positioned(
                right: 24,
                bottom: 24,
                left: 24,
                child: SafeArea(
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: UpNextCard(
                      key: ValueKey(upNext.id),
                      next: upNext,
                      onPlay: () => unawaited(_playNext(upNext)),
                      onCancel: _cancelUpNext,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlaybackError extends StatefulWidget {
  const _PlaybackError({
    required this.message,
    this.title,
    this.icon = Icons.error_outline,
    this.action,
  });

  final String message;
  final String? title;
  final IconData icon;

  /// A primary action shown before Back, e.g. rejoining a released stream.
  final (String, VoidCallback)? action;

  @override
  State<_PlaybackError> createState() => _PlaybackErrorState();
}

class _PlaybackErrorState extends State<_PlaybackError> {
  final _actionFocus = FocusNode(debugLabel: 'playback-action');

  @override
  void initState() {
    super.initState();
    // Asked for explicitly: `autofocus` only fires when nothing in the scope
    // has focus, and the player's own node always does. On a TV the action
    // would otherwise be a press or two away from a viewer who just came back.
    if (widget.action != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _actionFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _actionFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.action;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(widget.icon, color: Colors.white70, size: 36),
            const SizedBox(height: 16),
            if (widget.title != null) ...[
              Text(
                widget.title!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, height: 1.5),
            ),
            const SizedBox(height: 24),
            if (action != null) ...[
              RelayButton(
                label: action.$1,
                onPressed: action.$2,
                focusNode: _actionFocus,
              ),
              const SizedBox(height: 8),
              RelayTextButton(
                label: tr.common.back,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ] else
              RelayButton(
                label: tr.common.back,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
          ],
        ),
      ),
    );
  }
}
