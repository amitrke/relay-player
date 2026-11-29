import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/ai/ai_provider.dart';
import '../../data/ai/text_client.dart';
import '../ai/ai_controller.dart';
import '../../i18n/strings.g.dart';

/// Settings -> AI features -> Backup providers: more than one provider active,
/// tried in order (fallback_client.dart).
///
/// Shown only once a main provider is set. Each backup is tried with a
/// one-word request before it is kept, like the main one. Whether a feature
/// may send to a backup is part of the same consent as the main provider's
/// (the dialog names every provider), so there are no extra switches here.
class AiBackupsSection extends ConsumerStatefulWidget {
  const AiBackupsSection({super.key});

  @override
  ConsumerState<AiBackupsSection> createState() => _AiBackupsSectionState();
}

class _AiBackupsSectionState extends ConsumerState<AiBackupsSection> {
  AiPreset _preset = AiPreset.openRouter;
  final _baseUrl = TextEditingController(text: AiPreset.openRouter.baseUrl);
  final _model = TextEditingController(text: AiPreset.openRouter.model);
  final _key = TextEditingController();
  bool _open = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _baseUrl.dispose();
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  void _choose(AiPreset p) => setState(() {
    _preset = p;
    _baseUrl.text = p.baseUrl;
    _model.text = p.model;
    _error = null;
  });

  Future<void> _add() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(aiBackupsProvider.notifier)
          .add(
            AiProviderConfig(
              preset: _preset,
              baseUrl: AiProviderConfig.normaliseBaseUrl(_baseUrl.text),
              model: _model.text.trim(),
            ),
            _key.text,
          );
      if (!mounted) return;
      _key.clear();
      setState(() {
        _busy = false;
        _open = false;
      });
    } on AiException catch (e) {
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
    final backups = ref.watch(aiBackupsProvider).value ?? const <AiSetup>[];
    final dim = TextStyle(color: t.inkDim, fontSize: 13, height: 1.55);
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c),
    );
    Widget field(
      String label,
      TextEditingController c, {
      bool obscure = false,
    }) => RelayTypeOnSelect(
      builder: (context, readOnly, onTap) => TextField(
        readOnly: readOnly,
        onTap: onTap,
        controller: c,
        obscureText: obscure,
        autocorrect: false,
        enableSuggestions: false,
        style: TextStyle(color: t.ink),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: t.inkDim),
          filled: true,
          fillColor: t.surface,
          border: border(t.line),
          enabledBorder: border(t.line),
          focusedBorder: border(t.accent),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr.settings.ai.backups.title,
          style: TextStyle(
            color: t.ink,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(tr.settings.ai.backups.intro, style: dim),
        const SizedBox(height: 12),
        for (final (i, b) in backups.indexed) ...[
          RelaySurface(
            child: Row(
              children: [
                Text(
                  '${i + 2}',
                  style: TextStyle(
                    color: t.inkDim,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.config.displayName,
                        style: TextStyle(
                          color: t.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        b.config.model,
                        style: TextStyle(
                          color: t.inkDim,
                          fontSize: 12,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
                RelayFocusHalo(
                  borderRadius: BorderRadius.circular(10),
                  child: TextButton(
                    onPressed: () =>
                        ref.read(aiBackupsProvider.notifier).removeAt(i),
                    child: Text(
                      tr.settings.ai.backups.remove,
                      style: TextStyle(color: t.inkDim),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (!_open && backups.length < AiBackupsController.maxBackups)
          Align(
            alignment: Alignment.centerLeft,
            child: RelayButton(
              label: tr.settings.ai.backups.add,
              onPressed: () => setState(() => _open = true),
            ),
          ),
        if (_open) ...[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final p in AiPreset.values)
                RelayTappable(
                  borderRadius: 20,
                  onTap: () => _choose(p),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: p == _preset ? t.accent : t.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: p == _preset ? t.accent : t.line,
                      ),
                    ),
                    child: Text(
                      p.label,
                      style: TextStyle(
                        color: p == _preset ? t.accentInk : t.inkDim,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          field(tr.settings.ai.address, _baseUrl),
          const SizedBox(height: 10),
          field(tr.settings.ai.model, _model),
          const SizedBox(height: 10),
          field(tr.settings.ai.keyOptional, _key, obscure: true),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: t.accent, fontSize: 13)),
          ],
          const SizedBox(height: 12),
          RelayButton(
            label: _busy ? tr.settings.ai.trying : tr.settings.ai.testAndSave,
            onPressed: _busy ? null : _add,
          ),
        ],
      ],
    );
  }
}
