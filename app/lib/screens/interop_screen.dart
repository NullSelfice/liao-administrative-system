import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/error_text.dart';
import '../services/platform_bridge.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';

class InteropScreen extends StatefulWidget {
  const InteropScreen({super.key});

  @override
  State<InteropScreen> createState() => _InteropScreenState();
}

class _InteropScreenState extends State<InteropScreen> {
  InteropState? _state;
  String? _error;
  bool _loading = true;
  String? _busy;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted || _busy != null) return;
      _load(silent: true);
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final state = await context.read<AppState>().api.getInterop();
      if (!mounted) return;
      setState(() {
        _state = state;
        _error = null;
        _loading = false;
      });
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
        return;
      }
      if (silent) return;
      setState(() {
        _loading = false;
        _error = errorText(context, e);
      });
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _loading = false;
        _error = errorText(context, e);
      });
    }
  }

  Future<void> _startNapcat() async {
    if (_busy != null) return;
    final l = AppLocalizations.of(context);
    setState(() => _busy = 'napcat');
    try {
      final result = await context.read<AppState>().api.startNapcat();
      if (!mounted) return;
      setState(() => _state = result.state);
      AppSnack.show(context, result.message == 'already_running' ? l.napcatAlreadyRunning : l.napcatStarted);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
      } else if (mounted) {
        AppSnack.show(context, errorText(context, e), error: true);
      }
    } catch (e) {
      if (mounted) AppSnack.show(context, errorText(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _tryQqLogin() async {
    if (_busy != null) return;
    final l = AppLocalizations.of(context);
    if (_state?.qq.online == true) {
      AppSnack.show(context, l.qqLoginAlreadyOnline);
      return;
    }
    setState(() => _busy = 'qq');
    try {
      final result = await context.read<AppState>().api.tryQqLogin();
      if (!mounted) return;
      setState(() => _state = result.state);
      AppSnack.show(context, result.success ? l.qqLoginSuccess : l.qqLoginFailed, error: !result.success);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
      } else if (mounted) {
        AppSnack.show(context, errorText(context, e), error: true);
      }
    } catch (e) {
      if (mounted) AppSnack.show(context, errorText(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _openQrLogin() async {
    if (_busy != null) return;
    final l = AppLocalizations.of(context);
    setState(() => _busy = 'qr');
    try {
      final session = await context.read<AppState>().api.createQrSession();
      await PlatformBridge.openBrowser(session.url);
      if (mounted) AppSnack.show(context, l.qrOpening);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
      } else if (mounted) {
        AppSnack.show(context, errorText(context, e), error: true);
      }
    } catch (_) {
      if (mounted) AppSnack.show(context, l.qrCreateFailed, error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _setQqDiscord(bool value) async {
    if (_busy != null) return;
    final l = AppLocalizations.of(context);
    setState(() => _busy = 'qqd');
    try {
      final updated = await context.read<AppState>().api.setQqDiscord(value);
      if (!mounted) return;
      setState(() => _state = updated);
      AppSnack.show(context, l.interopUpdated);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
      } else if (mounted) {
        AppSnack.show(context, errorText(context, e), error: true);
      }
    } catch (e) {
      if (mounted) AppSnack.show(context, errorText(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _setDiscordInterconnect(bool value) async {
    if (_busy != null) return;
    final l = AppLocalizations.of(context);
    setState(() => _busy = 'dci');
    try {
      final updated = await context.read<AppState>().api.setDiscordInterconnect(value);
      if (!mounted) return;
      setState(() => _state = updated);
      AppSnack.show(context, l.interopUpdated);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
      } else if (mounted) {
        AppSnack.show(context, errorText(context, e), error: true);
      }
    } catch (e) {
      if (mounted) AppSnack.show(context, errorText(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = _state;
    return GlassScaffold(
      title: l.interopTitle,
      subtitle: l.interopSubtitle,
      onBack: () => Navigator.of(context).maybePop(),
      actions: [SquareIconButton(icon: Icons.refresh, tooltip: l.refresh, onTap: () => _load())],
      child: _loading
          ? const LoadingView()
          : _error != null && state == null
              ? ErrorView(message: _error!, onRetry: () => _load())
              : state == null
                  ? EmptyView(message: l.emptyData)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GlassCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(l.napcatLabel, style: Theme.of(context).textTheme.titleMedium),
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              StatusLight(on: state.napcat.running, onColor: AppColors.ok, size: 10, pulse: state.napcat.running),
                                              const SizedBox(width: 10),
                                              Text(
                                                state.napcat.running ? l.napcatRunning : l.napcatStopped,
                                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: state.napcat.running ? AppColors.ink : AppColors.accentSoft),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    GlassButton(
                                      label: l.napcatStart,
                                      icon: Icons.play_arrow,
                                      compact: true,
                                      loading: _busy == 'napcat',
                                      onPressed: _busy == null ? _startNapcat : null,
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(l.linuxQqLabel, style: Theme.of(context).textTheme.titleMedium),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        StatusLight(on: state.qq.online, onColor: AppColors.ok, size: 10, pulse: state.qq.online),
                                        const SizedBox(width: 10),
                                        Text(
                                          state.qq.online ? l.qqOnline : l.qqOffline,
                                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: state.qq.online ? AppColors.ink : AppColors.accentSoft),
                                        ),
                                        if (state.qq.online && (state.qq.nickname != null || state.qq.uin != null)) ...[
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              [state.qq.nickname, state.qq.uin == null ? null : '(${state.qq.uin})'].whereType<String>().join(' '),
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 10,
                                      children: [
                                        GlassButton(
                                          label: l.qqLoginTry,
                                          icon: Icons.login,
                                          compact: true,
                                          loading: _busy == 'qq',
                                          onPressed: _busy == null ? _tryQqLogin : null,
                                        ),
                                        GlassButton(
                                          label: l.qqQrOpen,
                                          icon: Icons.qr_code_2,
                                          compact: true,
                                          loading: _busy == 'qr',
                                          onPressed: _busy == null ? _openQrLogin : null,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        GlassCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              _InteropToggleRow(
                                title: l.qqDiscordLabel,
                                description: l.qqDiscordDesc,
                                value: state.qqDiscordEnabled,
                                busy: _busy == 'qqd',
                                disabled: _busy != null,
                                onChanged: _setQqDiscord,
                              ),
                              const Divider(),
                              _InteropToggleRow(
                                title: l.discordInterconnectLabel,
                                description: l.discordInterconnectDesc,
                                value: state.discordInterconnectEnabled,
                                busy: _busy == 'dci',
                                disabled: _busy != null,
                                onChanged: _setDiscordInterconnect,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
    );
  }
}

class _InteropToggleRow extends StatelessWidget {
  const _InteropToggleRow({
    required this.title,
    required this.description,
    required this.value,
    required this.busy,
    required this.disabled,
    required this.onChanged,
  });

  final String title;
  final String description;
  final bool value;
  final bool busy;
  final bool disabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 5),
                Text(description, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.45)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          if (busy)
            const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 1.8))
          else
            SquareToggle(value: value, semanticLabel: title, onChanged: disabled ? null : onChanged),
        ],
      ),
    );
  }
}
