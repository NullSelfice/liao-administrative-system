import 'package:flutter_test/flutter_test.dart';
import 'package:liao_admin/l10n/app_localizations.dart';
import 'package:liao_admin/models/models.dart';
import 'package:liao_admin/theme/app_theme.dart';
import 'package:liao_admin/widgets/update_dialog.dart';
import 'package:material_ui/material_ui.dart';

UpdateCheck _update({required bool force}) => UpdateCheck(
      configured: true,
      updateAvailable: true,
      currentVersion: '1.0.1',
      latestVersion: '1.2.0',
      releaseNotes: 'Bug fixes and improvements.',
      downloadUrl: 'https://example.test/app.apk',
      releaseUrl: 'https://example.test/release',
      forceUpdate: force,
      assets: const [],
    );

Widget _app(UpdateCheck update, VoidCallback onExit) => MaterialApp(
      locale: const Locale('zh'),
      theme: AppTheme.dark(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showAppUpdateDialog(context, update, onForceExit: onExit),
              child: const Text('open-update'),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('optional update closes on cancel without exiting', (tester) async {
    var exits = 0;
    await tester.pumpWidget(_app(_update(force: false), () => exits++));
    await tester.tap(find.text('open-update'));
    await tester.pumpAndSettle();

    expect(find.text('发现新版本 1.2.0'), findsOneWidget);
    expect(find.text('强制更新'), findsNothing);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(exits, 0);
  });

  testWidgets('forced update cannot be dismissed and cancel requests app exit', (tester) async {
    var exits = 0;
    await tester.pumpWidget(_app(_update(force: true), () => exits++));
    await tester.tap(find.text('open-update'));
    await tester.pumpAndSettle();

    expect(find.text('发现新版本 1.2.0'), findsOneWidget);
    expect(find.text('强制更新'), findsOneWidget);
    expect(find.textContaining('点击取消将退出当前版本'), findsOneWidget);

    // Tapping the barrier must not dismiss a required update.
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(exits, 0);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(exits, 1);
    // The test callback only records the exit; the dialog itself has no
    // optional close path for required updates.
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
