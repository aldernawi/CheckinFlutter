import 'package:checkin_flutter/core/network/auth_session_manager.dart';
import 'package:checkin_flutter/core/storage/secure_storage_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage extends SecureStorageService {
  _MemoryStorage() : super(const FlutterSecureStorage());

  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> clearSession() async {
    for (final key in [
      StorageKeys.accessToken,
      StorageKeys.refreshToken,
      StorageKeys.employeeData,
      StorageKeys.userRoleSet,
      StorageKeys.sessionStartedAt,
    ]) {
      values.remove(key);
    }
  }
}

void main() {
  late _MemoryStorage storage;
  late DateTime now;
  late AuthSessionNotifier notifier;

  setUp(() {
    storage = _MemoryStorage();
    now = DateTime.utc(2026, 12, 30, 8);
    notifier = AuthSessionNotifier(storage, clock: () => now);
    addTearDown(notifier.dispose);
  });

  test('the session stays valid before 30 minutes', () async {
    await notifier.saveSession(accessToken: 'a', refreshToken: 'r');

    now = now.add(const Duration(minutes: 29));
    await notifier.enforceSessionLimit();

    expect(notifier.state.isAuthenticated, isTrue);
    expect(notifier.state.timedOut, isFalse);
  });

  test('after 30 minutes the employee is signed out', () async {
    await notifier.saveSession(accessToken: 'a', refreshToken: 'r');

    now = now.add(sessionDuration);
    await notifier.enforceSessionLimit();

    expect(notifier.state.isAuthenticated, isFalse);
    expect(notifier.state.timedOut, isTrue);
    expect(storage.values.containsKey(StorageKeys.accessToken), isFalse);
  });

  test('reopening the app after 30 minutes opens the sign-in screen', () async {
    await notifier.saveSession(accessToken: 'a', refreshToken: 'r');
    now = now.add(const Duration(hours: 2));

    final reopened = AuthSessionNotifier(storage, clock: () => now);
    addTearDown(reopened.dispose);
    await reopened.bootstrap();

    expect(reopened.state.isAuthenticated, isFalse);
    expect(reopened.state.timedOut, isTrue);
  });

  test('signing in again clears the timed-out notice', () async {
    await notifier.saveSession(accessToken: 'a', refreshToken: 'r');
    now = now.add(sessionDuration);
    await notifier.enforceSessionLimit();

    await notifier.saveSession(accessToken: 'b', refreshToken: 's');

    expect(notifier.state.isAuthenticated, isTrue);
    expect(notifier.state.timedOut, isFalse);
  });
}
