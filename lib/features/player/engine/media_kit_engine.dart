import 'dart:io' show Platform;

import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../player_errors.dart';
import '../video_output.dart';
import 'playback_engine.dart';

/// libmpv through media_kit: the one engine, on every platform (§10).
///
/// This is where everything media_kit-shaped now lives — its pseudo-tracks,
/// its log-lines-as-errors, the Android direct/compatible output choice and
/// the `hwdec-current` check behind it. Before §10.2 it was spread through the
/// player screen and the controls.
class MediaKitEngine implements PlaybackEngine {
  MediaKitEngine(EngineOutput output)
      : _output = output == EngineOutput.compatible
            ? VideoOutput.compatible
            : defaultVideoOutput() {
    _controller = VideoController(
      _player,
      configuration: videoConfigurationFor(_output),
    );
  }

  final Player _player = Player();
  final VideoOutput _output;
  late final VideoController _controller;

  @override
  String get name => 'media_kit/${_output.name}';

  @override
  bool get hasCompatibleFallback => _output == VideoOutput.direct;

  @override
  Stream<EngineError> get errorStream => _player.stream.error
      .map((m) => EngineError(m, fatal: isFatalPlayerError(m)));

  @override
  Stream<Duration> get durationStream => _player.stream.duration;

  /// media_kit reports `completed` as a flag that goes true at end of file and
  /// back to false on the next open or seek; only the rising edge is an end.
  ///
  /// media_kit runs mpv with `keep-open=yes` and `network-timeout=5`, so a
  /// live stream whose connection closes, or which sends nothing for about
  /// five seconds, rises this too, with mpv paused on the last frame and
  /// nothing on [errorStream] (measured against a local server, 2026-10-31,
  /// §10 "Live end of file"). The ffmpeg-prefixed "Stream ends prematurely"
  /// line that comes with a dropped connection is not one media_kit forwards.
  @override
  Stream<void> get completedStream =>
      _player.stream.completed.where((done) => done);

  bool _codecsSet = false;

  /// On Android, narrows mpv's hardware-decode list (see
  /// [androidHardwareCodecs]). Set here, just before the first open, and not in
  /// the constructor: media_kit configures the player asynchronously after
  /// construction and would be free to overwrite an earlier value.
  @override
  Future<void> open(String url) async {
    if (Platform.isAndroid && !_codecsSet) {
      _codecsSet = true;
      await (_player.platform as NativePlayer).setProperty(
        'hwdec-codecs',
        androidHardwareCodecs,
      );
    }
    await _player.open(Media(url));
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();

  @override
  Widget buildView({required double subtitleScale}) => Video(
        controller: _controller,
        controls: null,
        subtitleViewConfiguration: SubtitleViewConfiguration(
          textScaler: TextScaler.linear(subtitleScale),
        ),
      );

  /// On the direct path, asks mpv which decoder it ended up with. Software
  /// means a black picture under direct output (see [VideoOutput]).
  @override
  Future<String?> checkOutputAfterStart() async {
    if (_output != VideoOutput.direct) return null;
    final String hwdec;
    try {
      hwdec = await (_player.platform as NativePlayer).getProperty(
        'hwdec-current',
      );
    } catch (_) {
      return null;
    }
    final hasVideo =
        _player.state.track.video.id != 'no' &&
        _player.state.tracks.video.any((t) => isRealTrackId(t.id));
    debugPrint('Player: direct output, hwdec-current=$hwdec video=$hasVideo');
    return needsCompatibleOutput(
      output: _output,
      hasVideo: hasVideo,
      hwdecCurrent: hwdec,
    )
        ? 'hardware decoder declined (hwdec=$hwdec)'
        : null;
  }

  /// mpv's own properties, read as strings. `mpv_get_property_string` gives
  /// nothing for a property that does not apply yet (no audio track, nothing
  /// open), which media_kit turns into an empty string; both read as null.
  ///
  /// `video-format` rather than `video-codec`: the latter is ffmpeg's long
  /// name ("h264 (H.264 / AVC / MPEG-4 AVC / MPEG-4 part 10)"), which does
  /// not fit a corner of the screen. The rates are mpv's measured ones
  /// (`video-bitrate` from packet sizes, `estimated-vf-fps` from frame
  /// timestamps), which is what makes this worth having over a file's
  /// declared values: an IPTV stream declares whatever its encoder said.
  @override
  Future<PlaybackStats> stats() async {
    final native = _player.platform;
    if (native is! NativePlayer) return PlaybackStats(output: name);
    Future<String?> read(String property) async {
      try {
        final v = await native.getProperty(property);
        return v.isEmpty ? null : v;
      } catch (_) {
        return null;
      }
    }

    const names = [
      'file-format',
      'video-format',
      'estimated-vf-fps',
      'container-fps',
      'video-params/pixelformat',
      'video-bitrate',
      'audio-codec-name',
      'audio-params/channel-count',
      'audio-params/samplerate',
      'audio-bitrate',
      'hwdec-current',
      'demuxer-cache-duration',
      'cache-speed',
      'frame-drop-count',
      'decoder-frame-drop-count',
    ];
    final values = await Future.wait(names.map(read));
    final v = Map.fromIterables(names, values);
    double? d(String k) => double.tryParse(v[k] ?? '');
    int? i(String k) => int.tryParse(v[k] ?? '');
    final w = _player.state.width;
    final h = _player.state.height;
    return PlaybackStats(
      container: v['file-format'],
      videoCodec: v['video-format'],
      width: (w ?? 0) > 0 ? w : null,
      height: (h ?? 0) > 0 ? h : null,
      fps: d('estimated-vf-fps') ?? d('container-fps'),
      pixelFormat: v['video-params/pixelformat'],
      videoBitrate: d('video-bitrate'),
      audioCodec: v['audio-codec-name'],
      audioChannels: i('audio-params/channel-count'),
      sampleRate: i('audio-params/samplerate'),
      audioBitrate: d('audio-bitrate'),
      decoder: v['hwdec-current'],
      output: name,
      bufferSeconds: d('demuxer-cache-duration'),
      downloadBytesPerSecond: d('cache-speed'),
      droppedFrames: i('frame-drop-count'),
      decoderDroppedFrames: i('decoder-frame-drop-count'),
    );
  }

  @override
  Stream<Duration> get positionStream => _player.stream.position;
  @override
  Duration get position => _player.state.position;
  @override
  Duration get duration => _player.state.duration;
  @override
  Stream<bool> get playingStream => _player.stream.playing;
  @override
  bool get playing => _player.state.playing;
  @override
  Future<void> seek(Duration to) => _player.seek(to);
  @override
  Future<void> play() => _player.play();
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> playOrPause() => _player.playOrPause();
  @override
  Future<void> setVolume(double percent) => _player.setVolume(percent);

  @override
  Stream<TrackList> get tracksStream => _player.stream.tracks.map(trackListOf);
  @override
  TrackList get tracks => trackListOf(_player.state.tracks);
  @override
  Stream<TrackSelection> get selectionStream =>
      _player.stream.track.map(selectionOf);
  @override
  TrackSelection get selection => selectionOf(_player.state.track);

  @override
  Future<void> setAudioTrack(MediaTrack track) => _player.setAudioTrack(
        _player.state.tracks.audio.where((t) => t.id == track.id).firstOrNull ??
            AudioTrack(track.id, track.title, track.language),
      );

  @override
  Future<void> setSubtitleTrack(MediaTrack? track) =>
      _player.setSubtitleTrack(
        track == null
            ? SubtitleTrack.no()
            : _player.state.tracks.subtitle
                    .where((t) => t.id == track.id)
                    .firstOrNull ??
                SubtitleTrack(track.id, track.title, track.language),
      );
}

/// media_kit lists "auto" and "no" before and beside the real tracks. They
/// are commands, not tracks, and stop here.
bool isRealTrackId(String id) => id != 'auto' && id != 'no';

TrackList trackListOf(Tracks tracks) => TrackList(
      audio: [
        for (final t in tracks.audio)
          if (isRealTrackId(t.id))
            MediaTrack(t.id,
                title: t.title,
                language: t.language,
                isDefault: t.isDefault == true),
      ],
      subtitle: [
        for (final t in tracks.subtitle)
          if (isRealTrackId(t.id))
            MediaTrack(t.id,
                title: t.title,
                language: t.language,
                isDefault: t.isDefault == true),
      ],
    );

TrackSelection selectionOf(Track track) => TrackSelection(
      audioId: isRealTrackId(track.audio.id) ? track.audio.id : null,
      subtitleId: isRealTrackId(track.subtitle.id) ? track.subtitle.id : null,
    );
