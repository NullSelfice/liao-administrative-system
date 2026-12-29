import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/error_text.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';

class OctoberScreen extends StatefulWidget {
  const OctoberScreen({super.key});

  @override
  State<OctoberScreen> createState() => _OctoberScreenState();
}

class _OctoberScreenState extends State<OctoberScreen> {
  OctoberState? _state;
  String? _error;
  bool _loading = true;
  bool _busy = false;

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
      final state = await context.read<AppState>().api.getOctober();
      if (!mounted) return;
      setState(() {
        _state = state;
        _loading = false;
      });
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
        return;
      }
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

  Future<void> _toggle(bool enabled) async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    final state = context.read<AppState>();
    setState(() => _busy = true);
    try {
      final updated = await state.api.toggleOctober(enabled);
      if (!mounted) return;
      setState(() {
        _state = updated;
        _busy = false;
      });
      AppSnack.show(context, enabled ? l.octoberUpdatedOn : l.octoberUpdatedOff);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e.statusCode == 401) {
        await state.retrySession();
      } else if (mounted) {
        AppSnack.show(context, e.code == 'OCTOBER_TOGGLE_FAILED' ? l.octoberToggleFailed : errorText(context, e), error: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppSnack.show(context, errorText(context, e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = _state;
    final isOwner = context.watch<AppState>().user?.isOwner == true;
    return GlassScaffold(
      title: l.octoberTitle,
      subtitle: l.octoberSubtitle,
      onBack: () => Navigator.of(context).maybePop(),
      actions: [SquareIconButton(icon: Icons.refresh, tooltip: l.refresh, onTap: _load)],
      child: _loading
          ? const LoadingView()
          : _error != null && state == null
              ? ErrorView(message: _error!, onRetry: _load)
              : state == null
                  ? EmptyView(message: l.emptyData)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GlassCard(
                          padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  StatusLight(on: state.available, onColor: AppColors.accent, size: 13, pulse: state.available),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(l.octoberTitle.toUpperCase(), style: const TextStyle(fontSize: 10.5, letterSpacing: 2.2, fontWeight: FontWeight.w700, color: AppColors.muted)),
                                        const SizedBox(height: 6),
                                        Text(
                                          state.available ? l.octoberAvailable : l.octoberUnavailable,
                                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: state.available ? AppColors.ink : AppColors.accentSoft),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),
                              const Divider(),
                              const SizedBox(height: 16),
                              _OctoberComponentRow(
                                label: l.octoberCitizen,
                                active: state.citizenActive,
                                enabled: state.citizenEnabled,
                                l: l,
                              ),
                              const SizedBox(height: 12),
                              _OctoberComponentRow(
                                label: l.octoberDailyTimer,
                                active: state.dailyTimerActive,
                                enabled: state.dailyTimerEnabled,
                                l: l,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        GlassCard(
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(state.available ? l.octoberToggleOff : l.octoberToggleOn, style: Theme.of(context).textTheme.titleMedium),
                                    if (!isOwner) ...[
                                      const SizedBox(height: 6),
                                      Text(l.octoberOwnerHint, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.45)),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              if (_busy)
                                const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                              else
                                SquareToggle(
                                  value: state.available,
                                  semanticLabel: l.octoberTitle,
                                  onChanged: isOwner ? _toggle : null,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
    );
  }
}

class _OctoberComponentRow extends StatelessWidget {
  const _OctoberComponentRow({required this.label, required this.active, required this.enabled, required this.l});

  final String label;
  final bool active;
  final bool enabled;
  final AppLocalizations l;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        StatusLight(on: active, onColor: AppColors.ok, size: 8),
        const SizedBox(width: 9),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600))),
        Text(
          '${active ? l.active : l.inactive} · ${enabled ? l.enabled : l.disabled}',
          style: TextStyle(color: active ? AppColors.muted : AppColors.accentSoft, fontSize: 12),
        ),
      ],
    );
  }
}
