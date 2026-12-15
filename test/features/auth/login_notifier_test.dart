import 'package:checkin_flutter/core/validation/national_id.dart';
import 'package:checkin_flutter/features/auth/auth_repository.dart';
import 'package:checkin_flutter/features/auth/login_provider.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepository implements AuthRepository {
  int loginCalls = 0;
  String? lastNationalId;

  @override
  Future<({bool success, String? error})> login({
    required String nationalId,
    required String password,
    required String deviceId,
    String? deviceName,
    String deviceType = 'Android',
  }) async {
    loginCalls++;
    lastNationalId = nationalId;
    return (success: true, error: null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('an incomplete national ID shows an error and is not sent', () async {
    final repository = _FakeAuthRepository();
    final notifier = LoginNotifier(repository)
      ..updateNationalId('12345678901')
      ..updatePassword('12345');
    addTearDown(notifier.dispose);

    final success = await notifier.login(
      deviceId: 'device-1',
      deviceType: 'Android',
    );

    expect(success, isFalse);
    expect(repository.loginCalls, 0);
    expect(notifier.state.errorMessage, NationalId.errorMessage);
  });

  test('a 12-digit ID with the 5-character default password is sent', () async {
    final repository = _FakeAuthRepository();
    final notifier = LoginNotifier(repository)
      ..updateNationalId('123456789012')
      ..updatePassword('12345');
    addTearDown(notifier.dispose);

    final success = await notifier.login(
      deviceId: 'device-1',
      deviceType: 'Android',
    );

    expect(success, isTrue);
    expect(repository.loginCalls, 1);
    expect(repository.lastNationalId, '123456789012');
  });
}
