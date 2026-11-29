import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/search/brave_search.dart';
import '../ai/ai_controller.dart';
import '../whats_on/whats_on_controller.dart';
import '../../i18n/strings.g.dart';

/// Settings -> AI features -> Web search: the Brave Search key What's on
/// needs (#50).
///
/// Its own section under the AI provider rather than part of it: it is a
/// different service with its own bill, and it is useless without a
/// provider to read the results, which this says when there is none. The
/// key is tried with one search before it is kept, as the AI key is tried
/// before it is (ai_controller.dart).
class WebSearchSection extends ConsumerStatefulWidget {
  const WebSearchSection({super.key});

  @override
  ConsumerState<WebSearchSection> createState() => _WebSearchSectionState();
}

class _WebSearchSectionState extends ConsumerState<WebSearchSection> {
  final _key = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(braveKeyProvider.notifier).save(_key.text);
      if (!mounted) return;
      _key.clear();
      setState(() => _busy = false);
    } on WebSearchException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final key = ref.watch(braveKeyProvider).value;
    final setup = ref.watch(aiSetupProvider).value;
    final hasAi = setup != null;
    final isGemini = setup?.config.isGemini ?? false;
    final dim = TextStyle(color: t.inkDim, fontSize: 13, height: 1.55);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr.whatsOn.settings.title,
          style: TextStyle(
            color: t.ink,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(tr.whatsOn.settings.intro, style: dim),
        if (!hasAi) ...[
          const SizedBox(height: 6),
          Text(tr.whatsOn.settings.needsAi, style: dim),
        ],
        // With Gemini, What's on searches Google itself (gemini_grounded.dart)
        // and a Brave key is neither needed nor used.
        if (isGemini) ...[
          const SizedBox(height: 6),
          Text(tr.whatsOn.settings.gemini, style: dim),
        ],
        const SizedBox(height: 12),
        if (key != null)
          RelaySurface(
            child: Row(
              children: [
                Icon(Icons.check_circle, color: t.accent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr.whatsOn.settings.saved,
                    style: TextStyle(color: t.ink, fontSize: 14),
                  ),
                ),
                RelayFocusHalo(
                  borderRadius: BorderRadius.circular(10),
                  child: TextButton(
                    onPressed: () =>
                        ref.read(braveKeyProvider.notifier).remove(),
                    child: Text(
                      tr.whatsOn.settings.remove,
                      style: TextStyle(color: t.inkDim),
                    ),
                  ),
                ),
              ],
            ),
          )
        else ...[
          RelayTypeOnSelect(
            builder: (context, readOnly, onTap) => TextField(
              readOnly: readOnly,
              onTap: onTap,
              controller: _key,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              style: TextStyle(color: t.ink),
              decoration: InputDecoration(
                labelText: tr.whatsOn.settings.keyLabel,
                labelStyle: TextStyle(color: t.inkDim),
                filled: true,
                fillColor: t.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: t.line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: t.line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: t.accent),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(tr.whatsOn.settings.cost, style: dim),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: t.ink, fontSize: 13)),
          ],
          const SizedBox(height: 12),
          RelayButton(
            label: _busy
                ? tr.whatsOn.settings.checking
                : tr.whatsOn.settings.save,
            onPressed: _busy ? null : _save,
          ),
        ],
      ],
    );
  }
}
