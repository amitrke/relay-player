import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/relay_theme.dart';
import 'engine/playback_engine.dart';
import '../../i18n/strings.g.dart';

/// The playback info overlay: "nerd stats" (#47, architecture.md §10.3).
///
/// What Plex's players show under *Show playback info*: what the file is, what
/// is decoding it, and whether the pipe is keeping up. Worth having here for
/// the same reason it is there, plus one of our own: on an IPTV line the
/// question "is it my device or the provider?" comes up constantly, and the
/// buffer and network rows answer it. A buffer falling towards zero with the
/// network rate under the bitrate is the provider; a full buffer with frames
/// dropping is the device.
///
/// Drawn in a corner over the picture, with taps passing through, and polled
/// only while it is on. Whether it is on is a remembered setting
/// ([PlaybackPrefs.showStats]), as in Plex: someone who wants it wants it on
/// every title.

/// Text over the picture, for the same reason as the player chrome's: it sits
/// on the video, not on a themed surface (player_controls.dart, `_onVideo`).
/// The panel behind it is [RelayTokens.stage], so legibility comes from a
/// token.
const _onVideo = Colors.white;
const _onVideoDim = Colors.white70;

/// The overlay's rows, in order, as (label, value). Only rows with something
/// to say are included, so an audio-only file shows no Video row and an
/// engine that cannot read a property shows nothing rather than a dash.
///
/// Units are the universal ones (fps, Mbps, kHz, s); words go through the
/// string files.
List<(String, String)> statsRows(PlaybackStats s) {
  final rows = <(String, String)>[];
  final st = tr.player.stats;

  final video = [
    ?s.videoCodec,
    if (s.width != null && s.height != null) '${s.width}×${s.height}',
    if (s.fps case final fps? when fps > 0) '${fps.toStringAsFixed(2)} fps',
    ?s.pixelFormat,
    if (s.videoBitrate case final b? when b > 0) formatBitrate(b),
  ];
  if (video.isNotEmpty) rows.add((st.video, video.join(' · ')));

  final audio = [
    ?s.audioCodec,
    if (s.audioChannels case final n? when n > 0) st.channels(n: n),
    if (s.sampleRate case final r? when r > 0)
      '${(r / 1000).toStringAsFixed(r % 1000 == 0 ? 0 : 1)} kHz',
    if (s.audioBitrate case final b? when b > 0) formatBitrate(b),
  ];
  if (audio.isNotEmpty) rows.add((st.audio, audio.join(' · ')));

  if (s.container case final c?) rows.add((st.container, c));

  if (s.decoder case final d?) {
    // mpv says "no" for software decoding, which reads as nothing at all.
    rows.add((st.decoder, d == 'no' ? st.software : st.hardware(name: d)));
  }
  if (s.output case final o?) rows.add((st.output, o));

  if (s.bufferSeconds case final b?) {
    rows.add((st.buffer, '${b.toStringAsFixed(1)} s'));
  }
  if (s.downloadBytesPerSecond case final r? when r > 0) {
    rows.add((st.network, formatBitrate(r * 8)));
  }
  if (s.droppedFrames != null || s.decoderDroppedFrames != null) {
    rows.add((
      st.dropped,
      st.droppedValue(
        output: s.droppedFrames ?? 0,
        decoder: s.decoderDroppedFrames ?? 0,
      ),
    ));
  }
  return rows;
}

/// Bits per second as kbps under one megabit, Mbps above.
String formatBitrate(double bitsPerSecond) => bitsPerSecond >= 1e6
    ? '${(bitsPerSecond / 1e6).toStringAsFixed(1)} Mbps'
    : '${(bitsPerSecond / 1e3).round()} kbps';

/// The overlay itself. Polls [engine] every [every] while mounted.
class PlaybackStatsOverlay extends StatefulWidget {
  const PlaybackStatsOverlay({
    super.key,
    required this.engine,
    this.every = const Duration(seconds: 1),
  });

  final PlaybackEngine engine;
  final Duration every;

  @override
  State<PlaybackStatsOverlay> createState() => _PlaybackStatsOverlayState();
}

class _PlaybackStatsOverlayState extends State<PlaybackStatsOverlay> {
  Timer? _timer;
  List<(String, String)> _rows = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_poll());
    _timer = Timer.periodic(widget.every, (_) => unawaited(_poll()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// One poll at a time: on a slow device the reads can take longer than the
  /// period, and queueing them would only make the numbers older.
  Future<void> _poll() async {
    if (_busy) return;
    _busy = true;
    try {
      final stats = await widget.engine.stats();
      if (mounted) setState(() => _rows = statsRows(stats));
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final tv = RelayLayout.of(context) == RelayFormFactor.tv;
    final size = tv ? 15.0 : 12.0;
    final style = TextStyle(
      color: _onVideo,
      fontSize: size,
      height: 1.45,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return IgnorePointer(
      child: Semantics(
        label: tr.player.stats.title,
        container: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: tv ? 560 : 360),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: t.stage.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(10),
            ),
            child: _rows.isEmpty
                ? Text(tr.player.stats.waiting, style: style)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (label, value) in _rows)
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '$label  ',
                                style: const TextStyle(
                                  color: _onVideoDim,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              TextSpan(text: value),
                            ],
                          ),
                          style: style,
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
