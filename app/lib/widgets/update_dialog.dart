import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../services/platform_bridge.dart';
import '../theme/app_theme.dart';

/// Shared update prompt for the automatic launch check and the manual check in
/// Settings. Optional updates can be dismissed; required updates cannot be
/// dismissed with the back button/barrier, and cancelling closes the app.
Future<void> showAppUpdateDialog(
  BuildContext context,
  UpdateCheck result, {
  VoidCallback? onForceExit,
  Future<void> Function(String url)? openUrl,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !result.forceUpdate,
    builder: (dialogContext) {
      final l = AppLocalizations.of(dialogContext);
      final locale = Localizations.localeOf(dialogContext).toString();
      final latest = result.latestVersion ?? '';
      final notes = (result.releaseNotes ?? '').trim();
      final published = result.publishedAtUtc == null
          ? null
          : DateFormat.yMMMd(locale).add_Hm().format(result.publishedAtUtc!.toLocal());
      final download = result.downloadUrl;
      final release = result.releaseUrl;
      final force = result.forceUpdate;

      Future<void> open(String? url) async {
        if (url == null || url.isEmpty) return;
        if (openUrl != null) {
          await openUrl(url);
        } else {
          await PlatformBridge.openBrowser(url);
        }
      }

      Future<void> cancel() async {
        if (!force) {
          Navigator.of(dialogContext).pop();
          return;
        }
        if (onForceExit != null) {
          onForceExit();
        } else {
          await PlatformBridge.exitApp();
        }
      }

      final lightButton = TextButton.styleFrom(
        foregroundColor: AppColors.muted,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      );
      final darkButton = TextButton.styleFrom(
        foregroundColor: AppColors.ink,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      );
      final primaryButton = TextButton.styleFrom(
        foregroundColor: AppColors.bg,
        backgroundColor: AppColors.ink,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      );

      return PopScope(
        canPop: !force,
        child: AlertDialog(
          title: Row(
            children: [
              Expanded(child: Text(l.updateAvailableTitle(latest))),
              if (force) ...[
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.accent.withValues(alpha: 0.7)),
                    color: AppColors.accent.withValues(alpha: 0.14),
                  ),
                  child: Text(
                    l.updateForcedBadge,
                    style: const TextStyle(color: AppColors.accentSoft, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.4),
                  ),
                ),
              ],
            ],
          ),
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
                  if (force) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.10),
                        border: Border.all(color: AppColors.accent.withValues(alpha: 0.50)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.warning_amber_outlined, size: 18, color: AppColors.accentSoft),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(l.updateForcedNotice, style: const TextStyle(color: AppColors.accentSoft, fontSize: 12.5, height: 1.45, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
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
              style: lightButton,
              onPressed: cancel,
              child: Text(l.cancel),
            ),
            if (release != null)
              TextButton(
                style: darkButton,
                onPressed: () => open(release),
                child: Text(l.openRelease),
              ),
            if (download != null)
              TextButton(
                style: primaryButton,
                onPressed: () => open(download),
                child: Text(l.downloadUpdate),
              ),
          ],
        ),
      );
    },
  );
}
