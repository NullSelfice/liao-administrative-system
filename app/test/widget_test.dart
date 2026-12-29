import 'package:flutter_test/flutter_test.dart';
import 'package:liao_admin/l10n/app_localizations.dart';
import 'package:liao_admin/theme/app_theme.dart';
import 'package:liao_admin/widgets/glass.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Glass UI smoke test', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: GlassCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppLogo(),
                StatusLight(on: true),
                SquareToggle(value: true),
                GlassButton(label: 'OK'),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byType(GlassCard), findsOneWidget);
    expect(find.text('LA'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250));
  });
}
