import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/relay_theme.dart';
import '../../core/theme/relay_widgets.dart';
import '../../data/ai/ai_provider.dart';
import '../../data/ai/model_list.dart';
import '../../data/ai/text_client.dart';
import '../ai/ai_controller.dart';
import '../whats_on/whats_on_controller.dart' show whatsOnAvailableProvider;
import 'tv_guide_section.dart';
import '../../i18n/strings.g.dart';

/// Settings -> AI features: your AI providers, as many as you like, and what
/// each feature may send them.
///
/// The list is the order they are tried in: the first answers, and if it does
/// not (a rate limit, a timeout, an empty reply) the next is asked
/// (fallback_client.dart). Until 2026-11-29 this was one provider and a
/// separate "backup" section; a person adding a second one should not have to
/// know there was a difference.
///
/// Everything here reads and writes real state: a provider is tried before it
/// is saved, its key goes to secure storage, and a consent row is the thing
/// `ensureAiConsent` checks. The model is picked from a list, with a default
/// that is known to work (ai_provider.dart), because nobody should have to
/// know a model's id.
class AiPane extends ConsumerStatefulWidget {
  const AiPane({super.key});

  @override
  ConsumerState<AiPane> createState() => _AiPaneState();
}

class _AiPaneState extends ConsumerState<AiPane> {
  AiPreset _preset = AiPreset.values.first;
  final _baseUrl = TextEditingController(text: AiPreset.values.first.baseUrl);
  final _model = TextEditingController(text: AiPreset.values.first.model);
  final _key = TextEditingController();

  /// The provider's own list, once loaded; until then the preset's default.
  List<String>? _models;
  String? _modelsNote;
  bool _loadingModels = false;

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

  void _choose(AiPreset preset) => setState(() {
    _preset = preset;
    _baseUrl.text = preset.baseUrl;
    _model.text = preset.model;
    _models = null;
    _modelsNote = null;
    _error = null;
  });

  Future<void> _loadModels() async {
    if (_loadingModels) return;
    setState(() {
      _loadingModels = true;
      _modelsNote = null;
      _error = null;
    });
    try {
      final ids = await fetchModelIds(
        baseUrl: AiProviderConfig.normaliseBaseUrl(_baseUrl.text),
        apiKey: _key.text.trim(),
        freeFirst: _preset.listsPrices,
      );
      if (!mounted) return;
      setState(() {
        _loadingModels = false;
        _models = ids.isEmpty ? null : ids;
        _modelsNote = ids.isEmpty
            ? tr.settings.ai.modelsNone
            : tr.settings.ai.modelsLoaded(n: ids.length);
        // Keep what is picked if the provider offers it; otherwise offer the
        // first rather than leave a model the provider does not know.
        if (ids.isNotEmpty && !ids.contains(_model.text.trim())) {
          _model.text = ids.first;
        }
      });
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingModels = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingModels = false;
        _error = tr.ai.errors.unreachable;
      });
    }
  }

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
    } catch (_) {
      // Anything unforeseen still ends the wait.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = tr.ai.errors.unreachable;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final chain = ref.watch(aiChainProvider);
    // Watched so a backup being read from storage rebuilds the list.
    ref.watch(aiBackupsProvider);
    final showForm = chain.isEmpty || _open;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr.settings.ai.intro,
          style: TextStyle(color: t.inkDim, fontSize: 13.5, height: 1.6),
        ),
        const SizedBox(height: 18),
        if (chain.isNotEmpty) ...[
          for (final (i, setup) in chain.indexed) ...[
            _ProviderCard(
              number: i + 1,
              setup: setup,
              onRemove: () =>
                  ref.read(aiBackupsProvider.notifier).removeProvider(i),
            ),
            const SizedBox(height: 10),
          ],
          if (chain.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                tr.settings.ai.order,
                style: TextStyle(color: t.inkDim, fontSize: 12.5, height: 1.5),
              ),
            ),
        ],
        if (showForm)
          ..._form(context)
        else
          Align(
            alignment: Alignment.centerLeft,
            child: RelayButton(
              label: tr.settings.ai.addAi,
              onPressed: () => setState(() => _open = true),
            ),
          ),
        if (chain.isNotEmpty) ...[
          const SizedBox(height: 26),
          ..._consent(context, chain),
        ],
        // What's on (#50): the guide it reads. Not an AI setting, but it has
        // lived here since the feature was added, beside the consent it
        // needs.
        const SizedBox(height: 28),
        const TvGuideSection(),
      ],
    );
  }

  List<Widget> _form(BuildContext context) {
    final t = RelayTheme.of(context);
    final local = isPrivateHost(Uri.tryParse(_baseUrl.text)?.host ?? '');
    final models = _models ?? [if (_preset.model.isNotEmpty) _preset.model];

    return [
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final p in AiPreset.values)
            _Pill(label: p.label, on: p == _preset, onTap: () => _choose(p)),
        ],
      ),
      if (_preset.hint != null) ...[
        const SizedBox(height: 10),
        Text(
          _preset.hint!,
          style: TextStyle(color: t.inkDim, fontSize: 12.5, height: 1.5),
        ),
      ],
      const SizedBox(height: 16),
      _field(
        tr.settings.ai.address,
        _baseUrl,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      _field(
        local ? tr.settings.ai.keyOptional : tr.settings.ai.key,
        _key,
        obscure: true,
      ),
      const SizedBox(height: 12),
      // A drop-down you can also type into: a default that works, the
      // provider's own list once loaded, and any id typed by hand.
      LayoutBuilder(
        builder: (context, box) => DropdownMenu<String>(
          // Rebuilt when the list changes, so the entries follow it.
          key: ValueKey('${_preset.name}-${models.length}'),
          controller: _model,
          width: box.maxWidth,
          label: Text(tr.settings.ai.model),
          hintText: tr.settings.ai.modelHint,
          enableFilter: true,
          requestFocusOnTap: true,
          menuHeight: 320,
          textStyle: TextStyle(color: t.ink),
          dropdownMenuEntries: [
            for (final m in models) DropdownMenuEntry(value: m, label: m),
          ],
          onSelected: (m) {
            if (m != null) setState(() => _model.text = m);
          },
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          RelayButton(
            label: _loadingModels
                ? tr.settings.ai.loadingModels
                : tr.settings.ai.loadModels,
            onPressed: _loadingModels ? null : _loadModels,
          ),
          if (_modelsNote != null)
            Text(
              _modelsNote!,
              style: TextStyle(color: t.inkDim, fontSize: 12.5),
            ),
        ],
      ),
      if (_error != null) ...[
        const SizedBox(height: 10),
        Text(
          _error!,
          style: TextStyle(color: t.accent, fontSize: 13, height: 1.5),
        ),
      ],
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: RelayButton(
          label: _busy ? tr.settings.ai.trying : tr.settings.ai.testAndSave,
          onPressed: _busy ? null : _add,
        ),
      ),
    ];
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool obscure = false,
    ValueChanged<String>? onChanged,
  }) {
    final t = RelayTheme.of(context);
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c),
    );
    return RelayFieldTraversal(
      child: TextField(
        controller: controller,
        obscureText: obscure,
        autocorrect: false,
        enableSuggestions: false,
        onChanged: onChanged,
        textInputAction: TextInputAction.next,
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
  }

  /// What each feature may send, once, for every provider in the list: one
  /// switch grants or revokes all of them, matching the one dialog that names
  /// them all ([ensureAiConsent]).
  List<Widget> _consent(BuildContext context, List<AiSetup> chain) {
    final t = RelayTheme.of(context);
    final configs = [for (final s in chain) s.config];
    // Rebuilds when a consent changes.
    ref.watch(aiConsentProvider);
    final consent = ref.read(aiConsentProvider.notifier);
    final hasWhatsOn = ref.watch(whatsOnAvailableProvider);
    final allLocal = configs.every((c) => c.isLocal);
    final names = configs.map((c) => c.displayName).join(', ');

    return [
      Text(
        tr.settings.ai.maySend,
        style: TextStyle(
          color: t.ink,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 10),
      if (allLocal)
        Text(
          tr.settings.ai.localNoConsent,
          style: TextStyle(color: t.inkDim, fontSize: 13, height: 1.55),
        ),
      if (allLocal) const SizedBox(height: 10),
      if (!allLocal)
        for (final feature in AiFeature.values)
          // What's on only once it can run: a consent row for a feature that
          // cannot be used would advertise it.
          if (feature != AiFeature.whatsOn || hasWhatsOn) ...[
            _ConsentRow(
              feature: feature,
              providerName: names,
              grantedAt: _earliestGrant(consent, feature, configs),
              onChanged: (allow) async {
                for (final c in configs) {
                  if (allow) {
                    await consent.grant(feature, c);
                  } else {
                    await consent.revoke(feature, c);
                  }
                }
              },
            ),
            const SizedBox(height: 10),
          ],
    ];
  }

  /// When the feature was allowed for every provider that needs asking, or
  /// null if any is still waiting (that provider would be asked next time).
  DateTime? _earliestGrant(
    AiConsentController consent,
    AiFeature feature,
    List<AiProviderConfig> configs,
  ) {
    DateTime? earliest;
    for (final c in configs) {
      if (c.isLocal) continue;
      final at = consent.grantedAt(feature, c);
      if (at == null) return null;
      if (earliest == null || at.isBefore(earliest)) earliest = at;
    }
    return earliest;
  }
}

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    required this.number,
    required this.setup,
    required this.onRemove,
  });

  final int number;
  final AiSetup setup;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final config = setup.config;
    return RelaySurface(
      borderColor: config.isLocal ? null : t.accent,
      child: Row(
        children: [
          Text(
            '$number',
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
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        config.displayName,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      config.isLocal
                          ? tr.settings.ai.onNetwork
                          : tr.settings.ai.keySaved,
                      style: TextStyle(
                        color: config.isLocal ? t.inkDim : t.accent,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  config.model,
                  overflow: TextOverflow.ellipsis,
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
              onPressed: onRemove,
              child: Text(
                tr.settings.ai.remove,
                style: TextStyle(color: t.inkDim),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    return RelayTappable(
      borderRadius: 20,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: on ? t.accent : t.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? t.accent : t.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: on ? t.accentInk : t.inkDim,
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}

class _ConsentRow extends StatelessWidget {
  const _ConsentRow({
    required this.feature,
    required this.providerName,
    required this.grantedAt,
    required this.onChanged,
  });

  final AiFeature feature;
  final String providerName;
  final DateTime? grantedAt;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = RelayTheme.of(context);
    final allowed = grantedAt != null;
    return RelaySurface(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feature.label,
                  style: TextStyle(
                    color: t.ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    tr.settings.ai.sendsTo(
                      provider: providerName,
                      sends: feature.dataSent,
                    ),
                    ?feature.timing,
                  ].join(' '),
                  style: TextStyle(
                    color: t.inkDim,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  allowed
                      ? tr.settings.ai.allowedOn(
                          date: grantedAt!.toLocal().toString().substring(0, 10),
                        )
                      : tr.settings.ai.notAllowed,
                  style: TextStyle(
                    color: allowed ? t.accent : t.inkDim,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _Pill(
            label: allowed ? tr.settings.ai.switchOff : tr.settings.ai.allow,
            on: false,
            onTap: () => onChanged(!allowed),
          ),
        ],
      ),
    );
  }
}
