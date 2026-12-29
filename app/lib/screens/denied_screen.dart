import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../services/platform_bridge.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';

class DeniedScreen extends StatefulWidget {
  const DeniedScreen({super.key});

  @override
  State<DeniedScreen> createState() => _DeniedScreenState();
}

class _DeniedScreenState extends State<DeniedScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 3), () {
      PlatformBridge.exitApp();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AmbientBackground(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 40),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppLogo(size: 42),
                    const SizedBox(height: 24),
                    Container(width: 42, height: 4, color: AppColors.accent),
                    const SizedBox(height: 22),
                    Text(l.permissionDeniedTitle, style: Theme.of(context).textTheme.headlineLarge),
                    const SizedBox(height: 14),
                    Text(l.permissionDeniedSubtitle, style: const TextStyle(color: AppColors.muted, fontSize: 14.5, height: 1.55)),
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
