import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/error_text.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';

class TranslationScreen extends StatefulWidget {
  const TranslationScreen({super.key});

  @override
  State<TranslationScreen> createState() => _TranslationScreenState();
}

class _TranslationScreenState extends State<TranslationScreen> {
  TranslationState? _state;
  String? _error;
  bool _loading = true;
  String? _busyKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final state = await context.read<AppState>().api.getTranslation();
      if (!mounted) return;
      setState(() {
        _state = state;
        _loading = false;
      });
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
      }
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = errorText(context, e);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = errorText(context, e);
      });
    }
  }

  Future<void> _setPair(String key, bool enabled) async {
    if (_busyKey != null) return;
    final l = AppLocalizations.of(context);
    final api = context.read<AppState>().api;
    setState(() => _busyKey = key);
    try {
      final updated = await api.setTranslationPair(key, enabled);
      if (!mounted) return;
      setState(() {
        _state = updated;
        _busyKey = null;
      });
      AppSnack.show(context, l.pairUpdated);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() => _busyKey = null);
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
      } else if (mounted) {
        AppSnack.show(context, errorText(context, e), error: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyKey = null);
      AppSnack.show(context, errorText(context, e), error: true);
    }
  }

  Future<void> _setProvider(String provider) async {
    if (_busyKey != null) return;
    final l = AppLocalizations.of(context);
    final api = context.read<AppState>().api;
    setState(() => _busyKey = 'provider:$provider');
    try {
      final updated = await api.setTranslationProvider(provider);
      if (!mounted) return;
      setState(() {
        _state = updated;
        _busyKey = null;
      });
      AppSnack.show(context, l.providerUpdated);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() => _busyKey = null);
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
      } else if (mounted) {
        AppSnack.show(context, errorText(context, e), error: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyKey = null);
      AppSnack.show(context, errorText(context, e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = _state;
    return GlassScaffold(
      title: l.translationTitle,
      subtitle: l.translationSubtitle,
      onBack: () => Navigator.of(context).maybePop(),
      actions: [SquareIconButton(icon: Icons.refresh, tooltip: l.refresh, onTap: _load)],
      child: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : state == null
                  ? EmptyView(message: l.emptyData)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GlassCard(
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                          child: Row(
                            children: [
                              StatusLight(on: state.serviceAvailable, onColor: AppColors.ok, size: 12, pulse: state.serviceAvailable),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(l.translationServiceLabel.toUpperCase(), style: const TextStyle(fontSize: 10.5, letterSpacing: 2.0, color: AppColors.muted, fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 6),
                                    Text(
                                      state.serviceAvailable ? l.statusAvailable : l.statusUnavailable,
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: state.serviceAvailable ? AppColors.ink : AppColors.accentSoft),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                providerLabel(l, state.provider),
                                style: const TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        GlassCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (var i = 0; i < state.pairs.length; i++) ...[
                                _PairRow(
                                  pair: state.pairs[i],
                                  label: pairLabel(l, state.pairs[i].key),
                                  l: l,
                                  busy: _busyKey == state.pairs[i].key,
                                  disabled: _busyKey != null,
                                  onChanged: (value) => _setPair(state.pairs[i].key, value),
                                ),
                                if (i < state.pairs.length - 1) const Divider(),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 30),
                        Text(l.translationProvider.toUpperCase(), style: const TextStyle(fontSize: 10.5, letterSpacing: 2.2, fontWeight: FontWeight.w700, color: AppColors.muted)),
                        const SizedBox(height: 12),
                        GlassCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (var i = 0; i < state.availableProviders.length; i++) ...[
                                _ProviderRow(
                                  id: state.availableProviders[i],
                                  selected: state.provider == state.availableProviders[i],
                                  label: providerLabel(l, state.availableProviders[i]),
                                  description: providerDescription(l, state.availableProviders[i]),
                                  busy: _busyKey == 'provider:${state.availableProviders[i]}',
                                  disabled: _busyKey != null,
                                  onTap: () => _setProvider(state.availableProviders[i]),
                                ),
                                if (i < state.availableProviders.length - 1) const Divider(),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(l.providerLlmDesc, style: const TextStyle(color: AppColors.faint, fontSize: 12, height: 1.5)),
                      ],
                    ),
    );
  }
}

class _PairRow extends StatelessWidget {
  const _PairRow({required this.pair, required this.label, required this.l, required this.busy, required this.disabled, required this.onChanged});

  final TranslationPair pair;
  final String label;
  final AppLocalizations l;
  final bool busy;
  final bool disabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final lights = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _LightLabel(on: pair.serviceAvailable, color: AppColors.ok, label: l.pairLightAvailable),
        const SizedBox(width: 16),
        _LightLabel(on: pair.enabled, color: AppColors.accent, label: l.pairLightEnabled),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 9),
                lights,
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (busy)
            const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 1.8))
          else
            SquareToggle(value: pair.enabled, semanticLabel: label, onChanged: disabled ? null : onChanged),
        ],
      ),
    );
  }
}

class _LightLabel extends StatelessWidget {
  const _LightLabel({required this.on, required this.color, required this.label});

  final bool on;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StatusLight(on: on, onColor: color, size: 8),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
      ],
    );
  }
}

class _ProviderRow extends StatefulWidget {
  const _ProviderRow({required this.id, required this.selected, required this.label, required this.description, required this.busy, required this.disabled, required this.onTap});

  final String id;
  final bool selected;
  final String label;
  final String description;
  final bool busy;
  final bool disabled;
  final VoidCallback onTap;

  @override
  State<_ProviderRow> createState() => _ProviderRowState();
}

class _ProviderRowState extends State<_ProviderRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final enabled = !widget.disabled && !widget.selected;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled && !widget.busy ? widget.onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          color: _hover && enabled ? Colors.white.withValues(alpha: 0.045) : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  border: Border.all(color: widget.selected ? AppColors.accent : AppColors.glassBorder, width: widget.selected ? 2 : 1),
                  color: widget.selected ? AppColors.accent : Colors.transparent,
                ),
                child: widget.selected ? const Center(child: SizedBox(width: 6, height: 6, child: ColoredBox(color: Colors.white))) : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: widget.selected ? AppColors.ink : AppColors.ink.withValues(alpha: 0.9))),
                    const SizedBox(height: 4),
                    Text(widget.description, style: const TextStyle(color: AppColors.muted, fontSize: 12, height: 1.4)),
                  ],
                ),
              ),
              if (widget.busy) ...[const SizedBox(width: 10), const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 1.6))],
            ],
          ),
        ),
      ),
    );
  }
}

String pairLabel(AppLocalizations l, String key) {
  switch (key) {
    case 'en-zh':
      return l.pairEnZh;
    case 'en-ja':
      return l.pairEnJa;
    case 'en-ko':
      return l.pairEnKo;
    case 'zh-ja':
      return l.pairZhJa;
    case 'zh-ko':
      return l.pairZhKo;
    case 'ja-ko':
      return l.pairJaKo;
    default:
      return key;
  }
}

String providerLabel(AppLocalizations l, String id) {
  switch (id) {
    case 'auto':
      return l.providerAuto;
    case 'google-dict':
      return l.providerGoogleDict;
    case 'google-gtx':
      return l.providerGoogleGtx;
    case 'mymemory':
      return l.providerMyMemory;
    case 'llm':
      return l.providerLlm;
    default:
      return id;
  }
}

String providerDescription(AppLocalizations l, String id) {
  switch (id) {
    case 'auto':
      return l.providerAutoDesc;
    case 'google-dict':
      return l.providerGoogleDictDesc;
    case 'google-gtx':
      return l.providerGoogleGtxDesc;
    case 'mymemory':
      return l.providerMyMemoryDesc;
    case 'llm':
      return l.providerLlmDesc;
    default:
      return '';
  }
}
