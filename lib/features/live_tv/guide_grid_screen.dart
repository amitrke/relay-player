import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/guide/xmltv_guide.dart' show isPlaceholderTitle;
import '../../data/local/favorites_store.dart';
import '../../data/xtream/xtream_account_store.dart';
import '../../data/xtream/xtream_client.dart';
import '../advanced_sources/xtream_controller.dart';
import '../favorites_history/favorites_controller.dart';
import '../library/poster_grid.dart';
import 'panel_guide.dart';
import '../../i18n/strings.g.dart';

/// Channels by time, from the panel's own guide (§12 screen 7,
/// architecture.md §5, 2026-12-08).
///
/// **Small on purpose.** Six hours from half an hour ago, the channels of one
/// group (the one Live TV had open), each row asking `get_short_epg` only once
/// it has been on screen a moment, two at a time, through the same layer as
/// the rows (panel_guide.dart). A whole-line grid would be one call per
/// channel for thousands of channels.
///
/// **One focus stop per channel, not per programme.** A remote moves down the
/// channels; Left and Right move the time by half an hour, as a drag does with
/// a mouse or a finger; OK opens that channel's guide, where each programme is
/// its own stop and a past one can be played back. A cell per programme would
/// make Down land wherever the next row's cells happen to line up, which is
/// the usual complaint about guide grids on a TV.
class GuideGridScreen extends ConsumerStatefulWidget {
  const GuideGridScreen({
    super.key,
    required this.accountId,
    this.categoryId,
    this.favourites = false,
  });

  final String accountId;
  final String? categoryId;
  final bool favourites;

  @override
  ConsumerState<GuideGridScreen> createState() => _GuideGridScreenState();
}

/// Width of a minute on the grid. Half an hour is 120 px.
const _px = 4.0;

/// Width of the channel name column.
const _nameWidth = 180.0;

/// How much time the grid covers.
const _span = Duration(hours: 6);

const _step = Duration(minutes: 30);

class _GuideGridScreenState extends ConsumerState<GuideGridScreen> {
  late final DateTime _start;

  /// Minutes from [_start] at the left edge of the time area.
  final _offset = ValueNotifier<double>(0);
  double _visibleMinutes = 120;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final floored = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute < 30 ? 0 : 30,
    );
    _start = floored.subtract(_step);
  }

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  void _shiftBy(double minutes) {
    final max = (_span.inMinutes - _visibleMinutes).clamp(0, double.infinity);
    _offset.value = (_offset.value + minutes).clamp(0, max).toDouble();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
      _shiftBy(_step.inMinutes.toDouble());
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _shiftBy(-_step.inMinutes.toDouble());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final account = ref
        .watch(xtreamAccountsProvider)
        .where((a) => a.id == widget.accountId)
        .firstOrNull;
    final appBar = AppBar(
      backgroundColor: t.bg,
      foregroundColor: t.ink,
      title: Text(tr.liveTv.guide.open),
    );
    if (account == null) {
      return Scaffold(
        backgroundColor: t.bg,
        appBar: appBar,
        body: LibraryEmptyState(
          icon: Icons.live_tv_outlined,
          message: tr.player.lineGone,
        ),
      );
    }
    final all = ref.watch(xtreamChannelsProvider(account)).value ?? const [];
    final favourites = ref.watch(favoritesProvider);
    final channels = [
      for (final c in all)
        if (widget.favourites
            ? favourites.contains(
                FavoriteItem(
                  kind: FavoriteKind.channel,
                  sourceId: account.id,
                  itemId: c.streamId,
                ).key,
              )
            : widget.categoryId == null || c.categoryId == widget.categoryId)
          c,
    ];

    return Scaffold(
      backgroundColor: t.bg,
      appBar: appBar,
      body: LayoutBuilder(
        builder: (context, box) {
          _visibleMinutes = ((box.maxWidth - _nameWidth) / _px).clamp(
            30,
            _span.inMinutes.toDouble(),
          );
          return GestureDetector(
            onHorizontalDragUpdate: (d) => _shiftBy(-d.delta.dx / _px),
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: _onKey,
              child: Column(
                children: [
                  _TimeHeader(
                    start: _start,
                    offset: _offset,
                    onEarlier: () => _shiftBy(-_step.inMinutes.toDouble()),
                    onLater: () => _shiftBy(_step.inMinutes.toDouble()),
                  ),
                  Expanded(
                    child: channels.isEmpty
                        ? LibraryEmptyState(
                            icon: Icons.live_tv_outlined,
                            message: tr.liveTv.noChannels,
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 28),
                            itemCount: channels.length,
                            itemBuilder: (context, i) => _GridRow(
                              account: account,
                              channel: channels[i],
                              start: _start,
                              offset: _offset,
                              autofocus: i == 0,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The time labels, moving with the grid, and earlier / later buttons for a
/// pointer (a remote uses Left and Right on a row instead).
class _TimeHeader extends StatelessWidget {
  const _TimeHeader({
    required this.start,
    required this.offset,
    required this.onEarlier,
    required this.onLater,
  });

  final DateTime start;
  final ValueNotifier<double> offset;
  final VoidCallback onEarlier;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final loc = MaterialLocalizations.of(context);
    final slots = _span.inMinutes ~/ _step.inMinutes;
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          SizedBox(
            width: _nameWidth,
            child: Row(
              children: [
                IconButton(
                  tooltip: tr.liveTv.guide.earlier,
                  icon: Icon(Icons.chevron_left, color: t.inkDim),
                  onPressed: onEarlier,
                ),
                IconButton(
                  tooltip: tr.liveTv.guide.later,
                  icon: Icon(Icons.chevron_right, color: t.inkDim),
                  onPressed: onLater,
                ),
              ],
            ),
          ),
          Expanded(
            child: ClipRect(
              child: ValueListenableBuilder<double>(
                valueListenable: offset,
                builder: (context, value, _) => OverflowBox(
                  alignment: Alignment.centerLeft,
                  maxWidth: double.infinity,
                  child: Transform.translate(
                    offset: Offset(-value * _px, 0),
                    child: Row(
                      children: [
                        for (var i = 0; i < slots; i++)
                          SizedBox(
                            width: _step.inMinutes * _px,
                            child: Text(
                              loc.formatTimeOfDay(
                                TimeOfDay.fromDateTime(
                                  start.add(_step * i),
                                ),
                              ),
                              style: TextStyle(color: t.inkDim, fontSize: 12.5),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GridRow extends ConsumerWidget {
  const _GridRow({
    required this.account,
    required this.channel,
    required this.start,
    required this.offset,
    this.autofocus = false,
  });

  final XtreamAccount account;
  final XtreamChannel channel;
  final DateTime start;
  final ValueNotifier<double> offset;
  final bool autofocus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RelayTheme.of(context);
    final loc = MaterialLocalizations.of(context);
    final tagged = channel.epgChannelId != null;
    final guide = tagged
        ? ref.watch(
            panelShortEpgProvider((
              account: account,
              streamId: channel.streamId,
              limit: 12,
            )),
          )
        : const AsyncData<List<XtreamProgramme>>([]);
    final list = [
      for (final p in guide.value ?? const <XtreamProgramme>[])
        if (!isPlaceholderTitle(p.title)) p,
    ];
    final startUtc = start.toUtc();
    final end = startUtc.add(_span);
    final now = DateTime.now().toUtc();
    double x(DateTime d) =>
        d.difference(startUtc).inSeconds / 60 * _px;

    Widget lane;
    if (guide.isLoading) {
      lane = const SizedBox.shrink();
    } else if (list.isEmpty) {
      lane = Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Text(
            tr.liveTv.guide.noneShort,
            style: TextStyle(color: t.inkDim, fontSize: 12.5),
          ),
        ),
      );
    } else {
      lane = ClipRect(
        child: ValueListenableBuilder<double>(
          valueListenable: offset,
          builder: (context, value, _) => OverflowBox(
            alignment: Alignment.centerLeft,
            maxWidth: double.infinity,
            child: Transform.translate(
              offset: Offset(-value * _px, 0),
              child: SizedBox(
                width: _span.inMinutes * _px,
                height: 52,
                child: Stack(
                  children: [
                    for (final p in list)
                      if (p.stop.isAfter(startUtc) && p.start.isBefore(end))
                        Positioned(
                          left: x(p.start).clamp(0, double.infinity),
                          width: (x(p.stop.isBefore(end) ? p.stop : end) -
                                  x(p.start).clamp(0, double.infinity))
                              .clamp(4, double.infinity),
                          top: 4,
                          bottom: 4,
                          child: _Cell(
                            programme: p,
                            onNow: !p.start.isAfter(now) && p.stop.isAfter(now),
                            time: loc.formatTimeOfDay(
                              TimeOfDay.fromDateTime(p.start.toLocal()),
                            ),
                          ),
                        ),
                    if (now.isAfter(startUtc) && now.isBefore(end))
                      Positioned(
                        left: x(now),
                        top: 0,
                        bottom: 0,
                        child: Container(width: 2, color: t.accent),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: RelayTappable(
        borderRadius: 8,
        autofocus: autofocus,
        onTap: () =>
            context.push('/live/${account.id}/${channel.streamId}/guide'),
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              SizedBox(
                width: _nameWidth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    channel.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Expanded(child: lane),
            ],
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.programme,
    required this.onNow,
    required this.time,
  });

  final XtreamProgramme programme;
  final bool onNow;
  final String time;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    return Container(
      margin: const EdgeInsets.only(right: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: onNow ? t.surface : t.bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: onNow ? t.accent : t.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            programme.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            time,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: TextStyle(color: t.inkDim, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
