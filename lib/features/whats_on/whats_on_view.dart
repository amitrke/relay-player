import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/whats_on/whats_on.dart';
import '../library/poster_grid.dart' show LibraryEmptyState;
import 'whats_on_controller.dart';
import '../../i18n/strings.g.dart';

/// What's on results for one query (#50): events with a local start time, the
/// network, where the time was found, and the person's own channels that
/// carry that network.
///
/// Every result says it was found online and links its page, because the
/// time came from a model reading a web page (§21.3). A national slot says to
/// check local listings (§21.2). Nothing here links to a stream: the only
/// way to play is one of the person's own channels, matched on the device.
class WhatsOnView extends ConsumerWidget {
  const WhatsOnView({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final lookup = ref.watch(whatsOnProvider(query));
    return lookup.when(
      loading: () => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: t.accent),
            const SizedBox(height: 16),
            Text(tr.whatsOn.searching, style: TextStyle(color: t.inkDim)),
          ],
        ),
      ),
      error: (e, _) => LibraryEmptyState(
        icon: Icons.cloud_off_outlined,
        message: '$e',
        onRetry: () => ref.invalidate(whatsOnProvider(query)),
      ),
      data: (result) {
        if (result.events.isEmpty) {
          return LibraryEmptyState(
            icon: Icons.event_busy_outlined,
            message: [
              result.searched == 0
                  ? tr.whatsOn.nothingFound(query: query)
                  : tr.whatsOn.noTimes(query: query),
              ?emptyReason(result.check),
            ].join('\n\n'),
          );
        }
        final now = ref.read(whatsOnClockProvider)();
        return ListView(
          padding: RelayLayout.pagePadding(f).copyWith(top: 4, bottom: 28),
          children: [
            Text(
              (result.engine == WhatsOnEngine.guide
                  ? tr.whatsOn.guide.lookedUp
                  : tr.whatsOn.lookedUp)(
                time: _clock(context, result.at.toLocal()),
              ),
              style: TextStyle(color: t.inkDim, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            for (final e in result.events) ...[
              _EventCard(event: e, now: now, query: query),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 6),
            ..._attribution(context, result),
          ],
        );
      },
    );
  }
}

/// Where the results came from, under them.
///
/// For a guide the person added, that is all it says. For a grounded Gemini
/// answer, the searches Gemini ran are listed as links to Google, standing in
/// for the "Search Suggestions" Google is said to require with grounded
/// answers; **whether this meets Google's display terms is unchecked**
/// (gemini_grounded.dart).
List<Widget> _attribution(BuildContext context, WhatsOnResult result) {
  final t = RelayTheme.of(context);
  final dim = TextStyle(color: t.inkDim, fontSize: 11.5);
  if (result.engine == WhatsOnEngine.guide) {
    return [
      Text(tr.whatsOn.guide.credit, textAlign: TextAlign.center, style: dim),
    ];
  }
  return [
    Text(tr.whatsOn.groundedBy, textAlign: TextAlign.center, style: dim),
    if (result.queries.isNotEmpty) ...[
      const SizedBox(height: 8),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final q in result.queries)
            RelayTappable(
              borderRadius: 16,
              onTap: () => _openUrl(
                context,
                Uri.https('www.google.com', '/search', {'q': q}).toString(),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: t.line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.search, size: 14, color: t.inkDim),
                    const SizedBox(width: 4),
                    Text(q, style: TextStyle(color: t.ink, fontSize: 12)),
                  ],
                ),
              ),
            ),
        ],
      ),
    ],
  ];
}

Future<void> _openUrl(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {}
  if (!opened) {
    messenger?.showSnackBar(SnackBar(content: Text(tr.whatsOn.noBrowser)));
  }
}

class _EventCard extends ConsumerWidget {
  const _EventCard({
    required this.event,
    required this.now,
    required this.query,
  });

  final WhatsOnEvent event;
  final DateTime now;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final local = event.start.toLocal();
    final loc = MaterialLocalizations.of(context);
    final found = ref.watch(whatsOnChannelsProvider(query)).value;
    final matches = found?.byKey[event.channelKey];
    // A card is always something to tap (a card that does nothing reads as
    // broken; seen on the first Windows run, 2026-11-29): one channel of
    // theirs carries it, it opens; several, a short list to choose from, since
    // choosing for them would be a silent guess; none, or still matching, it
    // says so. Nothing here points anywhere but their own sources (§21).
    void open(ChannelMatch m) => context.push(
      '/live/${m.account.id}/${m.channel.streamId}',
      extra: m.channel.name,
    );
    return RelaySurface(
      onTap: () async {
        final list = matches;
        if (list == null) {
          _say(context, tr.whatsOn.stillMatching);
        } else if (list.isEmpty) {
          _say(context, tr.whatsOn.noChannelOfYours);
        } else if (list.length == 1) {
          open(list.single);
        } else {
          final pick = await _choose(context, list);
          if (pick != null && context.mounted) open(pick);
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            event.title,
            style: TextStyle(
              color: t.ink,
              fontSize: RelayLayout.bodySize(f) + 1,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            [
              loc.formatMediumDate(local),
              _clock(context, local),
              relativeStart(event.start, now),
            ].join(' · '),
            style: TextStyle(
              color: t.accent,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(event.network, style: TextStyle(color: t.ink, fontSize: 13.5)),
          if (event.nationalTime) ...[
            const SizedBox(height: 6),
            Text(
              tr.whatsOn.checkLocal,
              style: TextStyle(color: t.inkDim, fontSize: 12.5, height: 1.4),
            ),
          ],
          const SizedBox(height: 8),
          if (event.fromGuide)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Row(
                children: [
                  Icon(Icons.list_alt_outlined, size: 15, color: t.inkDim),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      tr.whatsOn.guide.fromYourGuide,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.inkDim, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            )
          else
            RelayTappable(
              borderRadius: 8,
              onTap: () => _openUrl(context, event.source.url),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Row(
                  children: [
                    Icon(Icons.public, size: 15, color: t.inkDim),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        tr.whatsOn.foundOn(site: event.source.siteName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.inkDim,
                          fontSize: 12.5,
                          decoration: TextDecoration.underline,
                          decorationColor: t.line,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (matches != null && matches.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              found?.usedAi == true
                  ? tr.whatsOn.guide.onYourChannelsAi
                  : tr.whatsOn.onYourChannels,
              style: TextStyle(
                color: t.inkDim,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in matches)
                  RelayTappable(
                    borderRadius: 20,
                    onTap: () => context.push(
                      '/live/${m.account.id}/${m.channel.streamId}',
                      extra: m.channel.name,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: t.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: t.accent),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.play_arrow_rounded,
                            size: 18,
                            color: t.accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            m.channel.name,
                            style: TextStyle(
                              color: t.ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

void _say(BuildContext context, String text) =>
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(text)),
    );

/// The channels to choose from when more than one carries an event.
Future<ChannelMatch?> _choose(
  BuildContext context,
  List<ChannelMatch> matches,
) {
  final t = RelayTheme.of(context);
  return showModalBottomSheet<ChannelMatch>(
    context: context,
    backgroundColor: t.surface,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text(
              tr.whatsOn.chooseChannel,
              style: TextStyle(
                color: t.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final (i, m) in matches.indexed)
            ListTile(
              autofocus: i == 0,
              leading: Icon(Icons.play_arrow_rounded, color: t.accent),
              title: Text(m.channel.name, style: TextStyle(color: t.ink)),
              onTap: () => Navigator.pop(context, m),
            ),
        ],
      ),
    ),
  );
}

/// Why a lookup came back empty, from the checks' counts (test finding 3,
/// 2026-11-28): the model's reply could not be read, it listed nothing, or
/// it listed airings that the checks left out, and which checks. Null when
/// there was nothing to ask the model about.
String? emptyReason(WhatsOnCheck? check) {
  if (check == null) return null;
  if (!check.readable) return tr.whatsOn.why.unreadable;
  if (check.listed == 0) return tr.whatsOn.why.noneListed;
  final w = tr.whatsOn.why;
  final parts = [
    for (final e in check.dropped.entries)
      switch (e.key) {
        WhatsOnDrop.missing => w.missing(n: e.value),
        WhatsOnDrop.noZone => w.noZone(n: e.value),
        WhatsOnDrop.badTime => w.badTime(n: e.value),
        WhatsOnDrop.noSource => w.noSource(n: e.value),
        WhatsOnDrop.over => w.over(n: e.value),
        WhatsOnDrop.tooFar => w.tooFar(n: e.value),
      },
  ];
  return w.dropped(n: check.listed, reasons: parts.join(', '));
}

String _clock(BuildContext context, DateTime local) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

/// "in 25 min", "in 3 h", "in 2 days", or "started 40 min ago" for one that
/// is already on (whats_on.dart lists those for a few hours).
String relativeStart(DateTime start, DateTime now) {
  final d = start.toUtc().difference(now.toUtc());
  if (d.isNegative) {
    final n = (-d.inMinutes).clamp(1, 1 << 30);
    // Long enough ago that it may be over (test finding 1): say so rather
    // than imply it is on.
    return -d > whatsOnMayBeOver
        ? tr.whatsOn.mayBeOver(n: n)
        : tr.whatsOn.startedAgo(n: n);
  }
  if (d.inMinutes < 60) {
    return tr.whatsOn.inMinutes(n: d.inMinutes.clamp(1, 59));
  }
  if (d.inHours < 36) return tr.whatsOn.inHours(n: d.inHours);
  return tr.whatsOn.inDays(n: (d.inHours / 24).round());
}
