import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

import '../app_info.dart';
import '../l10n/app_localizations.dart';
import '../services/error_text.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = context.watch<AppState>();
    final waiting = state.status == AuthStatus.waiting;
    final hasError = state.loginErrorCode != null;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AmbientBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 920;
              final compact = constraints.maxWidth < 600;
              final hero = _Hero(l: l);
              final card = _LoginCard(
                waiting: waiting,
                hasError: hasError,
                error: hasError ? _loginErrorText(context, state) : null,
                onLogin: () => context.read<AppState>().startLogin(),
                onCancel: () => context.read<AppState>().cancelLogin(),
              );

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 52, vertical: compact ? 22 : 34),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - (compact ? 44 : 68)),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1150),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _TopBrand(l: l),
                          SizedBox(height: compact ? 36 : 56),
                          if (wide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(flex: 6, child: hero),
                                const SizedBox(width: 64),
                                Expanded(flex: 4, child: card),
                              ],
                            )
                          else ...[
                            hero,
                            const SizedBox(height: 32),
                            card,
                          ],
                          SizedBox(height: compact ? 30 : 48),
                          Text(
                            'DISCORD OAUTH · LIAO ADMIN v$kAppVersion',
                            style: const TextStyle(color: AppColors.faint, fontSize: 10.5, letterSpacing: 2.0, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  String _loginErrorText(BuildContext context, AppState state) {
    return errorTextFromCode(context, state.loginErrorCode);
  }
}

class _TopBrand extends StatelessWidget {
  const _TopBrand({required this.l});
  final AppLocalizations l;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          const AppLogo(size: 34),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.appName, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, letterSpacing: 0.2)),
              const SizedBox(height: 2),
              Text(l.appRole.toUpperCase(), style: const TextStyle(fontSize: 9.5, letterSpacing: 2.0, color: AppColors.muted, fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.l});
  final AppLocalizations l;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 26, height: 3, color: AppColors.accent),
            const SizedBox(width: 10),
            const Text('LIAO DISCORD', style: TextStyle(fontSize: 10.5, letterSpacing: 2.6, fontWeight: FontWeight.w700, color: AppColors.accentSoft)),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          l.appName,
          style: compact ? t.displayMedium : t.displayLarge,
        ),
        const SizedBox(height: 16),
        Text(l.loginSubtitle, style: const TextStyle(color: AppColors.muted, fontSize: 16, height: 1.5)),
        const SizedBox(height: 28),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Tag(text: l.navTranslation),
            _Tag(text: l.navInterop),
            _Tag(text: l.navOctober),
            _Tag(text: l.navSettings),
          ],
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(border: Border.all(color: AppColors.glassBorder), color: Colors.white.withValues(alpha: 0.035)),
      child: Text(text, style: const TextStyle(fontSize: 11.5, color: AppColors.muted, fontWeight: FontWeight.w600, letterSpacing: 0.2)),
    );
  }
}

class _LoginCard extends StatelessWidget {
  const _LoginCard({required this.waiting, required this.hasError, this.error, required this.onLogin, required this.onCancel});

  final bool waiting;
  final bool hasError;
  final String? error;
  final VoidCallback onLogin;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: const Color(0xFF5865F2).withValues(alpha: 0.18), border: Border.all(color: const Color(0xFF5865F2).withValues(alpha: 0.55))),
            child: const Center(child: FaIcon(FontAwesomeIcons.discord, size: 23, color: Color(0xFFAEB8FF))),
          ),
          const SizedBox(height: 24),
          if (waiting) ...[
            Text(l.loginWaitingTitle, style: t.titleLarge),
            const SizedBox(height: 10),
            Text(l.loginWaitingSubtitle, style: const TextStyle(color: AppColors.muted, fontSize: 14, height: 1.55)),
            const SizedBox(height: 26),
            Row(
              children: [
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 14),
                Expanded(child: Text(l.loading, style: const TextStyle(color: AppColors.muted, fontSize: 13))),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: GlassButton(label: l.cancel, onPressed: onCancel, icon: Icons.close)),
          ] else ...[
            Text(l.loginTitle, style: t.titleLarge),
            const SizedBox(height: 10),
            Text(l.loginSubtitle, style: const TextStyle(color: AppColors.muted, fontSize: 14, height: 1.55)),
            if (hasError) ...[
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.10), border: Border.all(color: AppColors.accent.withValues(alpha: 0.45))),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline, size: 17, color: AppColors.accentSoft),
                    const SizedBox(width: 9),
                    Expanded(child: Text(error ?? l.operationFailed, style: const TextStyle(color: AppColors.accentSoft, fontSize: 12.5, height: 1.45))),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 26),
            SizedBox(
              width: double.infinity,
              child: GlassButton(
                label: hasError ? l.retry : l.loginButton,
                icon: Icons.login,
                accent: true,
                onPressed: onLogin,
              ),
            ),
          ],
          const SizedBox(height: 22),
          const Divider(),
          const SizedBox(height: 16),
          Row(
            children: [
              const StatusLight(on: true, onColor: AppColors.ok, size: 7),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Guild 1502703258089820340 · Role 1549195678855725158',
                  style: const TextStyle(color: AppColors.faint, fontSize: 10.5, letterSpacing: 0.3),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
