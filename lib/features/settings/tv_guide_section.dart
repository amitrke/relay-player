import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/whats_on/web_result.dart';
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

  Future<void> _add() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(guideUrlsProvider.notifier).add(_url.text);
      if (!mounted) return;
      _url.clear();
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
