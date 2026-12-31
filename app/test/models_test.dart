import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liao_admin/models/models.dart';

void main() {
  test('parses auth poll and user models', () {
    final result = AuthPollResult.fromJson({
      'status': 'authorized',
      'token': 'abc',
      'user': {'discordId': '1', 'username': 'u', 'displayName': 'Nick', 'isOwner': true},
    });
    expect(result.status, 'authorized');
    expect(result.token, 'abc');
    expect(result.user?.displayName, 'Nick');
    expect(result.user?.isOwner, isTrue);
    expect(result.user?.isAdmin, isTrue);

    final nonAdmin = UserInfo.fromJson({
      'discordId': '2',
      'username': 'guest',
      'displayName': 'Guest',
      'isOwner': false,
      'isAdmin': false,
    });
    expect(nonAdmin.isAdmin, isFalse);
  });

  test('parses interop and translation models', () {
    final interop = InteropState.fromJson({
      'napcat': {'running': true, 'status': 'running'},
      'qq': {'online': true, 'isLogin': true, 'isOffline': false, 'nickname': 'Selfice', 'uin': '1708718284'},
      'qqDiscordEnabled': false,
      'discordInterconnectEnabled': true,
    });
    expect(interop.napcat.running, isTrue);
    expect(interop.qq.online, isTrue);
    expect(interop.qq.nickname, 'Selfice');
    expect(interop.qqDiscordEnabled, isFalse);

    final translation = TranslationState.fromJson({
      'provider': 'llm',
      'availableProviders': ['auto', 'llm'],
      'serviceAvailable': true,
      'pairs': [
        {'key': 'en-zh', 'enabled': true, 'serviceAvailable': true},
        {'key': 'ja-ko', 'enabled': false, 'serviceAvailable': false},
      ],
    });
    expect(translation.pairs.length, 2);
    expect(translation.pairs[1].enabled, isFalse);
    expect(translation.availableProviders, contains('llm'));
  });

  test('parses renewal and update models', () {
    final renewal = RenewalInfo.fromJson({'expiryDate': '2027-03-31', 'amountCny': 199.5, 'amountUsd': 27.25, 'paid': true});
    expect(renewal.expiryLocalDate, DateTime(2027, 3, 31));
    expect(renewal.amountCny, 199.5);
    expect(renewal.paid, isTrue);

    final update = UpdateCheck.fromJson({
      'configured': true,
      'updateAvailable': true,
      'currentVersion': '1.0.1',
      'latestVersion': '1.2.0',
      'downloadUrl': 'https://example.test/app.apk',
      'forceUpdate': true,
      'assets': [
        {'name': 'app.apk', 'downloadUrl': 'https://example.test/app.apk', 'size': 10}
      ],
    });
    expect(update.updateAvailable, isTrue);
    expect(update.forceUpdate, isTrue);
    expect(update.assets.single.name, 'app.apk');
  });

  test('parses detailed October switches and editable lists', () {
    final october = OctoberState.fromJson({
      'available': false,
      'citizenActive': true,
      'citizenEnabled': true,
      'dailyTimerActive': false,
      'dailyTimerEnabled': false,
      'townWatchEnabled': true,
      'townWatchActive': false,
      'reportEnabled': false,
      'reportActive': false,
      'responderEnabled': true,
      'responderActive': true,
      'townWatchList': ['Turt', 'Paro'],
      'nations': ['Liao', 'PRC'],
    });
    expect(october.available, isFalse);
    expect(october.responderEnabled, isTrue);
    expect(october.reportEnabled, isFalse);
    expect(october.townWatchEnabled, isTrue);
    expect(october.townWatchActive, isFalse);
    expect(october.townWatchList, ['Turt', 'Paro']);
    expect(october.nations, ['Liao', 'PRC']);
  });

  test('quotes.json is a valid JSON list and non-Chinese entries keep original text', () {
    final file = File('assets/data/quotes.json');
    expect(file.existsSync(), isTrue);
    final list = jsonDecode(file.readAsStringSync()) as List;
    expect(list.length, greaterThanOrEqualTo(100));
    final items = list.map((e) => QuoteItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    for (final item in items) {
      expect(item.translations['en'], isNotEmpty);
      if (item.originalLanguage == 'other') {
        final values = item.translations.values.toSet();
        expect(values.length, 1, reason: 'non-Chinese quote ${item.id} must stay identical in every language');
      }
    }
    expect(items.any((q) => q.originalLanguage == 'zh'), isTrue);
    expect(items.any((q) => q.originalLanguage == 'other'), isTrue);
  });
}
