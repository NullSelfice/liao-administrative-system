import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/error_text.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import '../widgets/update_dialog.dart';
import 'interop_screen.dart';
import 'october_screen.dart';
import 'settings_screen.dart';
import 'translation_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ServerPowerStatus? _powerStatus;
  String? _powerError;
  bool _loadingPower = true;
  bool _busyPower = false;
  DateTime _now = DateTime.now();
  Timer? _clockTimer;
  Timer? _powerTimer;
  List<QuoteItem> _quotes = const [];
  QuoteItem? _quote;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _loadQuotes();
    _refreshPower();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdateOnLaunch());
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final next = DateTime.now();
      if (next.minute != _now.minute || next.hour != _now.hour || next.day != _now.day) {
        setState(() => _now = next);
      }
    });
    _powerTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted || _busyPower) return;
      _refreshPower(silent: true);
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _powerTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkUpdateOnLaunch() async {
    if (!mounted) return;
    // AppState guarantees the network check runs at most once per process.
    // A launch-check failure must never interrupt normal use of the app.
    final result = await context.read<AppState>().checkUpdateOnLaunch();
    if (!mounted || result == null || !result.updateAvailable) return;
    await showAppUpdateDialog(context, result);
  }

  Future<void> _loadQuotes() async {
    try {
      final raw = await rootBundle.loadString('assets/data/quotes.json');
      final list = jsonDecode(raw);
      if (list is! List) return;
      final items = list.whereType<Map>().map((e) => QuoteItem.fromJson(Map<String, dynamic>.from(e))).where((e) => e.translations.isNotEmpty).toList();
      if (!mounted || items.isEmpty) return;
      setState(() {
        _quotes = items;
        _quote = items[_random.nextInt(items.length)];
      });
    } catch (_) {
      // Quotes are decorative; a missing or malformed asset must never break home.
    }
  }

  void _pickQuote() {
    if (_quotes.isEmpty) return;
    setState(() => _quote = _quotes[_random.nextInt(_quotes.length)]);
  }

  Future<void> _refreshPower({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) setState(() => _loadingPower = true);
    try {
      final status = await context.read<AppState>().api.powerStatus();
      if (!mounted) return;
      setState(() {
        _powerStatus = status;
        _powerError = null;
        _loadingPower = false;
      });
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
        return;
      }
      setState(() {
        _powerError = e.code;
        _loadingPower = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _powerError = 'NETWORK_ERROR';
        _loadingPower = false;
      });
    }
  }

  Future<void> _startServer() async {
    if (_busyPower) return;
    final l = AppLocalizations.of(context);
    final state = context.read<AppState>();
    setState(() => _busyPower = true);
    try {
      final result = await state.api.startServer();
      if (!mounted) return;
      AppSnack.show(context, result.message == 'already_online' ? l.serverAlreadyOnline : l.serverStarted);
      await _refreshPower(silent: true);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await state.retrySession();
      } else {
        AppSnack.show(context, errorText(context, e), error: true);
      }
    } catch (e) {
      if (mounted) AppSnack.show(context, errorText(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busyPower = false);
    }
  }

  Future<void> _stopServer() async {
    if (_busyPower) return;
    final l = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l.serverStopConfirmTitle,
      content: l.serverStopConfirmContent,
      confirmLabel: l.serverStop,
      cancelLabel: l.cancel,
    );
    if (!confirmed || !mounted) return;
    final state = context.read<AppState>();
    setState(() => _busyPower = true);
    try {
      await state.api.stopServer();
      if (!mounted) return;
      AppSnack.show(context, l.serverStopped);
      await _refreshPower(silent: true);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await state.retrySession();
      } else {
        AppSnack.show(context, errorText(context, e), error: true);
      }
    } catch (e) {
      if (mounted) AppSnack.show(context, errorText(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busyPower = false);
    }
  }

  Future<void> _openPage(Widget page) async {
    await Navigator.of(context).push(GlassPageRoute<void>(builder: (_) => page));
    if (!mounted) return;
    _refreshPower(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = context.watch<AppState>();
    final user = state.user;
    final locale = Localizations.localeOf(context).toString();
    final compact = MediaQuery.sizeOf(context).width < 660;
    final timeText = '${DateFormat.yMMMd(locale).format(_now)} · ${DateFormat.Hm(locale).format(_now)}';
    final online = _powerStatus?.online ?? false;

    final items = <_NavItem>[
      _NavItem(index: '01', title: l.navTranslation, description: l.navTranslationDesc, icon: Icons.translate, color: AppColors.info, builder: () => const TranslationScreen()),
      _NavItem(index: '02', title: l.navInterop, description: l.navInteropDesc, icon: Icons.hub_outlined, color: AppColors.warn, builder: () => const InteropScreen()),
      _NavItem(index: '03', title: l.navOctober, description: l.navOctoberDesc, icon: Icons.auto_awesome_outlined, color: AppColors.accent, builder: () => const OctoberScreen()),
      _NavItem(index: '04', title: l.navSettings, description: l.navSettingsDesc, icon: Icons.tune, color: AppColors.ok, builder: () => const SettingsScreen()),
    ];

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AmbientBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(compact ? 18 : 44, compact ? 16 : 28, compact ? 18 : 44, 44),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TopBar(l: l, onRefresh: () => _refreshPower(), onSettings: () => _openPage(const SettingsScreen())),
                    SizedBox(height: compact ? 36 : 54),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DASHBOARD / ${l.appRole}',
                                style: const TextStyle(fontSize: 10.5, letterSpacing: 2.4, fontWeight: FontWeight.w700, color: AppColors.muted),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                l.homeWelcome(user?.displayName ?? ''),
                                style: compact ? Theme.of(context).textTheme.headlineLarge : Theme.of(context).textTheme.displayMedium,
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  const Icon(Icons.schedule, size: 16, color: AppColors.muted),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      l.homeTime(timeText),
                                      style: const TextStyle(color: AppColors.muted, fontSize: 14.5, fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (user?.isOwner == true) ...[
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                            decoration: BoxDecoration(border: Border.all(color: AppColors.accent.withValues(alpha: 0.65)), color: AppColors.accent.withValues(alpha: 0.10)),
                            child: Text(l.ownerBadge, style: const TextStyle(color: AppColors.accentSoft, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.4)),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: compact ? 28 : 40),
                    _ServerCard(
                      l: l,
                      status: _powerStatus,
                      error: _powerError,
                      loading: _loadingPower,
                      busy: _busyPower,
                      isOwner: user?.isOwner == true,
                      onStart: _startServer,
                      onStop: _stopServer,
                      onRetry: () => _refreshPower(),
                    ),
                    const SizedBox(height: 30),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final columns = width >= 940 ? 4 : (width >= 580 ? 2 : 1);
                        const spacing = 16.0;
                        final itemWidth = (width - spacing * (columns - 1)) / columns;
                        return Wrap(
                          spacing: spacing,
                          runSpacing: spacing,
                          children: items
                              .map((item) => SizedBox(
                                    width: itemWidth,
                                    child: _NavTile(
                                      item: item,
                                      enabled: online || _powerStatus == null,
                                      onTap: () {
                                        if (_powerStatus != null && !_powerStatus!.online) {
                                          AppSnack.show(context, l.serverOffline, error: true);
                                          return;
                                        }
                                        _openPage(item.builder());
                                      },
                                    ),
                                  ))
                              .toList(),
                        );
                      },
                    ),
                    const SizedBox(height: 36),
                    _QuoteFooter(quote: _quote, locale: locale, label: l.quoteShuffle, onShuffle: _pickQuote),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.l, required this.onRefresh, required this.onSettings});

  final AppLocalizations l;
  final VoidCallback onRefresh;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const AppLogo(size: 38),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.appName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(l.appRole.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9.5, letterSpacing: 2.0, color: AppColors.muted, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        SquareIconButton(icon: Icons.refresh, onTap: onRefresh, tooltip: l.refresh),
        const SizedBox(width: 8),
        SquareIconButton(icon: Icons.tune, onTap: onSettings, tooltip: l.settingsTitle),
      ],
    );
  }
}

class _ServerCard extends StatelessWidget {
  const _ServerCard({
    required this.l,
    required this.status,
    required this.error,
    required this.loading,
    required this.busy,
    required this.isOwner,
    required this.onStart,
    required this.onStop,
    required this.onRetry,
  });

  final AppLocalizations l;
  final ServerPowerStatus? status;
  final String? error;
  final bool loading;
  final bool busy;
  final bool isOwner;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final online = status?.online ?? false;
    final starting = status?.state == 'starting';
    final statusText = online ? l.serverOnline : (starting ? l.serverStarting : l.serverOffline);
    final color = online ? AppColors.ok : (starting ? AppColors.warn : AppColors.accent);
    final canStop = isOwner && online;

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.serverLabel.toUpperCase(), style: const TextStyle(fontSize: 10.5, letterSpacing: 2.2, fontWeight: FontWeight.w700, color: AppColors.muted)),
        const SizedBox(height: 12),
        Row(
          children: [
            StatusLight(on: online, onColor: color, size: 11, pulse: online),
            const SizedBox(width: 10),
            Text(statusText, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: online ? AppColors.ink : AppColors.accentSoft)),
            if (loading && status == null) ...[
              const SizedBox(width: 12),
              const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 1.6)),
            ],
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(errorTextFromCode(context, error), style: const TextStyle(color: AppColors.accentSoft, fontSize: 12.5)),
        ],
      ],
    );

    final button = canStop
        ? GlassButton(label: l.serverStop, icon: Icons.power_settings_new, danger: true, loading: busy, onPressed: busy ? null : onStop)
        : GlassButton(label: isOwner ? l.serverStart : l.serverTryStart, icon: Icons.power_settings_new, accent: true, loading: busy, onPressed: busy ? null : onStart);

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 19),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 470) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                info,
                const SizedBox(height: 16),
                Row(children: [button, if (error != null) ...[const SizedBox(width: 10), SquareIconButton(icon: Icons.refresh, onTap: onRetry)]]),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 14),
              if (error != null && status == null) ...[SquareIconButton(icon: Icons.refresh, onTap: onRetry, tooltip: l.retry), const SizedBox(width: 8)],
              button,
            ],
          );
        },
      ),
    );
  }
}

class _NavItem {
  const _NavItem({required this.index, required this.title, required this.description, required this.icon, required this.color, required this.builder});

  final String index;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final Widget Function() builder;
}

class _NavTile extends StatefulWidget {
  const _NavTile({required this.item, required this.onTap, required this.enabled});

  final _NavItem item;
  final VoidCallback onTap;
  final bool enabled;

  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final item = widget.item;
    return MouseRegion(
      cursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: _hover && widget.enabled ? 1.018 : 1,
        duration: const Duration(milliseconds: 190),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: widget.enabled ? 1 : 0.55,
          child: GlassCard(
            padding: const EdgeInsets.all(20),
            onTap: widget.onTap,
            strength: _hover && widget.enabled ? 1.7 : 1,
            borderColor: _hover && widget.enabled ? item.color.withValues(alpha: 0.62) : null,
            child: SizedBox(
              height: 152,
              child: Stack(
                children: [
                  Positioned(
                    right: -2,
                    top: -8,
                    child: Text(item.index, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1.5, color: Colors.white.withValues(alpha: 0.09))),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(border: Border.all(color: item.color.withValues(alpha: 0.55)), color: item.color.withValues(alpha: 0.10)),
                        child: Icon(item.icon, size: 19, color: item.color),
                      ),
                      const Spacer(),
                      Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleLarge),
                      const SizedBox(height: 6),
                      Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.4)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(width: 22, height: 2, color: item.color.withValues(alpha: _hover ? 1 : 0.55)),
                          const Spacer(),
                          AnimatedSlide(
                            offset: _hover ? const Offset(0.25, 0) : Offset.zero,
                            duration: const Duration(milliseconds: 180),
                            child: const Icon(Icons.arrow_forward, size: 16, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuoteFooter extends StatelessWidget {
  const _QuoteFooter({required this.quote, required this.locale, required this.label, required this.onShuffle});

  final QuoteItem? quote;
  final String locale;
  final String label;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context) {
    if (quote == null) return const SizedBox.shrink();
    final text = quote!.textFor(locale.split('-').first);
    return Container(
      padding: const EdgeInsets.only(top: 22),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0x1FFFFFFF)))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('“', style: TextStyle(fontSize: 38, height: 0.8, color: AppColors.accent, fontWeight: FontWeight.w800)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: const TextStyle(fontSize: 17, height: 1.5, fontWeight: FontWeight.w500, color: Color(0xFFE5E1D8))),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: GlassButton(label: label, icon: Icons.shuffle, compact: true, onPressed: onShuffle),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
