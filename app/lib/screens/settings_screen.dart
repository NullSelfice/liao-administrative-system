import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/error_text.dart';
import '../services/platform_bridge.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';

const String kAppVersion = '1.0.0';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  SettingsInfo? _settings;
  String? _error;
  bool _loading = true;
  bool _checkingUpdate = false;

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
      final settings = await context.read<AppState>().api.getSettings();
      if (!mounted) return;
      setState(() {
        _settings = settings;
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

  Future<void> _setLocale(Locale? locale) async {
    await context.read<AppState>().setLocale(locale);
  }

  Future<void> _editRenewal() async {
    final current = _settings;
    if (current == null) return;
    final updated = await showDialog<SettingsInfo>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RenewalEditDialog(initial: current.renewal),
    );
    if (updated != null && mounted) {
      setState(() => _settings = updated);
      AppSnack.show(context, AppLocalizations.of(context).renewalUpdated);
    }
  }

  Future<void> _checkUpdate() async {
    if (_checkingUpdate) return;
    final l = AppLocalizations.of(context);
    final api = context.read<AppState>().api;
    setState(() => _checkingUpdate = true);
    try {
      final result = await api.checkUpdate(
        currentVersion: kAppVersion,
        platform: Platform.isAndroid ? 'android' : 'windows',
      );
      if (!mounted) return;
      if (!result.configured) {
        AppSnack.show(context, l.updateNotConfigured, error: true);
      } else if (!result.updateAvailable) {
        AppSnack.show(context, l.updateLatest);
      } else {
        await _showUpdateDialog(result);
      }
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await context.read<AppState>().retrySession();
      } else if (mounted) {
        AppSnack.show(context, e.code == 'UPDATE_REPO_NOT_CONFIGURED' ? l.updateNotConfigured : errorText(context, e), error: true);
      }
    } catch (e) {
      if (mounted) AppSnack.show(context, errorText(context, e), error: true);
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _showUpdateDialog(UpdateCheck result) async {
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final latest = result.latestVersion ?? '';
    final notes = (result.releaseNotes ?? '').trim();
    final published = result.publishedAtUtc == null
        ? null
        : DateFormat.yMMMd(locale).add_Hm().format(result.publishedAtUtc!.toLocal());
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final download = result.downloadUrl;
        final release = result.releaseUrl;
        return AlertDialog(
          title: Text(l.updateAvailableTitle(latest)),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l.updateCurrentVersion(result.currentVersion), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                  const SizedBox(height: 4),
                  Text(l.updateLatestVersion(latest), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                  if (published != null) ...[
                    const SizedBox(height: 4),
                    Text(l.updatePublished(published), style: const TextStyle(color: AppColors.faint, fontSize: 12)),
                  ],
                  const SizedBox(height: 18),
                  Text(l.updateNotesTitle.toUpperCase(), style: const TextStyle(fontSize: 10.5, letterSpacing: 2.0, fontWeight: FontWeight.w700, color: AppColors.muted)),
                  const SizedBox(height: 8),
                  Text(notes.isEmpty ? l.releaseNotesEmpty : notes, style: const TextStyle(fontSize: 13.5, height: 1.55)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.muted, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero)),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l.close),
            ),
            if (release != null)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.ink, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero)),
                onPressed: () => PlatformBridge.openBrowser(release),
                child: Text(l.openRelease),
              ),
            if (download != null)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.bg,
                  backgroundColor: AppColors.ink,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                ),
                onPressed: () => PlatformBridge.openBrowser(download),
                child: Text(l.downloadUpdate),
              ),
          ],
        );
      },
    );
  }

  Future<void> _logout() async {
    final l = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l.logoutConfirmTitle,
      content: l.logoutConfirmContent,
      confirmLabel: l.logout,
      cancelLabel: l.cancel,
    );
    if (!confirmed || !mounted) return;
    await context.read<AppState>().signOut();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final app = context.watch<AppState>();
    final isOwner = app.user?.isOwner == true;
    final settings = _settings;
    final locale = Localizations.localeOf(context).toString();

    final languages = <(String, Locale?)>[
      (l.languageSystem, null),
      (l.languageEnglish, const Locale('en')),
      (l.languageChinese, const Locale('zh')),
      (l.languageJapanese, const Locale('ja')),
      (l.languageKorean, const Locale('ko')),
      (l.languageGerman, const Locale('de')),
      (l.languageRussian, const Locale('ru')),
    ];

    return GlassScaffold(
      title: l.settingsTitle,
      subtitle: l.settingsSubtitle,
      onBack: () => Navigator.of(context).maybePop(),
      actions: [SquareIconButton(icon: Icons.refresh, tooltip: l.refresh, onTap: _load)],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(text: l.languageSection),
          GlassCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < languages.length; i++) ...[
                  _ChoiceRow(
                    label: languages[i].$1,
                    selected: app.locale == languages[i].$2,
                    onTap: () => _setLocale(languages[i].$2),
                  ),
                  if (i < languages.length - 1) const Divider(),
                ],
              ],
            ),
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(child: _SectionTitle(text: l.renewalSection)),
              if (isOwner && settings != null)
                GlassButton(label: l.edit, icon: Icons.edit_outlined, compact: true, onPressed: _editRenewal),
            ],
          ),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
            child: _loading
                ? const LoadingView()
                : _error != null && settings == null
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: ErrorView(message: _error!, onRetry: _load),
                      )
                    : settings == null
                        ? Padding(padding: const EdgeInsets.symmetric(vertical: 22), child: EmptyView(message: l.emptyData))
                        : _RenewalInfoBlock(renewal: settings.renewal, locale: locale, l: l),
          ),
          if (!isOwner) ...[
            const SizedBox(height: 8),
            Text(l.renewalOwnerHint, style: const TextStyle(color: AppColors.faint, fontSize: 12)),
          ],
          const SizedBox(height: 30),
          _SectionTitle(text: l.aboutSection),
          GlassCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AppLogo(size: 46),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.appName, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(l.appDescription, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.4)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.aboutVersion(kAppVersion), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                          const SizedBox(height: 4),
                          Text('C# API · Flutter · JSON-i18n', style: const TextStyle(color: AppColors.faint, fontSize: 11.5)),
                        ],
                      ),
                    ),
                    GlassButton(
                      label: l.checkUpdate,
                      icon: Icons.system_update_outlined,
                      compact: true,
                      loading: _checkingUpdate,
                      onPressed: _checkingUpdate ? null : _checkUpdate,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          Align(
            alignment: Alignment.centerLeft,
            child: GlassButton(label: l.logout, icon: Icons.logout, danger: true, onPressed: _logout),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 2),
      child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 10.5, letterSpacing: 2.2, fontWeight: FontWeight.w700, color: AppColors.muted)),
    );
  }
}

class _ChoiceRow extends StatefulWidget {
  const _ChoiceRow({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_ChoiceRow> createState() => _ChoiceRowState();
}

class _ChoiceRowState extends State<_ChoiceRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          color: _hover ? Colors.white.withValues(alpha: 0.04) : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  border: Border.all(color: widget.selected ? AppColors.accent : AppColors.glassBorder, width: widget.selected ? 2 : 1),
                  color: widget.selected ? AppColors.accent : Colors.transparent,
                ),
                child: widget.selected ? const Center(child: SizedBox(width: 5, height: 5, child: ColoredBox(color: Colors.white))) : null,
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(widget.label, style: TextStyle(fontSize: 14, fontWeight: widget.selected ? FontWeight.w700 : FontWeight.w500))),
            ],
          ),
        ),
      ),
    );
  }
}

class _RenewalInfoBlock extends StatelessWidget {
  const _RenewalInfoBlock({required this.renewal, required this.locale, required this.l});

  final RenewalInfo renewal;
  final String locale;
  final AppLocalizations l;

  @override
  Widget build(BuildContext context) {
    final date = renewal.expiryLocalDate;
    final countdown = _countdownText(date);
    final dateText = date == null ? l.renewalNotSet : DateFormat.yMMMd(locale).format(date);
    final cny = renewal.amountCny == null
        ? l.renewalNotSet
        : NumberFormat.currency(locale: locale, symbol: '¥', decimalDigits: 2).format(renewal.amountCny);
    final usd = renewal.amountUsd == null
        ? l.renewalNotSet
        : NumberFormat.currency(locale: locale, symbol: '\$', decimalDigits: 2).format(renewal.amountUsd);
    final paid = renewal.paid == null ? l.renewalNotSet : (renewal.paid! ? l.renewalPaidYes : l.renewalPaidNo);

    return Column(
      children: [
        _InfoRow(
          label: l.renewalExpiry,
          value: dateText,
          valueColor: date != null && _isExpired(date) ? AppColors.accentSoft : AppColors.ink,
          caption: countdown,
          captionColor: date == null || countdown == null || !_isExpired(date) ? AppColors.muted : AppColors.accentSoft,
        ),
        const Divider(),
        _InfoRow(label: l.renewalAmountCny, value: cny),
        const Divider(),
        _InfoRow(label: l.renewalAmountUsd, value: usd),
        const Divider(),
        _InfoRow(
          label: l.renewalPaid,
          value: paid,
          valueColor: renewal.paid == true ? AppColors.ok : (renewal.paid == false ? AppColors.accentSoft : AppColors.muted),
        ),
      ],
    );
  }

  bool _isExpired(DateTime date) {
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final target = DateTime.utc(date.year, date.month, date.day);
    return target.difference(today).inDays < 0;
  }

  String? _countdownText(DateTime? date) {
    if (date == null) return null;
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final target = DateTime.utc(date.year, date.month, date.day);
    final days = target.difference(today).inDays;
    if (days > 0) return l.renewalRemaining(days);
    if (days < 0) return l.renewalExpired(-days);
    return l.renewalDueToday;
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.caption, this.valueColor, this.captionColor});

  final String label;
  final String value;
  final String? caption;
  final Color? valueColor;
  final Color? captionColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: 18),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(value, style: TextStyle(color: valueColor ?? AppColors.ink, fontSize: 14, fontWeight: FontWeight.w700)),
              if (caption != null) ...[
                const SizedBox(height: 3),
                Text(caption!, style: TextStyle(color: captionColor ?? AppColors.muted, fontSize: 11.5)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class RenewalEditDialog extends StatefulWidget {
  const RenewalEditDialog({super.key, required this.initial});

  final RenewalInfo initial;

  @override
  State<RenewalEditDialog> createState() => _RenewalEditDialogState();
}

class _RenewalEditDialogState extends State<RenewalEditDialog> {
  DateTime? _date;
  late final TextEditingController _cnyController;
  late final TextEditingController _usdController;
  bool? _paid;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _date = widget.initial.expiryLocalDate;
    _cnyController = TextEditingController(text: _formatEditable(widget.initial.amountCny));
    _usdController = TextEditingController(text: _formatEditable(widget.initial.amountUsd));
    _paid = widget.initial.paid;
  }

  @override
  void dispose() {
    _cnyController.dispose();
    _usdController.dispose();
    super.dispose();
  }

  String _formatEditable(double? value) {
    if (value == null) return '';
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toString();
  }

  double? _parseAmount(String raw, {required bool cny}) {
    final text = raw.trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || value.isNaN || value.isInfinite || value < 0) {
      throw FormatException(cny ? 'CNY' : 'USD');
    }
    if (value > 1000000000) throw FormatException(cny ? 'CNY' : 'USD');
    return value;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: Localizations.localeOf(context),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    double? cny;
    double? usd;
    try {
      cny = _parseAmount(_cnyController.text, cny: true);
      usd = _parseAmount(_usdController.text, cny: false);
    } catch (_) {
      setState(() => _error = l.validationFailed);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final expiry = _date == null
          ? null
          : '${_date!.year.toString().padLeft(4, '0')}-${_date!.month.toString().padLeft(2, '0')}-${_date!.day.toString().padLeft(2, '0')}';
      final updated = await context.read<AppState>().api.updateRenewal(
            expiryDate: expiry,
            amountCny: cny,
            amountUsd: usd,
            paid: _paid,
          );
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        setState(() => _saving = false);
        await context.read<AppState>().retrySession();
        if (mounted) Navigator.of(context).pop();
        return;
      }
      setState(() {
        _saving = false;
        _error = errorText(context, e);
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
    final locale = Localizations.localeOf(context).toString();
    final dateText = _date == null ? l.renewalNotSet : DateFormat.yMMMd(locale).format(_date!);
    return AlertDialog(
      title: Text(l.renewalEditTitle),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.renewalDateLabel, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(border: Border.all(color: AppColors.glassBorder), color: Colors.white.withValues(alpha: 0.04)),
                      child: Text(dateText, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SquareIconButton(icon: Icons.calendar_month_outlined, tooltip: l.pickDate, onTap: _saving ? null : _pickDate),
                  const SizedBox(width: 6),
                  SquareIconButton(icon: Icons.close, tooltip: l.renewalClearDate, onTap: _saving ? null : () => setState(() => _date = null)),
                ],
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _cnyController,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: InputDecoration(labelText: l.renewalAmountCny, hintText: l.renewalCnyHint, isDense: true),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _usdController,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: InputDecoration(labelText: l.renewalAmountUsd, hintText: l.renewalUsdHint, isDense: true),
              ),
              const SizedBox(height: 18),
              Text(l.renewalPaid, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _PaidChoice(label: l.renewalPaidUnset, selected: _paid == null, onTap: _saving ? null : () => setState(() => _paid = null)),
                  _PaidChoice(label: l.renewalPaidYes, selected: _paid == true, onTap: _saving ? null : () => setState(() => _paid = true)),
                  _PaidChoice(label: l.renewalPaidNo, selected: _paid == false, onTap: _saving ? null : () => setState(() => _paid = false)),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.10), border: Border.all(color: AppColors.accent.withValues(alpha: 0.45))),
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

class _PaidChoice extends StatelessWidget {
  const _PaidChoice({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : Colors.white.withValues(alpha: 0.035),
          border: Border.all(color: selected ? AppColors.accent : AppColors.glassBorder),
        ),
        child: Text(
          label,
          style: TextStyle(color: selected ? Colors.white : (enabled ? AppColors.ink : AppColors.faint), fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
