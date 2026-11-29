/// One page a lookup's answer can point at (#50).
///
/// Until 2026-11-29 this lived in the Brave Search client, which has been
/// removed; what is left is what a grounded Gemini answer cites
/// (gemini_grounded.dart) and what a guide airing stands in with.
class WebResult {
  const WebResult({
    required this.title,
    required this.url,
    required this.snippet,
    this.site,
  });

  final String title;
  final String url;

  /// The site to name on screen, when [url] does not say it: Google's
  /// grounding links go through a Google redirect, and its own name for the
  /// site is the chunk's title (gemini_grounded.dart). Null means use the
  /// host of [url].
  final String? site;

  /// What the screen calls the page's site.
  String get siteName => site ?? Uri.tryParse(url)?.host ?? url;

  /// A description of the page.
  final String snippet;
}

/// A What's on lookup that could not run, with a message fit to show.
class WhatsOnException implements Exception {
  const WhatsOnException(this.message);

  final String message;

  @override
  String toString() => message;
}
