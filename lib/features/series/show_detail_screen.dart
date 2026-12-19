import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_widgets.dart';
import '../../domain/models/media_server.dart';
import '../downloads/episode_rule_sheet.dart';
import '../../data/local/history_store.dart';
import '../favorites_history/history_controller.dart';
import '../favorites_history/watch_actions.dart';
import '../favorites_history/watch_state.dart';
import '../library/film_detail_screen.dart' show TitlePillButton, resumeLabel;
import '../../domain/models/catalog_item.dart';
import '../library/poster_grid.dart';
import '../library/source_line.dart';
import '../library/title_extras.dart';
import '../library/poster_tile.dart';
import '../../i18n/strings.g.dart';
import '../accounts/media_servers.dart';

/// (serverId, ratingKey). A ratingKey alone is ambiguous once more than one
/// server is connected.
typedef _Ref = (String, String);

MediaServer _serviceOf(Ref ref, String serverId) {
  for (final server in ref.watch(connectedServersProvider)) {
    if (server.id == serverId) return server.service;
  }
  throw StateError('No connected Plex server with id "$serverId".');
}

final _showProvider = FutureProvider.family<MediaItem?, _Ref>((ref, arg) {
  return _serviceOf(ref, arg.$1).item(arg.$2);
});

/// The episode Continue watching named, for the Resume button.
///
/// autoDispose for the same reason as the lists below: its resume point is
/// the server's, and must be read afresh each time the page opens.
final _resumeEpisodeProvider =
    FutureProvider.autoDispose.family<MediaItem?, _Ref>((ref, arg) {
  return _serviceOf(ref, arg.$1).item(arg.$2);
});

/// Seasons of a show — or, for a flat show, its episodes directly.
///
/// autoDispose, so both lists are refetched each time the screen opens. They
/// carry each episode's watched state, and a cached copy would keep showing
/// what was true before a "mark whole show watched" or a watch in another
/// Plex app.
final _seasonsProvider =
    FutureProvider.autoDispose.family<List<MediaItem>, _Ref>((ref, arg) {
  return _serviceOf(ref, arg.$1).children(arg.$2);
});

final _episodesProvider =
    FutureProvider.autoDispose.family<List<MediaItem>, _Ref>((ref, arg) {
  return _serviceOf(ref, arg.$1).children(arg.$2);
});

/// §12 screen 5 for a series: poster, plot, seasons and episodes.
class ShowDetailScreen extends ConsumerStatefulWidget {
  const ShowDetailScreen({
    super.key,
    required this.serverId,
    required this.ratingKey,
    this.alsoOn = const [],
    this.resumeEpisodeId,
  });

  final String serverId;
  final String ratingKey;

  /// The episode to offer Resume (or Play, if not started) on, when the page
  /// was opened from Continue watching. Tapping a tile there used to start the
  /// player at once; Plex opens the show, and so does this (2026-12-18).
  final String? resumeEpisodeId;

  /// Other copies of this show, from a merged tile (source_line.dart).
  final List<CatalogCopy> alsoOn;

  @override
  ConsumerState<ShowDetailScreen> createState() => _ShowDetailScreenState();
}

class _ShowDetailScreenState extends ConsumerState<ShowDetailScreen> {
  String? _selectedSeason;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final show = ref.watch(_showProvider((widget.serverId, widget.ratingKey)));
    final children = ref.watch(_seasonsProvider((widget.serverId, widget.ratingKey)));

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: t.ink,
        title: Text(show.value?.title ?? ''),
      ),
      body: children.when(
        loading: () => Center(child: CircularProgressIndicator(color: t.accent)),
        error: (e, _) => LibraryEmptyState(
          icon: Icons.cloud_off_outlined,
          message: '$e',
          onRetry: () => ref.invalidate(_seasonsProvider((widget.serverId, widget.ratingKey))),
        ),
        data: (list) {
          if (list.isEmpty) {
            return LibraryEmptyState(
              icon: Icons.tv_outlined,
              message: tr.show.noEpisodes,
            );
          }

          // Plex usually nests show -> season -> episode, but a show with no
          // season folders returns episodes straight away. Treat both, rather
          // than assuming the nesting and rendering an empty season list.
          final isFlat = list.first.type == MediaItemType.episode;
          if (isFlat) {
            return ListView(
              padding: RelayLayout.pagePadding(f).copyWith(bottom: 32),
              children: [
                _ShowHeader(
                  show: show.value,
                  serverId: widget.serverId,
                  alsoOn: widget.alsoOn,
                  resumeEpisodeId: widget.resumeEpisodeId,
                ),
                const SizedBox(height: 18),
                for (final episode in list)
                  _EpisodeRow(serverId: widget.serverId, episode: episode),
              ],
            );
          }

          // A season picked by hand wins; else the one holding the episode
          // Resume will start, so the list below shows where you are rather
          // than Specials, which sorts first (2026-12-18); else the first.
          final resumeId = widget.resumeEpisodeId;
          final resumeSeason = resumeId == null
              ? null
              : ref
                    .watch(_resumeEpisodeProvider((widget.serverId, resumeId)))
                    .value
                    ?.parentId;
          final selected = list.any((s) => s.id == _selectedSeason)
              ? _selectedSeason!
              : list.any((s) => s.id == resumeSeason)
                  ? resumeSeason!
                  : list.first.id;

          return ListView(
            padding: RelayLayout.pagePadding(f).copyWith(bottom: 32),
            children: [
              _ShowHeader(
                  show: show.value,
                  serverId: widget.serverId,
                  alsoOn: widget.alsoOn,
                  resumeEpisodeId: widget.resumeEpisodeId,
                ),
              const SizedBox(height: 18),
              _SeasonChips(
                seasons: list,
                selected: selected,
                onSelect: (id) => setState(() => _selectedSeason = id),
              ),
              const SizedBox(height: 14),
              _EpisodeList(serverId: widget.serverId, seasonRatingKey: selected),
            ],
          );
        },
      ),
    );
  }
}

class _ShowHeader extends ConsumerWidget {
  const _ShowHeader({
    required this.show,
    required this.serverId,
    required this.alsoOn,
    this.resumeEpisodeId,
  });

  final MediaItem? show;
  final String serverId;
  final List<CatalogCopy> alsoOn;
  final String? resumeEpisodeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    final item = show;
    if (item == null) return const SizedBox.shrink();
    final poster = mediaServerFor(ref, serverId).posterUrl(item);
    final trailer = ref
        .watch(
          trailersProvider((
            serverId: serverId,
            itemId: item.id,
            tmdbId: item.ids.tmdb,
            tv: true,
          )),
        )
        .value
        ?.firstOrNull;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 120,
            height: 180,
            child: poster == null
                ? Container(
                    color: t.surface,
                    child: Icon(Icons.tv_outlined, color: t.inkDim),
                  )
                : Image.network(poster, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                style: TextStyle(
                  color: t.ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                [
                  if (item.year != null) '${item.year}',
                  ...item.genres.take(3),
                ].join(' · '),
                style: TextStyle(color: t.inkDim, fontSize: 13),
              ),
              // Which server this copy is on, and the others, as on a film's
              // page (source_line.dart).
              const SizedBox(height: 6),
              SourceLine(
                here: CatalogCopy(
                  source: CatalogSource.server,
                  sourceId: serverId,
                  id: item.id,
                  kind: CatalogKind.show,
                ),
                alsoOn: alsoOn,
              ),
              // As on a film's page: each score named by its source.
              if (item.ratings.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  ratingLabels(item.ratings).join(' · '),
                  style: TextStyle(
                    color: t.ink.withValues(alpha: 0.85),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (resumeEpisodeId case final id?)
                _ResumeButton(serverId: serverId, episodeId: id),
              const SizedBox(height: 6),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  EpisodeRuleButton(
                    serverId: serverId,
                    showRatingKey: item.id,
                    showTitle: item.title,
                  ),
                  if (trailer != null)
                    TitlePillButton(
                      icon: Icons.movie_creation_outlined,
                      label: tr.film.trailer,
                      onTap: () => openTrailer(context, serverId, trailer),
                    ),
                ],
              ),
              if ((item.summary ?? '').isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  item.summary!,
                  style: TextStyle(color: t.inkDim, fontSize: 13, height: 1.55),
                ),
              ],
              // Leading actors, as under a film's plot (§12 screen 5).
              if (item.cast.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  item.cast.join(', '),
                  style: TextStyle(color: t.inkDim, fontSize: 12.5),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Resume (or Play) for the episode Continue watching pointed at, with its
/// number and title beside it so the button says what it will start.
///
/// Draws nothing until the episode is known, and nothing if it cannot be read:
/// the page is still the show, and the episode list below plays as before.
class _ResumeButton extends ConsumerWidget {
  const _ResumeButton({required this.serverId, required this.episodeId});

  final String serverId;
  final String episodeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    final episode =
        ref.watch(_resumeEpisodeProvider((serverId, episodeId))).value;
    if (episode == null) return const SizedBox.shrink();

    final key = '${PlaybackKind.server.wire}:$serverId:$episodeId';
    final local = ref.watch(historyProvider
        .select((all) => all.where((h) => h.key == key).firstOrNull));
    // Plex's own point first: another app may have watched on since.
    final at = episode.viewOffset ??
        ((local?.isResumable ?? false) ? local!.position : null);
    final numbering = [
      if (episode.parentIndex != null) 'S${episode.parentIndex}',
      if (episode.index != null) 'E${episode.index}',
    ].join(' ');

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TitlePillButton(
            primary: true,
            autofocus: true,
            icon: Icons.play_arrow_rounded,
            label: at == null
                ? tr.film.play
                : tr.film.resume(time: resumeLabel(at)),
            onTap: () => context.push('/play/$serverId/$episodeId'),
          ),
          if (at != null)
            TitlePillButton(
              icon: Icons.replay,
              label: tr.film.fromStart,
              onTap: () => context.push('/play/$serverId/$episodeId?start=0'),
            ),
          Text(
            [if (numbering.isNotEmpty) numbering, episode.title].join(' · '),
            style: TextStyle(
              color: t.ink,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SeasonChips extends StatelessWidget {
  const _SeasonChips({
    required this.seasons,
    required this.selected,
    required this.onSelect,
  });

  final List<MediaItem> seasons;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final season in seasons)
          RelayTappable(
            borderRadius: 999,
            onTap: () => onSelect(season.id),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: season.id == selected ? t.accent : t.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: season.id == selected ? t.accent : t.line,
                ),
              ),
              child: Text(
                season.title,
                style: TextStyle(
                  color: season.id == selected ? t.accentInk : t.inkDim,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _EpisodeList extends ConsumerWidget {
  const _EpisodeList({required this.serverId, required this.seasonRatingKey});

  final String serverId;
  final String seasonRatingKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    final episodes = ref.watch(_episodesProvider((serverId, seasonRatingKey)));

    return episodes.when(
      loading: () => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator(color: t.accent)),
      ),
      error: (e, _) => LibraryEmptyState(
        icon: Icons.cloud_off_outlined,
        message: '$e',
        onRetry: () => ref.invalidate(_episodesProvider((serverId, seasonRatingKey))),
      ),
      data: (list) => Column(
        children: [for (final episode in list) _EpisodeRow(serverId: serverId, episode: episode)],
      ),
    );
  }
}

class _EpisodeRow extends ConsumerWidget {
  const _EpisodeRow({required this.serverId, required this.episode});

  final String serverId;
  final MediaItem episode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    final total = episode.duration;
    final key = '${PlaybackKind.server.wire}:$serverId:${episode.id}';
    final watch = WatchState.resolve(
      override: ref.watch(watchOverridesProvider.select((m) => m[key])),
      // Only this row's entry, so playback elsewhere does not rebuild the list.
      local: ref.watch(historyProvider
          .select((all) => all.where((h) => h.key == key).firstOrNull)),
      plexViewCount: episode.viewCount,
      plexOffset: episode.viewOffset,
      plexDuration: total,
      plexLastViewedAt: episode.lastViewedAt,
    );
    final minutes = (total?.inMinutes ?? 0);
    final meta = switch (watch.progress) {
      final p? when minutes > 0 => tr.units.minutesLeft(
        m: (minutes * (1 - p)).ceil(),
      ),
      _ when minutes > 0 => tr.units.minutes(m: minutes),
      _ => null,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // RelaySurface rather than a Material InkWell: the InkWell's focus state
      // is Material's tint, which MANUAL_TESTING §6 found invisible on a TV.
      child: RelaySurface(
        padding: const EdgeInsets.all(14),
        onTap: () => context.push('/play/$serverId/${episode.id}'),
        onLongPress: () => showWatchActions(
          context,
          ref,
          WatchTarget(
            serverId: serverId,
            ratingKey: episode.id,
            title: episode.title,
            watched: watch.watched,
            downloadable: true,
            isEpisode: true,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 34,
              child: Text(
                episode.index == null ? '—' : '${episode.index}',
                style: TextStyle(
                  color: t.inkDim,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    episode.title,
                    style: TextStyle(
                      color: t.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (meta != null) ...[
                    const SizedBox(height: 2),
                    Text(meta, style: TextStyle(color: t.inkDim, fontSize: 12)),
                  ],
                  if (watch.progress case final progress?) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      width: 160,
                      child: WatchProgressBar(progress: progress),
                    ),
                  ],
                  if ((episode.summary ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      episode.summary!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.inkDim,
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (watch.watched)
              const WatchedTick()
            else
              Icon(Icons.play_arrow, color: t.inkDim),
          ],
        ),
      ),
    );
  }
}
