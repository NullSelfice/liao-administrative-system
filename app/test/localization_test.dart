import 'package:flutter_test/flutter_test.dart';
import 'package:liao_admin/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all six locales load and format placeholders', () async {
    for (final language in ['en', 'zh', 'ja', 'ko', 'de', 'ru']) {
      final l = await AppLocalizations.delegate.load(Locale(language));
      expect(l.appName, isNotEmpty);
      expect(l.loginButton, isNotEmpty);
      expect(l.permissionDeniedTitle, isNotEmpty);
      expect(l.homeWelcome('Ada'), contains('Ada'));
      expect(l.renewalRemaining(3), contains('3'));
      expect(l.renewalExpired(2), contains('2'));
      expect(l.aboutVersion('1.0.1'), contains('1.0.1'));
      expect(l.updateAvailableTitle('1.2.0'), contains('1.2.0'));
      expect(l.updateForcedBadge, isNotEmpty);
      expect(l.updateForcedNotice, isNotEmpty);
      expect(l.octoberTownCount(3), contains('3'));
      expect(l.octoberNationCount(2), contains('2'));
      expect(l.octoberListTooMany(200), contains('200'));
    }
  });

  test('Chinese permission-denied text matches the contract exactly', () async {
    final l = await AppLocalizations.delegate.load(const Locale('zh'));
    expect(l.permissionDeniedTitle, '很抱歉，您暂无权限');
  });
}
