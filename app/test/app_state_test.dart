import 'package:flutter_test/flutter_test.dart';
import 'package:liao_admin/models/models.dart';
import 'package:liao_admin/services/api_client.dart';
import 'package:liao_admin/services/local_store.dart';
import 'package:liao_admin/state/app_state.dart';

class _FakeLocalStore extends LocalStore {
  _FakeLocalStore([Map<String, dynamic>? initial]) : data = Map<String, dynamic>.from(initial ?? const {});

  Map<String, dynamic> data;
  int saveCount = 0;

  @override
  Future<Map<String, dynamic>> load() async => Map<String, dynamic>.from(data);

  @override
  Future<void> save(Map<String, dynamic> value) async {
    data = Map<String, dynamic>.from(value);
    saveCount++;
  }
}

class _FakeApiClient extends ApiClient {
  UserInfo? me;
  int meCalls = 0;
  int updateCalls = 0;
  UpdateCheck Function()? onUpdate;

  @override
  Future<UserInfo> controlMe() async {
    meCalls++;
    return me!;
  }

  @override
  Future<UpdateCheck> checkUpdate({required String currentVersion, required String platform}) async {
    updateCalls++;
    return onUpdate!();
  }
}

const _owner = UserInfo(discordId: '1', username: 'owner', displayName: 'Owner', isOwner: true, isAdmin: true);
const _plainUser = UserInfo(discordId: '2', username: 'guest', displayName: 'Guest', isOwner: false, isAdmin: false);

UpdateCheck _update({bool force = false}) => UpdateCheck(
      configured: true,
      updateAvailable: true,
      currentVersion: '1.0.1',
      latestVersion: '1.2.0',
      releaseNotes: 'notes',
      downloadUrl: 'https://example.test/app.apk',
      releaseUrl: 'https://example.test/release',
      forceUpdate: force,
      assets: const [],
    );

void main() {
  test('stored session for a non-admin is forgotten and enters denied', () async {
    final api = _FakeApiClient()..me = _plainUser;
    final store = _FakeLocalStore({'token': 'stale-token', 'locale': 'zh'});
    final state = AppState(api: api, store: store);

    await state.initialize();

    expect(state.status, AuthStatus.denied);
    expect(state.user, isNull);
    expect(api.token, isNull);
    expect(store.data['token'], isNull);
    expect(store.data['locale'], 'zh');
  });

  test('stored session for an admin is restored', () async {
    final api = _FakeApiClient()..me = _owner;
    final store = _FakeLocalStore({'token': 'admin-token', 'locale': 'en'});
    final state = AppState(api: api, store: store);

    await state.initialize();

    expect(state.status, AuthStatus.loggedIn);
    expect(state.user?.isAdmin, isTrue);
    expect(api.token, 'admin-token');
    expect(store.data['token'], 'admin-token');
  });

  test('launch update check runs at most once per app process', () async {
    final api = _FakeApiClient()..onUpdate = () => _update(force: true);
    final state = AppState(api: api, store: _FakeLocalStore());
    await state.initialize();

    final first = await state.checkUpdateOnLaunch();
    final second = await state.checkUpdateOnLaunch();

    expect(first, isNotNull);
    expect(first!.updateAvailable, isTrue);
    expect(first.forceUpdate, isTrue);
    expect(second, isNull);
    expect(api.updateCalls, 1);
  });

  test('launch update check failures are silent and do not retry repeatedly', () async {
    final api = _FakeApiClient()..onUpdate = () => throw const ApiFailure('NETWORK_ERROR', 'offline');
    final state = AppState(api: api, store: _FakeLocalStore());
    await state.initialize();

    expect(await state.checkUpdateOnLaunch(), isNull);
    expect(await state.checkUpdateOnLaunch(), isNull);
    expect(api.updateCalls, 1);
  });
}
