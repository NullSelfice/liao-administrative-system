import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AmbientBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLogo(size: 58),
              const SizedBox(height: 22),
              Text(l.appName, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(l.appRole.toUpperCase(), style: const TextStyle(fontSize: 11, letterSpacing: 2.6, color: AppColors.muted, fontWeight: FontWeight.w700)),
              const SizedBox(height: 34),
              const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
        ),
      ),
    );
  }
}
