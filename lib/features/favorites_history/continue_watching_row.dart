import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/local/history_store.dart';
import 'resume_entries.dart';
import 'watch_actions.dart';
import '../../i18n/strings.g.dart';
import '../library/library_hero.dart';
import '../accounts/media_servers.dart';

// Type sizes for the two lines under a resume tile's poster, and the gaps
// around them. Shared because the row must reserve exactly the height the tile
// then draws into: a horizontal ListView needs a bounded height, so the two
// cannot each decide independently.
const double _titleSize = 13;
const double _metaSize = 11;
const double _gapAbovePoster = 8;
const double _gapBetweenLines = 2;

/// Line box multiplier, set explicitly on both text styles below.
///
/// Pinning it is what makes [_tileHeight] exact instead of a guess. Left to
/// the font's own metrics the line box is unknowable before layout, and the
/// first attempt at this fix approximated it at 1.45 and still overflowed by
/// 6px at a 1.5 text scale. A reservation that has to predict the renderer
/// will always be wrong at some scale; one that *dictates* the line height
/// cannot be.
const double _lineFactor = 1.25;

/// Poster height over width. Portrait, like the grid below it.
///
/// These were landscape tiles until 2026-10-08, which was wrong for the only
/// artwork a resume entry keeps: a portrait poster. Fitted whole into a wide
/// tile it left a column of empty surface either side of it, and cropped to
/// fill it, it sliced the artwork through the middle. A tile the shape of the
/// poster has neither problem, and shows several more entries in the same row.
const double _posterAspect = 1.5;

/// Height of one resume tile: poster, then the title and remaining-time lines.
///
/// The text block was a flat `54` until 2026-09-22, which silently assumed a
/// text scale of 1.0. On a phone set to 1.3 — an ordinary accessibility
/// setting, not an extreme one — the tile overflowed its row by 7px and the
/// remaining-time line was clipped. Release builds clip without complaint, so
/// this only became visible the first time a debug build ran on a phone.
/// Reserving against the live [TextScaler] is what makes it follow the user.
double _tileHeight(BuildContext context, double tileWidth) {
  final scaler = MediaQuery.textScalerOf(context);
  final text =
      _gapAbovePoster +
      scaler.scale(_titleSize) * _lineFactor +
      _gapBetweenLines +
      scaler.scale(_metaSize) * _lineFactor;
  return tileWidth * _posterAspect + text.ceilToDouble();
}

/// The continue-watching row from the Home artboard, one per tab.
///
/// Mixed by source on purpose: a Plex film and a panel film sit side by side,
/// because "what was I in the middle of" does not sort by where it came from.
/// Split by *kind* since 2026-09-28: films above Movies, episodes above Series.
/// Until then it was one row above Movies only, so a show half-way through
/// appeared under Movies, which read as a bug on a real device (architecture.md
/// §12). Since 2026-09-22 it also carries Plex's On Deck, so what was watched
/// in other Plex apps shows up here too ([mergeResume] says how the two
/// combine). It hides itself entirely when nothing is resumable, rather than
/// leaving an empty heading above the grid.
class ContinueWatchingRow extends ConsumerWidget {
  const ContinueWatchingRow({super.key, required this.episodes});

  /// True above Series, false above Movies.
  final bool episodes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);

    final items = [
      for (final e in ref.watch(resumeEntriesProvider))
        if (e.episode == episodes) e,
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    final tv = f == RelayFormFactor.tv;
    // On a TV the same size as the library posters below and, like them, with
    // no caption: the hero above describes the focused entry (§12.4).
    final tileWidth = switch (f) {
      RelayFormFactor.phone => 104.0,
      RelayFormFactor.tv => 120.0,
      _ => 128.0,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: RelayLayout.pagePadding(f)
              .copyWith(top: tv ? 10 : 14, bottom: tv ? 8 : 10),
          child: Text(
            tr.resume.title,
            style: TextStyle(
              color: t.ink,
              fontSize: tv ? 16 : RelayLayout.bodySize(f) + 2,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        SizedBox(
          height: tv
              ? tileWidth * _posterAspect
              : _tileHeight(context, tileWidth),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: RelayLayout.pagePadding(f).copyWith(top: 0, bottom: 0),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) =>
                _ResumeTile(item: items[i], width: tileWidth),
          ),
        ),
      ],
    );
  }
}

class _ResumeTile extends ConsumerWidget {
  const _ResumeTile({required this.item, required this.width});

  final ResumeEntry item;
  final double width;

  /// Resolves [ResumeEntry.posterPath] to something `Image.network` can fetch.
  ///
  /// A Plex entry stores the unsigned artwork path, because the signed
  /// transcode URL carries `X-Plex-Token` and history is kept in the
  /// unencrypted Hive box (§3). Signing happens here, per frame, from the live
  /// session — so a server that is not currently reachable simply shows the
  /// placeholder rather than a stale credential. A panel entry already holds
  /// an absolute URL with no credential in it, and passes through.
  String? _poster(WidgetRef ref) {
    final ref0 = item.posterPath;
    if (ref0 == null || ref0.isEmpty) return null;
    if (item.kind != PlaybackKind.server) return ref0;
    return mediaServerFor(ref, item.sourceId).posterUrlForPath(ref0);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    final poster = _poster(ref);
    final tv = RelayLayout.of(context) == RelayFormFactor.tv;

    final tile = SizedBox(
      width: width,
      child: RelayTappable(
        borderRadius: 10,
        onTap: () => context.push(item.route),
        // The same sheet as a poster in the grid, for Plex entries only: a panel
        // title has no watched state to set and nothing here to download
        // (architecture.md section 18.1). This row is where a half-watched title
        // is, which makes it the likeliest place to want a copy for later: until
        // 2026-10-09 it took a tap and nothing else, so a title in progress could
        // not be downloaded without finding it again in the library.
        //
        // Every entry gets it since 2026-10-10, for *Remove from Continue
        // watching*: on a TV the close button below is not a focus stop.
        onLongPress: () => showWatchActions(
          context,
          ref,
          item.kind == PlaybackKind.server
              ? WatchTarget(
                  serverId: item.sourceId,
                  ratingKey: item.itemId,
                  title: item.title,
                  downloadable: true,
                  isEpisode: item.episode,
                )
              : null,
          title: item.title,
          resume: item,
          // A film's page, or an episode's show when the entry knows it.
          details: item.kind != PlaybackKind.server
              ? null
              : item.episode == false
                  ? '/film/${item.sourceId}/${item.itemId}'
                  : item.showId != null
                      ? '/show/${item.sourceId}/${item.showId}'
                      : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Expanded, not a fixed poster height: the two text lines below
            // take whatever the user's text scale needs and the poster absorbs
            // the remainder. Pinning both — a fixed poster *and* a predicted
            // text block — is what put a "BOTTOM OVERFLOWED" banner on this
            // tile at every text scale above 1.0, clipped silently in release
            // (2026-09-22). This way a reservation that is slightly off costs
            // a few pixels of artwork instead of clipping the text.
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      color: t.surface,
                      child: poster == null
                          ? Icon(Icons.play_circle_outline, color: t.inkDim)
                          : Image.network(
                              poster,
                              // Cover is safe now that the tile is portrait
                              // too; see [_posterAspect].
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Icon(
                                Icons.play_circle_outline,
                                color: t.inkDim,
                              ),
                            ),
                    ),
                  ),
                  // Absent for a next-up episode, which has not been started.
                  if (item.progress case final progress?)
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 8,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 3,
                          backgroundColor: Colors.white24,
                          valueColor: AlwaysStoppedAnimation(t.accent),
                        ),
                      ),
                    ),
                  // Not drawn on a TV, where a remote could never reach it: as
                  // a focus stop it had no ring and turned one press per tile
                  // into two. The long-press sheet removes the entry there.
                  if (!tv)
                    Positioned(
                      top: -6,
                      right: -6,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: t.stage.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          iconSize: 16,
                          tooltip: tr.resume.remove,
                          icon: Icon(Icons.close, color: t.inkDim),
                          onPressed: () => ref
                              .read(resumeDismissalsProvider.notifier)
                              .dismiss(item),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (!tv) ...[
              const SizedBox(height: _gapAbovePoster),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.ink,
                  fontSize: _titleSize,
                  height: _lineFactor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: _gapBetweenLines),
              Text(
                item.detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.inkDim,
                  fontSize: _metaSize,
                  height: _lineFactor,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (!tv) return tile;
    // The hero says what the caption said, larger. An entry keeps no
    // landscape art, so the backdrop falls back to the poster, blurred.
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (focused) {
          ref
              .read(focusedTitleProvider.notifier)
              .show(
                HeroInfo.forResume(
                  ref,
                  title: item.title,
                  detail: item.detail,
                  sourceId: item.sourceId,
                  itemId: item.itemId,
                  fromServer: item.kind == PlaybackKind.server,
                  posterUrl: poster,
                ),
              );
        }
      },
      child: tile,
    );
  }
}
