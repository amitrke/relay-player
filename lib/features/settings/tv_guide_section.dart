import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/whats_on/web_result.dart';
import '../../data/xtream/xtream_account_store.dart';
import '../advanced_sources/xtream_controller.dart';
import '../live_tv/panel_guide.dart';
import '../whats_on/guide_store.dart';
import '../../i18n/strings.g.dart';

/// Settings -> AI features -> TV guide: the XMLTV guide addresses What's on
/// reads (#50, §5, §21.6).
///
/// The person adds their own; the app ships none and suggests none (§8.3).
/// Each address is checked by reading its first bytes before it is kept, so a
/// mistyped address or a web page shows here and not as a lookup that finds
/// nothing. Shown by address host only: the full address can hold a username
/// and password, and a settings screen is something people photograph.
///
/// **One tap for the line's own guide (2026-12-08).** Where Live TV's
/// detection found that an account's panel has a guide (panel_guide.dart),
/// this offers to add that panel's `xmltv.php`. It is the person's own
/// account and their own provider's file, so nothing is suggested from
/// outside (§8.3). It is offered, never added on its own: the one panel
/// measured served 257 MB once unpacked, which a phone on mobile data or a
/// TV stick should not fetch unasked, and the copy says so.
class TvGuideSection extends ConsumerStatefulWidget {
  const TvGuideSection({super.key});

  @override
  ConsumerState<TvGuideSection> createState() => _TvGuideSectionState();
}

class _TvGuideSectionState extends ConsumerState<TvGuideSection> {
  final _url = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _add([String? url]) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(guideUrlsProvider.notifier).add(url ?? _url.text);
      if (!mounted) return;
      if (url == null) _url.clear();
      setState(() => _busy = false);
    } on WhatsOnException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (_) {
      // Anything unforeseen still ends the wait: a check that never reports
      // back looked like the app had hung.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = tr.whatsOn.guide.errors.unreachable;
      });
    }
  }

  Future<void> _addAccount(XtreamAccount account) async {
    final password = await ref
        .read(xtreamAccountStoreProvider)
        .password(account.id);
    if (password == null || !mounted) return;
    await _add(accountGuideUrl(account, password));
  }

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final urls = ref.watch(guideUrlsProvider).value ?? const <String>[];
    final dim = TextStyle(color: t.inkDim, fontSize: 13, height: 1.55);
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: c),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr.whatsOn.guide.title,
          style: TextStyle(
            color: t.ink,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(tr.whatsOn.guide.intro, style: dim),
        const SizedBox(height: 12),
        for (final account in ref.watch(xtreamAccountsProvider))
          if ((ref.watch(panelGuideAvailableProvider(account)).value ??
                  false) &&
              !urls.any((u) => isAccountGuide(u, account))) ...[
            RelaySurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.whatsOn.guide.fromAccount(name: account.name),
                    style: TextStyle(
                      color: t.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(tr.whatsOn.guide.fromAccountNote, style: dim),
                  const SizedBox(height: 10),
                  RelayButton(
                    label: _busy
                        ? tr.whatsOn.guide.checking
                        : tr.whatsOn.guide.useAccount,
                    onPressed: _busy ? null : () => _addAccount(account),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        for (final (i, url) in urls.indexed) ...[
          RelaySurface(
            child: Row(
              children: [
                Icon(Icons.check_circle, color: t.accent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    Uri.tryParse(url)?.host ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.ink, fontSize: 14),
                  ),
                ),
                RelayFocusHalo(
                  borderRadius: BorderRadius.circular(10),
                  child: TextButton(
                    onPressed: () =>
                        ref.read(guideUrlsProvider.notifier).removeAt(i),
                    child: Text(
                      tr.whatsOn.guide.remove,
                      style: TextStyle(color: t.inkDim),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        RelayTypeOnSelect(
          builder: (context, readOnly, onTap) => TextField(
            readOnly: readOnly,
            onTap: onTap,
            controller: _url,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => _add(),
            style: TextStyle(color: t.ink),
            decoration: InputDecoration(
              labelText: tr.whatsOn.guide.addressLabel,
              labelStyle: TextStyle(color: t.inkDim),
              filled: true,
              fillColor: t.surface,
              border: border(t.line),
              enabledBorder: border(t.line),
              focusedBorder: border(t.accent),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(tr.whatsOn.guide.size, style: dim),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: t.ink, fontSize: 13)),
        ],
        const SizedBox(height: 12),
        RelayButton(
          label: _busy ? tr.whatsOn.guide.checking : tr.whatsOn.guide.add,
          onPressed: _busy ? null : _add,
        ),
      ],
    );
  }
}

/// The panel's own XMLTV export for [account]: `{host}/xmltv.php` with the
/// line's login, as Xtream panels serve it (§4).
String accountGuideUrl(XtreamAccount account, String password) => Uri.parse(
  '${account.host}/xmltv.php',
).replace(
  queryParameters: {'username': account.username, 'password': password},
).toString();

/// Whether [url] is [account]'s own guide, already added, by host, path and
/// username (the password is not compared: it may have been changed since).
bool isAccountGuide(String url, XtreamAccount account) {
  final u = Uri.tryParse(url);
  final h = Uri.tryParse(account.host);
  if (u == null || h == null) return false;
  return u.host == h.host &&
      u.port == h.port &&
      u.path.endsWith('/xmltv.php') &&
      u.queryParameters['username'] == account.username;
}
