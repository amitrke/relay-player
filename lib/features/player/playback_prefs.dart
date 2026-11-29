import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/app_settings_store.dart';
import '../settings/settings_controller.dart';
import 'engine/playback_engine.dart';
import '../../i18n/strings.g.dart';

/// Subtitle text size, as a multiplier on media_kit's own default.
enum SubtitleSize {
  small(0.75),
  medium(1.0),
  large(1.35);

  const SubtitleSize(this.scale);
  final double scale;

  String get label => switch (this) {
    small => tr.subtitleSize.small,
    medium => tr.subtitleSize.medium,
    large => tr.subtitleSize.large,
  };

  static SubtitleSize fromName(String? name) =>
      values.where((s) => s.name == name).firstOrNull ?? medium;
}

/// The Playback and Subtitles settings (§12.1).
///
/// Languages are ISO 639-1 codes ("en"), or null for "whatever the file marks
/// as its default", which is what the player did before these existed.
class PlaybackPrefs {
  const PlaybackPrefs({
    this.skipSeconds = 10,
    this.audioLanguage,
    this.subtitlesOn = false,
    this.subtitleLanguage,
    this.subtitleSize = SubtitleSize.medium,
    this.showStats = false,
  });

  /// One of [skipChoices]. Only lengths Material has replay/forward icons for,
  /// so the buttons can say what they do.
  final int skipSeconds;
  static const skipChoices = [5, 10, 30];

  final String? audioLanguage;
  final bool subtitlesOn;
  final String? subtitleLanguage;
  final SubtitleSize subtitleSize;

  /// The playback info overlay (#47). Turned on and off from the player and
  /// remembered, as Plex does: someone reading the numbers wants them on the
  /// next title too, and the overlay never covers anything a viewer needs.
  final bool showStats;

  Duration get skip => Duration(seconds: skipSeconds);

  PlaybackPrefs copyWith({
    int? skipSeconds,
    String? Function()? audioLanguage,
    bool? subtitlesOn,
    String? Function()? subtitleLanguage,
    SubtitleSize? subtitleSize,
    bool? showStats,
  }) =>
      PlaybackPrefs(
        skipSeconds: skipSeconds ?? this.skipSeconds,
        audioLanguage:
            audioLanguage != null ? audioLanguage() : this.audioLanguage,
        subtitlesOn: subtitlesOn ?? this.subtitlesOn,
        subtitleLanguage: subtitleLanguage != null
            ? subtitleLanguage()
            : this.subtitleLanguage,
        subtitleSize: subtitleSize ?? this.subtitleSize,
        showStats: showStats ?? this.showStats,
      );
}

const _kSkip = 'playback.skipSeconds';
const _kAudioLang = 'playback.audioLanguage';
const _kSubsOn = 'subtitles.on';
const _kSubsLang = 'subtitles.language';
const _kSubsSize = 'subtitles.size';
const _kStats = 'playback.showStats';

final playbackPrefsProvider =
    NotifierProvider<PlaybackPrefsController, PlaybackPrefs>(
  PlaybackPrefsController.new,
);

class PlaybackPrefsController extends Notifier<PlaybackPrefs> {
  AppSettingsStore get _store => ref.read(appSettingsStoreProvider);

  @override
  PlaybackPrefs build() {
    final skip = int.tryParse(_store.getString(_kSkip) ?? '');
    return PlaybackPrefs(
      skipSeconds:
          PlaybackPrefs.skipChoices.contains(skip) ? skip! : 10,
      audioLanguage: _language(_store.getString(_kAudioLang)),
      subtitlesOn: _store.getBool(_kSubsOn, fallback: false),
      subtitleLanguage: _language(_store.getString(_kSubsLang)),
      subtitleSize: SubtitleSize.fromName(_store.getString(_kSubsSize)),
      showStats: _store.getBool(_kStats, fallback: false),
    );
  }

  static String? _language(String? stored) =>
      (stored == null || stored.isEmpty) ? null : stored;

  /// Changes one thing from the *current* value. The panes use this rather
  /// than [update] with a copy made at build time: two taps before a rebuild
  /// would otherwise each start from the same stale copy, and the second would
  /// undo the first.
  Future<void> edit(PlaybackPrefs Function(PlaybackPrefs) change) =>
      update(change(state));

  Future<void> update(PlaybackPrefs next) async {
    state = next;
    await _store.setString(_kSkip, '${next.skipSeconds}');
    // An empty string stands for "the file's default"; the store has no
    // delete, and a missing key already reads as null.
    await _store.setString(_kAudioLang, next.audioLanguage ?? '');
    await _store.setBool(_kSubsOn, next.subtitlesOn);
    await _store.setString(_kSubsLang, next.subtitleLanguage ?? '');
    await _store.setString(_kSubsSize, next.subtitleSize.name);
    await _store.setBool(_kStats, next.showStats);
  }
}

/// Languages offered in Settings, by ISO 639-1 code.
///
/// A fixed list rather than every language a file might carry: these are the
/// ones common enough in subtitle and audio tracks to be worth a row, and a
/// file in anything else can still be switched by hand in the player.
///
/// Named in the app's language (§12.3), in the order the base file lists
/// them, which is the order Settings shows.
Map<String, String> get playbackLanguages => tr.languages;

/// ISO 639-2 codes, both bibliographic and terminological forms, to 639-1.
/// Matroska and MP4 usually tag tracks with these three-letter forms.
const _threeToTwo = <String, String>{
  'eng': 'en', 'spa': 'es', 'fra': 'fr', 'fre': 'fr', 'deu': 'de',
  'ger': 'de', 'ita': 'it', 'por': 'pt', 'nld': 'nl', 'dut': 'nl',
  'swe': 'sv', 'nor': 'no', 'nob': 'no', 'nno': 'no', 'dan': 'da',
  'fin': 'fi', 'pol': 'pl', 'ces': 'cs', 'cze': 'cs', 'hun': 'hu',
  'ron': 'ro', 'rum': 'ro', 'ell': 'el', 'gre': 'el', 'rus': 'ru',
  'ukr': 'uk', 'tur': 'tr', 'ara': 'ar', 'heb': 'he', 'hin': 'hi',
  'ben': 'bn', 'pan': 'pa', 'tam': 'ta', 'tel': 'te', 'urd': 'ur',
  'tha': 'th', 'vie': 'vi', 'ind': 'id', 'zho': 'zh', 'chi': 'zh',
  'jpn': 'ja', 'kor': 'ko',
};

/// A track's language tag as ISO 639-1, or null if it is missing or unknown.
/// Accepts "en", "eng", "en-US" and "EN".
String? normalizeLanguage(String? tag) {
  final base = tag?.trim().toLowerCase().split(RegExp('[-_]')).first ?? '';
  if (base.isEmpty || base == 'und') return null;
  if (base.length == 2) return base;
  return _threeToTwo[base];
}

/// A human name for a track, for the player's picker.
String describeTrack(String? title, String? language, int index) {
  final code = normalizeLanguage(language);
  final lang = code == null ? null : playbackLanguages[code] ?? code;
  final parts = [
    ?lang,
    if (title != null && title.trim().isNotEmpty && title != language) title,
  ];
  return parts.isEmpty
      ? tr.player.trackNumber(n: index + 1)
      : parts.join(' · ');
}

/// What to select once a file's tracks are known.
///
/// A null [audio] means "leave the engine's own choice alone", which is the
/// file's default track. A null [subtitle] means off, and is applied: unlike
/// audio there is always a decision to make. Applied once per file, when the
/// track list first arrives, so a choice the viewer then makes by hand is
/// never overridden.
class TrackChoice {
  const TrackChoice({this.audio, this.subtitle});
  final MediaTrack? audio;
  final MediaTrack? subtitle;
}

TrackChoice chooseTracks(TrackList tracks, PlaybackPrefs prefs) {
  final audio = tracks.audio;
  final subs = tracks.subtitle;

  MediaTrack? pickedAudio;
  if (prefs.audioLanguage case final want?) {
    pickedAudio =
        audio.where((t) => normalizeLanguage(t.language) == want).firstOrNull;
  }

  final MediaTrack? pickedSub;
  if (!prefs.subtitlesOn || subs.isEmpty) {
    pickedSub = null;
  } else if (prefs.subtitleLanguage case final want?) {
    // No match means off, not "some other language": subtitles in a language
    // the viewer did not ask for are noise, and they can pick one by hand.
    pickedSub =
        subs.where((t) => normalizeLanguage(t.language) == want).firstOrNull;
  } else {
    pickedSub = subs.where((t) => t.isDefault).firstOrNull ?? subs.first;
  }
  return TrackChoice(audio: pickedAudio, subtitle: pickedSub);
}
