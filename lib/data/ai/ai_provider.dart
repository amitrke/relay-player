import '../../i18n/strings.g.dart';

/// The kinds of provider the setup screen offers.
///
/// Every one of them speaks the OpenAI Chat Completions wire format, so one
/// client serves all of them (section 9.1: "a generic OpenAI-compatible endpoint
/// covers most self-hosted or third-party OpenAI-API-shaped services in one
/// config"). They differ only in where they live and what the setup form
/// pre-fills. Anthropic and Gemini speak their own formats and need their own
/// clients, which are not built yet.
///
/// **Models: a default that is known to work, not a blank.** A person should
/// not have to know a model's id. Each preset that has one names a default
/// ([model]) and the setup form offers it in a drop-down, with a button that
/// loads the provider's own list ([model_list.dart]) for the rest, so a
/// written-down id going stale costs a better choice rather than a failure.
/// The defaults are only ones that were actually run:
///
/// - NVIDIA's `nvidia/nemotron-3-ultra-550b-a55b`: free hosted tier, run for
///   What's on's channel step in the 2026-11-29 eval (found every known
///   match, 50 to 100 s per lookup, one read timeout at 180 s).
/// - OpenRouter's `openrouter/free`: a router that picks a free model per
///   request, run in the 2026-11-28 What's on pass and the 2026-10-09 AI
///   search runs; because it varies, answers vary too, and it was the source
///   of the intermittent "ran out thinking" replies (text_client.dart).
///
/// OpenAI's and Ollama's are the ones the form already pre-filled. Gemini and
/// "Other" have none, since nothing was run against them.
enum AiPreset {
  nvidia(
    'https://integrate.api.nvidia.com/v1',
    'nvidia/nemotron-3-ultra-550b-a55b',
  ),
  openRouter('https://openrouter.ai/api/v1', 'openrouter/free'),
  openAi('https://api.openai.com/v1', 'gpt-4o-mini'),

  /// Google's OpenAI-compatible endpoint, which serves everything but What's
  /// on; What's on talks to Gemini's own API to use Google Search grounding
  /// (gemini_grounded.dart). No model filled in, for OpenRouter's reason:
  /// Google renames and retires models often enough that a written-down id
  /// would go stale.
  gemini('https://generativelanguage.googleapis.com/v1beta/openai', ''),

  ollama('http://localhost:11434/v1', 'llama3.1'),
  custom('', '');

  const AiPreset(this.baseUrl, this.model);

  final String baseUrl;

  /// The default model: one that was run (see the enum's comment), or empty.
  final String model;

  /// Whether this preset's models are listed with prices and the free ones
  /// should come first: OpenRouter's `/models` marks each with its cost.
  bool get listsPrices => this == openRouter;

  /// Product names stay as they are in every language; only "Other" is a
  /// word (§12.3).
  String get label => switch (this) {
    openRouter => 'OpenRouter',
    openAi => 'OpenAI',
    gemini => 'Google Gemini',
    nvidia => 'NVIDIA',
    ollama => 'Ollama',
    custom => tr.ai.presetOther,
  };

  /// Shown under the form for this preset, when there is something to say.
  String? get hint => switch (this) {
    openRouter => tr.ai.hintOpenRouter,
    openAi => null,
    gemini => tr.ai.hintGemini,
    nvidia => tr.ai.hintNvidia,
    ollama => tr.ai.hintOllama,
    custom => tr.ai.hintCustom,
  };

  static AiPreset? fromName(String? name) {
    for (final p in values) {
      if (p.name == name) return p;
    }
    return null;
  }
}

/// One configured provider. No secret in it: the key lives in secure storage
/// (section 3) and is joined back in when a client is built.
class AiProviderConfig {
  const AiProviderConfig({
    required this.preset,
    required this.baseUrl,
    required this.model,
  });

  final AiPreset preset;

  /// Without a trailing slash.
  final String baseUrl;
  final String model;

  String get host => Uri.tryParse(baseUrl)?.host ?? '';

  /// Google's Gemini API, whichever preset was picked to reach it: What's on
  /// then can search with Google Search grounding when no guide is added
  /// (#50).
  bool get isGemini => host == 'generativelanguage.googleapis.com';

  /// Whether requests stay on this device or this network.
  ///
  /// Decided from the address, not from the preset: "Other" pointed at a LAN
  /// machine is just as local, and "Ollama" pointed at a public host is not.
  /// Section 9.3 exempts local providers from the consent flow because nothing
  /// reaches a third party, so getting this wrong in the permissive direction
  /// would skip a disclosure Apple requires.
  bool get isLocal => isPrivateHost(host);

  /// Request fields only this provider understands.
  ///
  /// OpenRouter takes `reasoning: {enabled: false}`, which stops a reasoning
  /// model burning the reply budget on thinking. It is a request, not a
  /// guarantee: a model that cannot run without reasoning ignores it. Keyed on
  /// the host, not the preset, so "Other" pointed at openrouter.ai gets it too,
  /// and nothing else does, since OpenAI's API rejects fields it does not know.
  Map<String, Object?> get requestExtras => host.endsWith('openrouter.ai')
      ? const {
          'reasoning': {'enabled': false},
        }
      : const {};

  /// What the consent dialog and the settings list call this provider. The
  /// real name where there is one (section 9.3 forbids "AI service"), the host
  /// for anything custom.
  String get displayName => preset == AiPreset.custom ? host : preset.label;

  Map<String, String> toJson() => {
    'preset': preset.name,
    'baseUrl': baseUrl,
    'model': model,
  };

  static AiProviderConfig? fromJson(Map<String, String> json) {
    final preset = AiPreset.fromName(json['preset']);
    final baseUrl = json['baseUrl'];
    final model = json['model'];
    if (preset == null || baseUrl == null || model == null) return null;
    return AiProviderConfig(preset: preset, baseUrl: baseUrl, model: model);
  }

  /// [baseUrl] tidied: trimmed, no trailing slash.
  static String normaliseBaseUrl(String raw) =>
      raw.trim().replaceAll(RegExp(r'/+$'), '');
}

/// Loopback, link-local, private-range and `.local` hosts.
bool isPrivateHost(String host) {
  final h = host.toLowerCase();
  if (h.isEmpty) return false;
  if (h == 'localhost' || h.endsWith('.local') || h == '::1') return true;

  final parts = h.split('.');
  if (parts.length != 4) return false;
  final octets = [for (final p in parts) int.tryParse(p)];
  if (octets.any((o) => o == null || o < 0 || o > 255)) return false;
  final [a, b, ...] = octets.cast<int>();
  return a == 10 ||
      a == 127 ||
      (a == 192 && b == 168) ||
      (a == 172 && b >= 16 && b <= 31) ||
      (a == 169 && b == 254);
}

/// What a feature needs a model for, and what it sends.
///
/// The wording is the consent dialog's, so it names the data category exactly
/// (section 9.3). Only features that exist are listed: a consent row for
/// something the app cannot do would advertise it.
enum AiFeature {
  naturalSearch,
  recommendations,

  /// What's on (#50): channel names, to choose which of your channels carry
  /// a guide's channel; with Gemini and no guide, also the search text.
  whatsOn;

  String get label => switch (this) {
    naturalSearch => tr.ai.feature.naturalSearch,
    recommendations => tr.ai.feature.recommendations,
    whatsOn => tr.ai.feature.whatsOn,
  };

  /// A translation must name the same data, since this is what is consented
  /// to (section 9.3, §12.3).
  String get dataSent => switch (this) {
    naturalSearch => tr.ai.feature.naturalSearchSends,
    recommendations => tr.ai.feature.recommendationsSends,
    whatsOn => tr.ai.feature.whatsOnSends,
  };

  /// When sending happens, if that is not simply "when you ask". Shown in the
  /// consent dialog, because background sending is part of what is agreed to.
  String? get timing => switch (this) {
    naturalSearch => tr.ai.feature.naturalSearchTiming,
    recommendations => tr.ai.feature.recommendationsTiming,
    whatsOn => null,
  };
}
