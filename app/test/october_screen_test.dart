import 'package:flutter_test/flutter_test.dart';
import 'package:liao_admin/l10n/app_localizations.dart';
import 'package:liao_admin/models/models.dart';
import 'package:liao_admin/screens/october_screen.dart';
import 'package:liao_admin/services/api_client.dart';
import 'package:liao_admin/services/local_store.dart';
import 'package:liao_admin/state/app_state.dart';
import 'package:liao_admin/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeStore extends LocalStore {
  @override
  Future<Map<String, dynamic>> load() async => {};

  @override
  Future<void> save(Map<String, dynamic> data) async {}
}

class _FakeOctoberApi extends ApiClient {
  _FakeOctoberApi(this.state);
  final OctoberState state;

  @override
  Future<OctoberState> getOctober() async => state;
}

OctoberState _state() => const OctoberState(
      available: true,
      citizenActive: true,
      citizenEnabled: true,
      dailyTimerActive: true,
      dailyTimerEnabled: true,
      townWatchEnabled: true,
      townWatchActive: true,
      reportEnabled: true,
      reportActive: true,
      responderEnabled: true,
      responderActive: true,
      townWatchList: ['Turt', 'Buuntsagaan', 'Al-Mazrah', 'Sho_Battai', 'Taklimakan_Eye', 'PR_Henryland', 'Mizkoshi', 'II', 'Tuvan', 'Haiyan', 'Skymore', 'ApexLegends', 'Paro'],
      nations: ['Liao', 'PRC', 'Ming', 'Japan', 'Taiwan', 'ROC', 'Tang', 'Mongolia', 'China'],
    );

Future<void> _pumpScreen(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final app = AppState(api: _FakeOctoberApi(_state()), store: _FakeStore());
  app.user = const UserInfo(discordId: '1', username: 'owner', displayName: 'Owner', isOwner: true, isAdmin: true);
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: app,
      child: MaterialApp(
        locale: const Locale('zh'),
        theme: AppTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const OctoberScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('October screen shows four switches and both list editors on phone width', (tester) async {
    await _pumpScreen(tester);

    expect(find.text('总开关'), findsOneWidget);
    expect(find.text('每日城镇监视'), findsOneWidget);
    expect(find.text('每日报告'), findsOneWidget);
    expect(find.text('应答服务'), findsOneWidget);
    expect(find.byTooltip('编辑城镇监视名单'), findsOneWidget);
    expect(find.byTooltip('编辑每日报告国家名单'), findsOneWidget);
    expect(find.textContaining('监视 13 座城镇'), findsOneWidget);
    expect(find.textContaining('监视 9 个国家'), findsOneWidget);

    await tester.tap(find.byTooltip('编辑城镇监视名单'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('编辑城镇监视名单'), findsWidgets);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, contains('Turt\nBuuntsagaan'));
    await tester.tap(find.text('取消'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byTooltip('编辑每日报告国家名单'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final nationField = tester.widget<TextField>(find.byType(TextField));
    expect(nationField.controller?.text, contains('Liao\nPRC'));
  });
}
