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

  Future<void> _toggleMaster(bool enabled) async {
    final l = AppLocalizations.of(context);
    await _runToggle(
      'master',
      (api) => api.toggleOctober(enabled),
      successMessage: enabled ? l.octoberUpdatedOn : l.octoberUpdatedOff,
    );
  }

  Future<void> _toggleTownWatch(bool enabled) => _runToggle(
        'townwatch',
        (api) => api.toggleOctoberTownWatch(enabled),
        successMessage: AppLocalizations.of(context).octoberSettingUpdated,
      );

  Future<void> _toggleReport(bool enabled) => _runToggle(
        'report',
        (api) => api.toggleOctoberReport(enabled),
        successMessage: AppLocalizations.of(context).octoberSettingUpdated,
      );

  Future<void> _toggleResponder(bool enabled) => _runToggle(
        'responder',
        (api) => api.toggleOctoberResponder(enabled),
        successMessage: AppLocalizations.of(context).octoberSettingUpdated,
      );

  Future<void> _runToggle(
    String key,
    Future<OctoberState> Function(ApiClient api) action, {
    required String successMessage,
  }) async {
    if (_busyKey != null) return;
    final l = AppLocalizations.of(context);
    final app = context.read<AppState>();
    setState(() => _busyKey = key);
    try {
      final updated = await action(app.api);
      if (!mounted) return;
      setState(() => _state = updated);
      AppSnack.show(context, successMessage);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await app.retrySession();
      } else if (mounted) {
        AppSnack.show(context, e.code == 'OCTOBER_TOGGLE_FAILED' ? l.octoberToggleFailed : errorText(context, e), error: true);
      }
    } catch (e) {
      if (!mounted) return;
      AppSnack.show(context, errorText(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _editTownWatchList() async {
    final state = _state;
    if (state == null) return;
    final l = AppLocalizations.of(context);
    final updated = await showDialog<OctoberState>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OctoberListEditDialog(
        title: l.octoberEditTownList,
        description: l.octoberTownListHint,
        initial: state.townWatchList,
        maxItems: 200,
        onSave: (items) => context.read<AppState>().api.updateOctoberTownWatchList(items),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _state = updated);
      AppSnack.show(context, l.octoberListUpdated);
    }
  }

  Future<void> _editNationWatchList() async {
    final state = _state;
    if (state == null) return;
    final l = AppLocalizations.of(context);
    final updated = await showDialog<OctoberState>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OctoberListEditDialog(
        title: l.octoberEditNationList,
        description: l.octoberNationListHint,
        initial: state.nations,
        maxItems: 200,
        onSave: (items) => context.read<AppState>().api.updateOctoberNations(items),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _state = updated);
      AppSnack.show(context, l.octoberListUpdated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = _state;
    final isOwner = context.watch<AppState>().user?.isOwner == true;
    final compact = MediaQuery.sizeOf(context).width < 560;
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
                          child: Row(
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
                                    const SizedBox(height: 6),
                                    Text(
                                      l.octoberReportDependencyHint,
                                      style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.45),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        GlassCard(
                          padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 22, vertical: 6),
                          child: Column(
                            children: [
                              _OctoberSwitchRow(
                                icon: Icons.power_settings_new,
                                title: l.octoberMaster,
                                subtitle: l.octoberMasterDesc,
                                status: state.available ? l.active : l.inactive,
                                active: state.available,
                                value: state.available,
                                onChanged: isOwner && _busyKey == null ? _toggleMaster : null,
                                busy: _busyKey == 'master',
                              ),
                              const Divider(),
                              _OctoberSwitchRow(
                                icon: Icons.location_city_outlined,
                                title: l.octoberTownWatch,
                                subtitle: l.octoberTownWatchDesc,
                                detail: _listDetail(
                                  l.octoberTownCount(state.townWatchList.length),
                                  state.townWatchList,
                                  l.emptyData,
                                ),
                                status: !state.townWatchEnabled
                                    ? l.disabled
                                    : (state.townWatchActive ? l.active : l.octoberWaitingReport),
                                active: state.townWatchActive,
                                value: state.townWatchEnabled,
                                onChanged: isOwner && _busyKey == null ? _toggleTownWatch : null,
                                busy: _busyKey == 'townwatch',
                                editTooltip: l.octoberEditTownList,
                                onEdit: isOwner && _busyKey == null ? _editTownWatchList : null,
                              ),
                              const Divider(),
                              _OctoberSwitchRow(
                                icon: Icons.summarize_outlined,
                                title: l.octoberReport,
                                subtitle: l.octoberReportDesc,
                                detail: _listDetail(
                                  l.octoberNationCount(state.nations.length),
                                  state.nations,
                                  l.emptyData,
                                ),
                                status: state.reportEnabled ? l.active : (state.dailyTimerEnabled ? l.inactive : l.disabled),
                                active: state.reportActive,
                                value: state.reportEnabled,
                                onChanged: isOwner && _busyKey == null ? _toggleReport : null,
                                busy: _busyKey == 'report',
                                editTooltip: l.octoberEditNationList,
                                onEdit: isOwner && _busyKey == null ? _editNationWatchList : null,
                              ),
                              const Divider(),
                              _OctoberSwitchRow(
                                icon: Icons.forum_outlined,
                                title: l.octoberResponder,
                                subtitle: l.octoberResponderDesc,
                                status: state.responderEnabled ? l.active : (state.citizenEnabled ? l.inactive : l.disabled),
                                active: state.responderActive,
                                value: state.responderEnabled,
                                onChanged: isOwner && _busyKey == null ? _toggleResponder : null,
                                busy: _busyKey == 'responder',
                              ),
                            ],
                          ),
                        ),
                        if (!isOwner) ...[
                          const SizedBox(height: 14),
                          Text(l.octoberOwnerHint, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.45)),
                        ],
                        const SizedBox(height: 14),
                        Text(
                          l.octoberTownWatchDependencyHint,
                          style: const TextStyle(color: AppColors.faint, fontSize: 11.5, height: 1.45),
                        ),
                      ],
                    ),
    );
  }

  String _listDetail(String count, List<String> items, String empty) {
    if (items.isEmpty) return '$count · $empty';
    return '$count · ${items.join('、')}';
  }
}

class _OctoberSwitchRow extends StatelessWidget {
  const _OctoberSwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.detail,
    required this.status,
    required this.active,
    required this.value,
    required this.onChanged,
    required this.busy,
    this.onEdit,
    this.editTooltip,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? detail;
  final String status;
  final bool active;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool busy;
  final VoidCallback? onEdit;
  final String? editTooltip;

  @override
  Widget build(BuildContext context) {
    final statusColor = active ? AppColors.ok : (onChanged != null ? AppColors.muted : AppColors.faint);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.glassBorder),
              color: Colors.white.withValues(alpha: 0.035),
            ),
            child: Icon(icon, size: 18, color: AppColors.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12, height: 1.4)),
                if (detail != null && detail!.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(detail!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.faint, fontSize: 11.5, height: 1.35)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(status, style: TextStyle(color: statusColor, fontSize: 11.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onEdit != null) ...[
                    SquareIconButton(icon: Icons.edit_outlined, tooltip: editTooltip, onTap: onEdit),
                    const SizedBox(width: 8),
                  ],
                  if (busy)
                    const SizedBox(width: 48, height: 26, child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))))
                  else
                    SquareToggle(value: value, semanticLabel: title, onChanged: onChanged),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class OctoberListEditDialog extends StatefulWidget {
  const OctoberListEditDialog({
    super.key,
    required this.title,
    required this.description,
    required this.initial,
    required this.maxItems,
    required this.onSave,
  });

  final String title;
  final String description;
  final List<String> initial;
  final int maxItems;
  final Future<OctoberState> Function(List<String> items) onSave;

  @override
  State<OctoberListEditDialog> createState() => _OctoberListEditDialogState();
}

class _OctoberListEditDialogState extends State<OctoberListEditDialog> {
  late final TextEditingController _controller;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial.join('\n'));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    final app = context.read<AppState>();
    final items = <String>[];
    final seen = <String>{};
    for (final line in _controller.text.split(RegExp(r'\r?\n'))) {
      final item = line.trim();
      if (item.isEmpty) continue;
      if (item.length > 64 || item.contains(RegExp(r'[\x00-\x1F\x7F]'))) {
        setState(() => _error = l.octoberListInvalid);
        return;
      }
      if (seen.add(item.toLowerCase())) items.add(item);
    }
    if (items.isEmpty) {
      setState(() => _error = l.octoberListEmpty);
      return;
    }
    if (items.length > widget.maxItems) {
      setState(() => _error = l.octoberListTooMany(widget.maxItems));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await widget.onSave(items);
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        Navigator.of(context).pop();
        await app.retrySession();
        return;
      }
      setState(() {
        _saving = false;
        _error = e.code == 'OCTOBER_LIST_INVALID' ? l.octoberListInvalid : errorText(context, e);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = errorText(context, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.description, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.5)),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                enabled: !_saving,
                autofocus: true,
                minLines: 8,
                maxLines: 12,
                keyboardType: TextInputType.multiline,
                style: const TextStyle(fontSize: 13.5, height: 1.5),
                decoration: InputDecoration(
                  labelText: l.octoberListLabel,
                  hintText: l.octoberListOnePerLine,
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 10),
              Text(l.octoberListOnePerLine, style: const TextStyle(color: AppColors.faint, fontSize: 11.5)),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.10),
                    border: Border.all(color: AppColors.accent.withValues(alpha: 0.45)),
                  ),
                  child: Text(_error!, style: const TextStyle(color: AppColors.accentSoft, fontSize: 12.5, height: 1.4)),
                ),
              ],
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: AppColors.muted, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero)),
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: AppColors.bg,
            backgroundColor: AppColors.ink,
            disabledBackgroundColor: AppColors.faint,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          ),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 1.6, color: AppColors.bg))
              : Text(l.save),
        ),
      ],
    );
  }
}
