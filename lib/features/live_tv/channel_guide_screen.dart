import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/guide/xmltv_guide.dart' show isPlaceholderTitle;
import '../../data/xtream/xtream_account_store.dart';
import '../../data/xtream/xtream_client.dart';
import '../advanced_sources/xtream_controller.dart';
import '../library/poster_grid.dart';
import 'panel_guide.dart';
import '../../i18n/strings.g.dart';

/// One channel's guide from the panel: what was on, what is on, what is next
/// (§12 screen 5's "EPG strip", architecture.md §5, 2026-12-08).
///
/// Read with `get_simple_data_table`, the one call that covers past days and
/// says which airings the panel kept ([XtreamProgramme.hasArchive]); a past
/// airing it kept plays from its start through catch-up (`/catchup/...`).
/// Asked only for the channel opened here, since it is the large call (one
/// channel measured at 406 listings, 188 KB).
///
/// **Every row is a focus stop**, including the ones that do nothing when
/// pressed: on a TV, focus is what scrolls a list, and a programme a remote
/// cannot reach is one nobody can read. Pressing a row does the obvious
/// thing for its time: a kept past airing plays from its start, the one on
/// now plays live, anything else shows its description in full.
class ChannelGuideScreen extends ConsumerWidget {
  const ChannelGuideScreen({
    super.key,
    required this.accountId,
    required this.streamId,
  });

  final String accountId;
  final String streamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    final account = ref
        .watch(xtreamAccountsProvider)
        .where((a) => a.id == accountId)
        .firstOrNull;
    if (account == null) {
      return Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(backgroundColor: t.bg, foregroundColor: t.ink),
        body: LibraryEmptyState(
          icon: Icons.live_tv_outlined,
          message: tr.player.lineGone,
        ),
      );
    }
    final channel = ref
        .watch(xtreamChannelsProvider(account))
        .value
        ?.where((c) => c.streamId == streamId)
        .firstOrNull;
    final guide = ref.watch(
      panelFullEpgProvider((account: account, streamId: streamId)),
    );

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        foregroundColor: t.ink,
        title: Text(
          channel?.name ?? tr.liveTv.guide.channel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: guide.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.accent)),
        error: (_, _) => LibraryEmptyState(
          icon: Icons.cloud_off_outlined,
          message: tr.liveTv.guide.failed,
          onRetry: () => ref.invalidate(
            panelFullEpgProvider((account: account, streamId: streamId)),
          ),
        ),
        data: (list) => _GuideList(
          account: account,
          channel: channel,
          streamId: streamId,
          programmes: [
            for (final p in list)
              if (!isPlaceholderTitle(p.title)) p,
          ],
        ),
      ),
    );
  }
}

class _GuideList extends StatefulWidget {
  const _GuideList({
    required this.account,
    required this.channel,
    required this.streamId,
    required this.programmes,
  });

  final XtreamAccount account;
  final XtreamChannel? channel;
  final String streamId;
  final List<XtreamProgramme> programmes;

  @override
  State<_GuideList> createState() => _GuideListState();
}

class _GuideListState extends State<_GuideList> {
  final _nowKey = GlobalKey();
  final _open = <int>{};

  @override
  void initState() {
    super.initState();
    // Opens at what is on now, not at the start of the week before.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _nowKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.15);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final f = RelayLayout.of(context);
    final padding = RelayLayout.pagePadding(f);
    final now = DateTime.now().toUtc();
    final list = widget.programmes;
    final archive = widget.channel?.archiveDays ?? 0;

    void watchLive() => context.push(
      '/live/${widget.account.id}/${widget.streamId}',
      extra: widget.channel?.name,
    );

    final header = Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: RelayButton(
              label: tr.liveTv.guide.watchLive,
              onPressed: watchLive,
              autofocus: list.isEmpty,
            ),
          ),
          if (archive > 0) ...[
            const SizedBox(height: 10),
            Text(
              tr.liveTv.guide.catchUpDays(n: archive),
              style: TextStyle(color: t.inkDim, fontSize: 13),
            ),
          ],
        ],
      ),
    );

    if (list.isEmpty) {
      return ListView(
        padding: padding.copyWith(top: 8, bottom: 28),
        children: [
          header,
          Text(
            tr.liveTv.guide.none,
            style: TextStyle(color: t.inkDim, height: 1.5),
          ),
        ],
      );
    }

    final nowIndex = list.indexWhere((p) => p.stop.isAfter(now));
    final loc = MaterialLocalizations.of(context);
    String clock(DateTime d) =>
        loc.formatTimeOfDay(TimeOfDay.fromDateTime(d.toLocal()));

    final children = <Widget>[header];
    DateTime? day;
    for (final (i, p) in list.indexed) {
      final local = p.start.toLocal();
      final thisDay = DateTime(local.year, local.month, local.day);
      if (thisDay != day) {
        day = thisDay;
        children.add(Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 8),
          child: Text(
            loc.formatFullDate(thisDay),
            style: TextStyle(
              color: t.ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ));
      }
      final past = !p.stop.isAfter(now);
      final onNow = !past && !p.start.isAfter(now);
      final playable = past && p.hasArchive;
      final expanded = _open.contains(i);

      VoidCallback action;
      if (playable) {
        action = () => context.push(Uri(
          path: '/catchup/${widget.account.id}/${widget.streamId}',
          queryParameters: {
            'start': '${p.start.millisecondsSinceEpoch ~/ 1000}',
            'minutes': '${p.length.inMinutes}',
            'title': p.title,
          },
        ).toString());
      } else if (onNow) {
        action = watchLive;
      } else {
        action = () => setState(
          () => expanded ? _open.remove(i) : _open.add(i),
        );
      }

      final String? badge = onNow
          ? tr.liveTv.guide.onNow
          : playable
          ? tr.liveTv.guide.watchFromStart
          : null;

      children.add(Padding(
        key: i == nowIndex ? _nowKey : null,
        padding: const EdgeInsets.only(bottom: 8),
        child: RelayTappable(
          borderRadius: 10,
          autofocus: i == nowIndex,
          onTap: action,
          child: Ink(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: onNow ? t.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: onNow ? t.accent : t.line),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    '${clock(p.start)}\n${clock(p.stop)}',
                    style: TextStyle(
                      color: past && !playable ? t.inkDim : t.ink,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.title,
                        style: TextStyle(
                          color: past && !playable ? t.inkDim : t.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (p.description != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            p.description!,
                            maxLines: expanded ? null : 2,
                            overflow: expanded ? null : TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.inkDim,
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 10),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        onNow ? Icons.live_tv : Icons.replay,
                        color: t.accent,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        badge,
                        style: TextStyle(
                          color: t.accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ));
    }

    // Every row built rather than a lazy list: a long guide is a few hundred
    // short rows, and the scroll-to-now above needs the row on now to exist.
    return SingleChildScrollView(
      padding: padding.copyWith(top: 8, bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}
