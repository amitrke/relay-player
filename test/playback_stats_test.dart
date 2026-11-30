import 'package:flutter_test/flutter_test.dart';
import 'package:relay_player/features/player/engine/playback_engine.dart';
import 'package:relay_player/features/player/playback_stats.dart';
import 'package:relay_player/i18n/strings.g.dart';

/// The playback info overlay's rows (#47, playback_stats.dart): what is
/// shown from what the engine reports, and nothing for what it does not.
void main() {
  Map<String, String> rows(PlaybackStats s) => {
    for (final (k, v) in statsRows(s)) k: v,
  };

  test('a full report reads as Plex-style lines', () {
    final r = rows(
      const PlaybackStats(
        container: 'mpegts',
        videoCodec: 'h264',
        width: 1920,
        height: 1080,
        fps: 25,
        pixelFormat: 'yuv420p',
        videoBitrate: 4.2e6,
        audioCodec: 'aac',
        audioChannels: 2,
        sampleRate: 48000,
        audioBitrate: 128000,
        decoder: 'mediacodec',
        output: 'media_kit/direct',
        bufferSeconds: 12.34,
        downloadBytesPerSecond: 650000,
        droppedFrames: 3,
        decoderDroppedFrames: 0,
      ),
    );
    final st = tr.player.stats;
    expect(r[st.video], 'h264 · 1920×1080 · 25.00 fps · yuv420p · 4.2 Mbps');
    expect(r[st.audio], 'aac · ${st.channels(n: 2)} · 48 kHz · 128 kbps');
    expect(r[st.container], 'mpegts');
    expect(r[st.decoder], st.hardware(name: 'mediacodec'));
    expect(r[st.buffer], '12.3 s');
    expect(r[st.network], '5.2 Mbps');
    expect(r[st.dropped], st.droppedValue(output: 3, decoder: 0));
  });

  test('mpv\'s "no" decoder is software, not a decoder called no', () {
    expect(
      rows(const PlaybackStats(decoder: 'no'))[tr.player.stats.decoder],
      tr.player.stats.software,
    );
  });

  test('nothing reported, no rows; an audio-only file has no Video row', () {
    expect(statsRows(const PlaybackStats()), isEmpty);
    final r = rows(const PlaybackStats(audioCodec: 'mp3', sampleRate: 44100));
    expect(r.keys, [tr.player.stats.audio]);
    expect(r[tr.player.stats.audio], 'mp3 · 44.1 kHz');
  });
}
